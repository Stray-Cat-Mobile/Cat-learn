import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import type { AddressInfo } from 'node:net';
import { createApp, type CreateAppOptions } from '../server.ts';

const ENV_KEYS = [
  'API_AUTH_TOKEN',
  'ALLOW_UNAUTHENTICATED_API',
  'CORS_ORIGIN',
  'AI_RATE_LIMIT_PER_MIN',
  'TRUST_PROXY',
  'GEMINI_API_KEY',
  'GEMINI_MODEL',
  'MONGODB_URI',
  'NODE_ENV',
] as const;

async function withServer(
  env: Partial<Record<(typeof ENV_KEYS)[number], string | undefined>>,
  options: CreateAppOptions,
  fn: (baseUrl: string) => Promise<void>
): Promise<void> {
  const previous = new Map<string, string | undefined>();
  for (const key of ENV_KEYS) {
    previous.set(key, process.env[key]);
    if (key in env) {
      const value = env[key];
      if (value === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = value;
      }
    } else {
      delete process.env[key];
    }
  }

  const app = createApp(options);
  const server = http.createServer(app);
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', () => resolve()));
  const { port } = server.address() as AddressInfo;

  try {
    await fn(`http://127.0.0.1:${port}`);
  } finally {
    server.closeAllConnections?.();
    await new Promise<void>((resolve) => server.close(() => resolve()));
    for (const [key, value] of previous) {
      if (value === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = value;
      }
    }
  }
}

test('API_AUTH_TOKEN rejects missing/wrong tokens and leaves /api/health & OPTIONS accessible', async () => {
  await withServer({ API_AUTH_TOKEN: 'secret-token-123' }, { isProduction: false }, async (baseUrl) => {
    const noAuth = await fetch(`${baseUrl}/api/bootstrap`);
    assert.equal(noAuth.status, 401);
    assert.deepEqual(await noAuth.json(), { error: 'Unauthorized' });

    const wrongAuth = await fetch(`${baseUrl}/api/bootstrap`, {
      headers: { Authorization: 'Bearer wrong-token' },
    });
    assert.equal(wrongAuth.status, 401);

    const sameLenWrong = await fetch(`${baseUrl}/api/bootstrap`, {
      headers: { Authorization: 'Bearer secret-token-124' },
    });
    assert.equal(sameLenWrong.status, 401);

    const health = await fetch(`${baseUrl}/api/health`);
    assert.equal(health.status, 200);
    const healthJson = (await health.json()) as { authRequired: boolean };
    assert.equal(healthJson.authRequired, true);

    const preflight = await fetch(`${baseUrl}/api/bootstrap`, { method: 'OPTIONS' });
    assert.equal(preflight.status, 204);

    // Case-insensitive Bearer scheme passes auth
    const valid = await fetch(`${baseUrl}/api/curriculum`, {
      headers: { Authorization: 'bearer secret-token-123' },
    });
    assert.equal(valid.status, 200);
  });
});

test('isProduction without API_AUTH_TOKEN fails closed with 503', async () => {
  await withServer({}, { isProduction: true }, async (baseUrl) => {
    const res = await fetch(`${baseUrl}/api/bootstrap`);
    assert.equal(res.status, 503);
    assert.deepEqual(await res.json(), { error: 'API_AUTH_TOKEN is not configured on the server.' });

    const health = await fetch(`${baseUrl}/api/health`);
    assert.equal(health.status, 200);
    assert.equal(((await health.json()) as { authRequired: boolean }).authRequired, true);
  });
});

test('CORS allowlist echoes allowed origin and omits header for disallowed origin', async () => {
  await withServer({ CORS_ORIGIN: 'https://app.example.com, https://other.example.com' }, { isProduction: false }, async (baseUrl) => {
    const allowed = await fetch(`${baseUrl}/api/health`, {
      headers: { Origin: 'https://app.example.com' },
    });
    assert.equal(allowed.headers.get('access-control-allow-origin'), 'https://app.example.com');
    assert.equal(allowed.headers.get('vary'), 'Origin');
    assert.match(allowed.headers.get('access-control-allow-headers') || '', /X-Sync-Replace/);
    assert.match(allowed.headers.get('access-control-allow-headers') || '', /Authorization/);

    const disallowed = await fetch(`${baseUrl}/api/health`, {
      headers: { Origin: 'https://evil.com' },
    });
    assert.equal(disallowed.headers.get('access-control-allow-origin'), null);
    assert.equal(disallowed.headers.get('vary'), 'Origin');
  });
});

test('/api/ai/chat and /api/ai/generate reject unsupported Gemini models with 400', async () => {
  await withServer({}, { isProduction: false }, async (baseUrl) => {
    const chat = await fetch(`${baseUrl}/api/ai/chat`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: 'Hello', model: 'gemini-fake-99' }),
    });
    assert.equal(chat.status, 400);
    assert.deepEqual(await chat.json(), { error: 'Unsupported Gemini model.' });

    const gen = await fetch(`${baseUrl}/api/ai/generate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ model: 'gemini-fake-99' }),
    });
    assert.equal(gen.status, 400);
    assert.deepEqual(await gen.json(), { error: 'Unsupported Gemini model.' });
  });
});

test('/api/ai/chat enforces AI_RATE_LIMIT_PER_MIN with 429 and Retry-After', async () => {
  await withServer({ AI_RATE_LIMIT_PER_MIN: '2' }, { isProduction: false }, async (baseUrl) => {
    const send = () =>
      fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ message: '' }),
      });

    assert.equal((await send()).status, 400);
    assert.equal((await send()).status, 400);

    const limited = await send();
    assert.equal(limited.status, 429);
    const retryAfter = Number(limited.headers.get('retry-after'));
    assert.ok(Number.isFinite(retryAfter) && retryAfter >= 1);
    assert.deepEqual(await limited.json(), { error: 'Too many AI requests. Please wait a minute.' });
  });
});

test('unknown /api/* returns 404 JSON', async () => {
  await withServer({}, { isProduction: false }, async (baseUrl) => {
    const res = await fetch(`${baseUrl}/api/does-not-exist`);
    assert.equal(res.status, 404);
    assert.deepEqual(await res.json(), { error: 'Not found.' });
  });
});

test('production SPA fallback serves index.html for /roadmap and keeps /api/* as 404 JSON', async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'cat-learn-spa-'));
  fs.writeFileSync(path.join(tmpDir, 'index.html'), '<!doctype html><html><body>CatLearn SPA</body></html>');

  try {
    await withServer(
      { ALLOW_UNAUTHENTICATED_API: 'true' },
      { isProduction: true, serveStaticDir: tmpDir },
      async (baseUrl) => {
        const res = await fetch(`${baseUrl}/roadmap`);
        assert.equal(res.status, 200);
        assert.match(res.headers.get('content-type') || '', /text\/html/);
        assert.match(await res.text(), /CatLearn SPA/);

        const apiMissing = await fetch(`${baseUrl}/api/does-not-exist`);
        assert.equal(apiMissing.status, 404);
        assert.deepEqual(await apiMissing.json(), { error: 'Not found.' });
      }
    );
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
