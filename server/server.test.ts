import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import type { AddressInfo } from 'node:net';
import { createApp, type CreateAppOptions } from '../server.ts';
import {
  createDefaultBackupPayload,
  mergeProfileBackups,
  normalizeBackupPayload,
  resolveUpsertProfileBackup,
} from './mongo.ts';

const ENV_KEYS = [
  'API_AUTH_TOKEN',
  'ALLOW_UNAUTHENTICATED_API',
  'CORS_ORIGIN',
  'AI_RATE_LIMIT_PER_MIN',
  'TRUST_PROXY',
  'GEMINI_API_KEY',
  'GEMINI_MODEL',
  'ELEVENLABS_API_KEY',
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

test('isProduction allows unauthenticated API when ALLOW_UNAUTHENTICATED_API=true', async () => {
  await withServer({ ALLOW_UNAUTHENTICATED_API: 'true' }, { isProduction: true }, async (baseUrl) => {
    const health = await fetch(`${baseUrl}/api/health`);
    assert.equal(health.status, 200);
    assert.equal(((await health.json()) as { authRequired: boolean }).authRequired, false);

    const curriculum = await fetch(`${baseUrl}/api/curriculum`);
    assert.equal(curriculum.status, 200);
  });
});

test('TRUST_PROXY=true ignores spoofed CF-Connecting-IP and leftmost X-Forwarded-For; cloudflare trusts CF-Connecting-IP', async () => {
  await withServer(
    { TRUST_PROXY: 'true', AI_RATE_LIMIT_PER_MIN: '1' },
    { isProduction: false },
    async (baseUrl) => {
      const first = await fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'CF-Connecting-IP': '1.1.1.1',
          'X-Forwarded-For': '9.9.9.1, 203.0.113.10',
        },
        body: JSON.stringify({ message: '' }),
      });
      assert.equal(first.status, 400);

      const spoofed = await fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'CF-Connecting-IP': '2.2.2.2',
          'X-Forwarded-For': '8.8.8.8, 203.0.113.10',
        },
        body: JSON.stringify({ message: '' }),
      });
      assert.equal(spoofed.status, 429);

      const other = await fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-Forwarded-For': '203.0.113.11',
        },
        body: JSON.stringify({ message: '' }),
      });
      assert.equal(other.status, 400);
    }
  );

  await withServer(
    { TRUST_PROXY: 'cloudflare', AI_RATE_LIMIT_PER_MIN: '1' },
    { isProduction: false },
    async (baseUrl) => {
      const a = await fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '198.51.100.1' },
        body: JSON.stringify({ message: '' }),
      });
      assert.equal(a.status, 400);

      const b = await fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '198.51.100.2' },
        body: JSON.stringify({ message: '' }),
      });
      assert.equal(b.status, 400);

      const repeatA = await fetch(`${baseUrl}/api/ai/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '198.51.100.1' },
        body: JSON.stringify({ message: '' }),
      });
      assert.equal(repeatA.status, 429);
    }
  );
});

test('mergeProfileBackups preserves higher levels, newer streak, lists, check-ins, and ignores null/reserved entries', () => {
  const base = createDefaultBackupPayload('default', '2026-12-01T00:00:00.000Z');
  const existing = normalizeBackupPayload(
    'default',
    {
      isFreshStart: false,
      currentLevelByTrack: { jlpt: 'JLPT N4', toeic: 'TOEIC 450', hsk: 'HSK 2', topik: 'TOPIK I (1-2)' },
      xpEarned: 300,
      streakDays: 7,
      xpToday: 60,
      lastStreakDate: '2026-12-17',
      longestStreak: 7,
      streakFreezes: 1,
      savedGrammarIds: ['jlpt-n5-wa', 'jlpt-n4-teiru'],
      customFlashcards: [
        { id: 'fc-1', track: 'jlpt', lang: 'ja-JP', stage: 'N5', pattern: 'A', pos: 'n', meaning: 'a', nuance: '', jp: '', en: '', isCustom: true },
      ],
      studyHistory: [
        { id: 'h-1', track: 'jlpt', title: 'S1', subtitle: 'ok', dateLabel: 'Dec 17', xp: 30, kind: 'srs' },
      ],
      dailyCheckins: [
        { dateIso: '2026-12-17', completedMinutes: 10, reviewsCount: 5 },
      ],
      grammarProgress: {
        g1: {
          srsStageNum: 4,
          srsStage: 'SRS Stage 4',
          score: 85,
          status: 'pending',
          reviewsCount: 4,
          correctCount: 4,
          lastReviewedAt: '2026-12-17T08:00:00.000Z',
          nextDueLabel: '2d',
        },
      },
    },
    base,
    '2026-12-17T08:00:00.000Z'
  );

  const incoming = normalizeBackupPayload(
    'default',
    {
      isFreshStart: true,
      currentLevelByTrack: { jlpt: 'JLPT N5', toeic: 'TOEIC 600', hsk: 'HSK 1', topik: 'TOPIK I (1-2)' },
      xpEarned: 120,
      streakDays: 1,
      xpToday: 20,
      lastStreakDate: '2026-12-10',
      longestStreak: 1,
      streakFreezes: 2,
      savedGrammarIds: ['jlpt-n5-wa', 'toeic-1'],
      customFlashcards: [
        { id: 'fc-2', track: 'toeic', lang: 'en-US', stage: '450', pattern: 'B', pos: 'n', meaning: 'b', nuance: '', jp: '', en: '', isCustom: true },
      ],
      studyHistory: [
        { id: 'h-2', track: 'toeic', title: 'S2', subtitle: 'ok', dateLabel: 'Dec 10', xp: 20, kind: 'srs' },
        { id: 'h-1', track: 'jlpt', title: 'S1-upd', subtitle: 'ok', dateLabel: 'Dec 17', xp: 30, kind: 'srs' },
      ],
      dailyCheckins: [
        { dateIso: '2026-12-17', completedMinutes: 4, reviewsCount: 9 },
        { dateIso: '2026-12-10', completedMinutes: 5, reviewsCount: 2 },
      ],
      completedStages: {
        constructor: { stageId: 'constructor', track: 'jlpt', level: 'JLPT N5', stars: 3, bestAccuracy: 100, attempts: 1, xpEarned: 50, completedAt: '2026-12-17T09:00:00.000Z' },
      },
      grammarProgress: { g1: null },
    },
    base,
    '2026-12-17T09:00:00.000Z'
  );

  const merged = mergeProfileBackups(existing, incoming);
  assert.equal(merged.isFreshStart, false);
  assert.equal(merged.profile.isFreshStart, false);
  assert.equal(merged.currentLevelByTrack.jlpt, 'JLPT N4');
  assert.equal(merged.currentLevelByTrack.toeic, 'TOEIC 600');
  assert.equal(merged.currentLevelByTrack.hsk, 'HSK 2');
  assert.equal(merged.profile.currentLevelByTrack.jlpt, 'JLPT N4');
  assert.equal(merged.streakDays, 7);
  assert.equal(merged.xpToday, 60);
  assert.equal(merged.lastStreakDate, '2026-12-17');
  assert.equal(merged.streakFreezes, 1);
  assert.deepEqual(merged.savedGrammarIds, ['jlpt-n5-wa', 'jlpt-n4-teiru', 'toeic-1']);
  assert.deepEqual(merged.customFlashcards.map((c) => c.id), ['fc-2', 'fc-1']);
  assert.deepEqual(merged.studyHistory.map((h) => h.id), ['h-2', 'h-1']);
  assert.equal(merged.studyHistory.find((h) => h.id === 'h-1')?.title, 'S1-upd');
  assert.deepEqual(merged.dailyCheckins, [
    { dateIso: '2026-12-17', completedMinutes: 10, reviewsCount: 9 },
    { dateIso: '2026-12-10', completedMinutes: 5, reviewsCount: 2 },
  ]);
  assert.equal(merged.grammarProgress.g1.srsStageNum, 4);
  assert.equal(Object.hasOwn(merged.completedStages, 'constructor'), false);

  // Fresh push without replace keeps existing data, lists, and settings; replace: true clears omitted fields but keeps createdAt
  const freshPush = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      learnerName: 'Other',
      xpEarned: 0,
      completedStages: {},
      grammarProgress: {},
      savedGrammarIds: [],
      customFlashcards: [],
      studyHistory: [],
      dailyCheckins: [],
    },
    existing,
    undefined,
    '2026-12-17T10:00:00.000Z'
  );
  assert.equal(freshPush.xpEarned, 300);
  assert.equal(freshPush.isFreshStart, false);
  assert.equal(freshPush.learnerName, existing.learnerName);
  assert.deepEqual(freshPush.savedGrammarIds, existing.savedGrammarIds);
  assert.equal(freshPush.customFlashcards.length, 1);

  const replaced = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 0 },
    existing,
    { replace: true },
    '2026-12-17T11:00:00.000Z'
  );
  assert.equal(replaced.isFreshStart, true);
  assert.equal(replaced.xpEarned, 0);
  assert.equal(replaced.streakDays, 0);
  assert.equal(replaced.longestStreak, 0);
  assert.equal(replaced.profile.createdAt, existing.profile.createdAt);
  assert.notEqual(replaced.profile.createdAt, replaced.profile.updatedAt);
  assert.deepEqual(replaced.savedGrammarIds, []);
  assert.deepEqual(replaced.customFlashcards, []);
  assert.deepEqual(replaced.dailyCheckins, []);

  // Zero-XP fresh-start profile with streakDays > 0 still merges; impossible calendar dates are rejected
  const zeroXpStreak = normalizeBackupPayload(
    'default',
    { isFreshStart: true, xpEarned: 0, streakDays: 3, lastStreakDate: '2026-12-16' },
    null,
    '2026-12-16T00:00:00.000Z'
  );
  const keptStreak = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 0, streakDays: 0, lastStreakDate: null },
    zeroXpStreak
  );
  assert.equal(keptStreak.streakDays, 3);
  assert.equal(keptStreak.lastStreakDate, '2026-12-16');

  const invalidDate = normalizeBackupPayload(
    'default',
    { lastStreakDate: '2026-13-01' },
    zeroXpStreak
  );
  assert.equal(invalidDate.lastStreakDate, '2026-12-16');
  const invalidLeap = normalizeBackupPayload('default', { lastStreakDate: '2026-02-29' }, null);
  assert.equal(invalidLeap.lastStreakDate, null);
});

test('auth and CORS run before express.json parsing', async () => {
  await withServer(
    { API_AUTH_TOKEN: 'secret', CORS_ORIGIN: 'https://app.example.com' },
    { isProduction: false },
    async (baseUrl) => {
      const unauthBadJson = await fetch(`${baseUrl}/api/import`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Origin: 'https://app.example.com',
        },
        body: '{invalid-json',
      });
      assert.equal(unauthBadJson.status, 401);
      assert.equal(unauthBadJson.headers.get('access-control-allow-origin'), 'https://app.example.com');

      const authBadJson = await fetch(`${baseUrl}/api/import`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: 'Bearer secret',
          Origin: 'https://app.example.com',
        },
        body: '{invalid-json',
      });
      assert.equal(authBadJson.status, 400);
      assert.equal(authBadJson.headers.get('access-control-allow-origin'), 'https://app.example.com');
      assert.match(authBadJson.headers.get('access-control-allow-headers') || '', /X-Base-Updated-At/);

      const postRoot = await fetch(`${baseUrl}/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: '{invalid-json',
      });
      assert.equal(postRoot.status, 404);

      const getHealthStatus = await new Promise<number>((resolve, reject) => {
        const payload = '{invalid-json';
        const req = http.request(
          `${baseUrl}/api/health`,
          {
            method: 'GET',
            headers: {
              'Content-Type': 'application/json',
              'Content-Length': Buffer.byteLength(payload),
            },
          },
          (res) => {
            res.resume();
            resolve(res.statusCode ?? 0);
          }
        );
        req.on('error', reject);
        req.end(payload);
      });
      assert.equal(getHealthStatus, 200);
    }
  );
});

test('baseUpdatedAt allows synced deletes/downgrades, fresh-device items merge, studyHistory caps at 100, and all collections survive conflict merge', () => {
  const existing = normalizeBackupPayload(
    'default',
    {
      isFreshStart: false,
      learnerName: 'Sakura',
      xpEarned: 300,
      reviewsCompletedToday: 12,
      lastStreakDate: '2026-12-18',
      streakDays: 4,
      currentLevelByTrack: { jlpt: 'JLPT N4', toeic: 'TOEIC 450', hsk: 'HSK 1', topik: 'TOPIK I (1-2)' },
      savedGrammarIds: ['g-old'],
      customFlashcards: [
        { id: 'fc-old', track: 'jlpt', lang: 'ja-JP', stage: 'N5', pattern: 'A', pos: 'n', meaning: 'a', nuance: '', jp: '', en: '', isCustom: true },
      ],
      dailyCheckins: [{ dateIso: '2026-12-18', completedMinutes: 10, reviewsCount: 5 }],
      readNewsIds: ['news-1'],
      practicedChars: ['あ'],
      practicedCharDetails: [{ track: 'jlpt', charKey: 'あ', strokeCount: 3, practicedAt: '2026-12-18T00:00:00.000Z' }],
      customNews: [{ id: 'cn-1', track: 'jlpt', title: 'T1', body: 'B1', level: 'N5', date: 'Dec 18', summary: '', image: '', readTime: '1m' }],
      customQuizzes: { jlpt: [{ cat: 'N5', prompt: 'Q1', en: 'e1', options: ['a', 'b', 'c', 'd'], answer: 0 }] },
      customQuizSets: [{ id: 'qs-1', track: 'jlpt', title: 'QS1', questions: [], createdAt: '2026-12-18T00:00:00.000Z' }],
      quizAttempts: [{ id: 'qa-1', track: 'jlpt', quizKey: 'daily', title: 'D1', score: 3, total: 3, pct: 100, durationSec: 30, completedAt: '2026-12-18T00:00:00.000Z' }],
      listeningProgress: [{ track: 'jlpt', episodeId: 'ep-1', comprehensionPassed: true, selectedAnswer: 1, bestShadowScore: 80, attemptsCount: 2, updatedAt: '2026-12-18T00:00:00.000Z' }],
      studyHistory: Array.from({ length: 80 }, (_, i) => ({
        id: `old-${i}`,
        track: 'jlpt' as const,
        title: `Old ${i}`,
        subtitle: '',
        dateLabel: 'Dec 17',
        xp: 10,
        kind: 'srs' as const,
      })),
    },
    null,
    '2026-12-18T00:00:00.000Z'
  );

  // (a) Matching baseUpdatedAt persists level downgrade and bookmark/flashcard/check-in removal
  const deleted = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: false,
      xpEarned: 300,
      currentLevelByTrack: { jlpt: 'JLPT N5', toeic: 'TOEIC 450', hsk: 'HSK 1', topik: 'TOPIK I (1-2)' },
      savedGrammarIds: [],
      customFlashcards: [],
      dailyCheckins: [],
    },
    existing,
    { baseUpdatedAt: '2026-12-18T00:00:00.000Z' },
    '2026-12-18T00:01:00.000Z'
  );
  assert.equal(deleted.currentLevelByTrack.jlpt, 'JLPT N5');
  assert.deepEqual(deleted.savedGrammarIds, []);
  assert.deepEqual(deleted.customFlashcards, []);
  assert.deepEqual(deleted.dailyCheckins, []);
  assert.equal(deleted.customQuizSets.length, 1);

  // (b) Fresh device adding a bookmark/flashcard merges without wiping existing collections or learnerName
  const freshAdd = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      learnerName: 'Kenji',
      xpEarned: 0,
      reviewsCompletedToday: 0,
      savedGrammarIds: ['g-new'],
      customFlashcards: [
        { id: 'fc-new', track: 'jlpt', lang: 'ja-JP', stage: 'N5', pattern: 'B', pos: 'n', meaning: 'b', nuance: '', jp: '', en: '', isCustom: true },
      ],
      readNewsIds: [],
      practicedChars: [],
      quizAttempts: [],
      customNews: [],
      customQuizzes: {},
      listeningProgress: [],
    },
    existing,
    undefined,
    '2026-12-18T00:02:00.000Z'
  );
  assert.equal(freshAdd.learnerName, 'Sakura');
  assert.deepEqual(freshAdd.savedGrammarIds, ['g-old', 'g-new']);
  assert.deepEqual(freshAdd.customFlashcards.map((c) => c.id), ['fc-new', 'fc-old']);
  assert.equal(freshAdd.reviewsCompletedToday, 12);

  // (c) Stale conflict merge preserves reviewsCompletedToday, all collections, and caps studyHistory at 100
  const conflict = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: false,
      xpEarned: 200,
      reviewsCompletedToday: 2,
      lastStreakDate: '2026-12-17',
      readNewsIds: [],
      practicedChars: [],
      practicedCharDetails: [],
      quizAttempts: [],
      customNews: [],
      customQuizzes: {},
      customQuizSets: [],
      listeningProgress: [],
      studyHistory: Array.from({ length: 40 }, (_, i) => ({
        id: `new-${i}`,
        track: 'jlpt' as const,
        title: `New ${i}`,
        subtitle: '',
        dateLabel: 'Dec 17',
        xp: 10,
        kind: 'srs' as const,
      })),
    },
    existing,
    { baseUpdatedAt: '2026-12-17T00:00:00.000Z' },
    '2026-12-18T00:03:00.000Z'
  );
  assert.equal(conflict.reviewsCompletedToday, 12);
  assert.equal(conflict.profile.reviewsCompletedToday, 12);
  assert.deepEqual(conflict.readNewsIds, ['news-1']);
  assert.deepEqual(conflict.practicedChars, ['あ']);
  assert.equal(conflict.practicedCharDetails.length, 1);
  assert.equal(conflict.quizAttempts.length, 1);
  assert.equal(conflict.customNews.length, 1);
  assert.equal(conflict.customQuizzes.jlpt?.length, 1);
  assert.equal(conflict.customQuizSets.length, 1);
  assert.equal(conflict.listeningProgress.length, 1);
  assert.equal(conflict.studyHistory.length, 100);
});

test('merge preserves chatMessages, notifications, weeklyCheckins, isFreshStart:true prefs, flashcard SRS, duplicate-key entries, and skips bumping updatedAt on blocked push', () => {
  const newLearner = normalizeBackupPayload(
    'default',
    {
      isFreshStart: true,
      xpEarned: 600,
      learnerName: 'Sakura',
      darkMode: true,
      dailyXpGoal: 150,
      lastStreakDate: '2026-12-18', // Friday (week of Mon 2026-12-14)
      streakDays: 3,
      weeklyCheckins: [true, false, false, false, true, false, false],
      notifications: [{ id: 'n-1', title: 'Milestone', body: 'Nice', time: '1m', unread: false, icon: 'star' }],
      chatMessages: [
        { id: 'welcome', sender: 'ai', text: 'Welcome' },
        { id: 'u-1', sender: 'user', text: 'Explain は' },
        { id: 'a-1', sender: 'ai', text: 'Topic marker' },
      ],
      customFlashcards: [
        {
          id: 'fc-1',
          track: 'jlpt',
          lang: 'ja-JP',
          stage: 'N5',
          pattern: 'は',
          pos: 'p',
          meaning: 'topic',
          nuance: '',
          jp: '',
          en: '',
          isCustom: true,
          srsStageNum: 4,
          reviewsCount: 3,
          lastReviewedAt: '2026-12-18T12:00:00.000Z',
        },
        {
          id: 'fc-tie',
          track: 'jlpt',
          lang: 'ja-JP',
          stage: 'N5',
          pattern: 'が',
          pos: 'p',
          meaning: 'old',
          nuance: '',
          jp: '',
          en: '',
          isCustom: true,
        },
      ],
      customQuizzes: {
        jlpt: [
          { cat: 'N5', prompt: 'Q1', en: 'old', options: ['a', 'b', 'c', 'd'], answer: 0 },
          { cat: 'N5', prompt: 'Q2', en: 'keep', options: ['a', 'b', 'c', 'd'], answer: 1 },
        ],
      },
      listeningProgress: [
        { track: 'jlpt', episodeId: 'ep-1', comprehensionPassed: false, selectedAnswer: 2, bestShadowScore: 70, attemptsCount: 2, updatedAt: '2026-12-18T12:00:00.000Z' },
      ],
      practicedCharDetails: [
        { track: 'jlpt', charKey: 'あ', strokeCount: 3, practicedAt: '2026-12-18T12:00:00.000Z' },
      ],
    },
    null,
    '2026-12-18T12:00:00.000Z'
  );

  // Blocked empty push returns existing reference without bumping updatedAt
  const blocked = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 0, savedGrammarIds: [] },
    newLearner,
    undefined,
    '2026-12-18T12:01:00.000Z'
  );
  assert.equal(blocked, newLearner);
  assert.equal(blocked.updatedAt, '2026-12-18T12:00:00.000Z');

  // Fresh device bookmark push preserves prefs on isFreshStart: true profile
  const bookmarkPush = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      xpEarned: 0,
      learnerName: 'Kenji',
      darkMode: false,
      dailyXpGoal: 50,
      savedGrammarIds: ['g-new'],
      chatMessages: [{ id: 'welcome', sender: 'ai', text: 'Welcome' }],
      notifications: [{ id: 'n-default', title: 'Default', body: '', time: 'now', unread: true, icon: 'bell' }],
    },
    newLearner,
    undefined,
    '2026-12-18T12:05:00.000Z'
  );
  assert.equal(bookmarkPush.learnerName, 'Sakura');
  assert.equal(bookmarkPush.darkMode, true);
  assert.equal(bookmarkPush.dailyXpGoal, 150);
  assert.deepEqual(bookmarkPush.savedGrammarIds, ['g-new']);
  assert.deepEqual(bookmarkPush.chatMessages.map((m) => m.id), ['welcome', 'u-1', 'a-1']);
  assert.deepEqual(bookmarkPush.notifications.map((n) => n.id), ['n-1']);

  const iosLikeLearner = { ...newLearner, chatMessages: [{ id: 'm1', sender: 'user', text: 'Keep me', isUser: true }] };
  const iosBookmarkPush = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      xpEarned: 0,
      savedGrammarIds: ['g-new'],
      chatMessages: [
        { id: 'welcome', sender: 'ai', text: 'Welcome' },
        { id: 'u-9', sender: 'user', text: 'Question' },
      ],
    },
    iosLikeLearner,
    undefined,
    '2026-12-18T12:06:00.000Z'
  );
  assert.deepEqual(iosBookmarkPush.chatMessages.map((m) => m.id), ['m1', 'u-9']);

  // Same-week conflict ORs weeklyCheckins, keeps chatMessages oldest-first, keeps read alerts read, merges flashcard SRS & duplicate-key entries
  const sameWeekConflict = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      xpEarned: 200,
      lastStreakDate: '2026-12-17', // Thursday, same week
      weeklyCheckins: [false, true, false, false, false, false, false],
      notifications: [
        { id: 'n-1', title: 'Milestone', body: 'Nice', time: '1m', unread: true, icon: 'star' },
        { id: 'n-2', title: 'Other', body: 'Hi', time: '2m', unread: true, icon: 'bell' },
      ],
      chatMessages: [
        { id: 'welcome', sender: 'ai', text: 'Welcome' },
        { id: 'u-2', sender: 'user', text: 'Offline question' },
      ],
      customFlashcards: [
        { id: 'fc-1', track: 'jlpt', lang: 'ja-JP', stage: 'N5', pattern: 'は', pos: 'p', meaning: 'topic', nuance: '', jp: '', en: '', isCustom: true, srsStageNum: 1, reviewsCount: 0 },
        { id: 'fc-tie', track: 'jlpt', lang: 'ja-JP', stage: 'N5', pattern: 'が', pos: 'p', meaning: 'edited', nuance: '', jp: '', en: '', isCustom: true },
      ],
      customQuizzes: {
        jlpt: [{ cat: 'N5', prompt: 'Q1', en: 'updated', options: ['a', 'b', 'c', 'd'], answer: 0 }],
      },
      listeningProgress: [
        { track: 'jlpt', episodeId: 'ep-1', comprehensionPassed: true, selectedAnswer: 0, bestShadowScore: 95, attemptsCount: 1, updatedAt: '2026-12-18T10:00:00.000Z' },
      ],
      practicedCharDetails: [
        { track: 'jlpt', charKey: 'あ', strokeCount: 5, practicedAt: '2026-12-18T09:00:00.000Z' },
      ],
    },
    newLearner,
    { baseUpdatedAt: '2026-12-17T00:00:00.000Z' },
    '2026-12-18T12:10:00.000Z'
  );
  assert.deepEqual(sameWeekConflict.weeklyCheckins, [true, true, false, false, true, false, false]);
  assert.deepEqual(sameWeekConflict.chatMessages.map((m) => m.id), ['welcome', 'u-1', 'a-1', 'u-2']);
  assert.deepEqual(sameWeekConflict.notifications.map((n) => n.id), ['n-1', 'n-2']);
  assert.equal(sameWeekConflict.notifications.find((n) => n.id === 'n-1')?.unread, false);
  assert.equal(sameWeekConflict.notifications.find((n) => n.id === 'n-2')?.unread, true);
  assert.equal(sameWeekConflict.customFlashcards.find((c) => c.id === 'fc-1')?.srsStageNum, 4);
  assert.equal(sameWeekConflict.customFlashcards.find((c) => c.id === 'fc-tie')?.meaning, 'edited');
  assert.deepEqual(sameWeekConflict.customQuizzes.jlpt?.map((q) => q.prompt), ['Q1', 'Q2']);
  assert.equal(sameWeekConflict.listeningProgress[0].selectedAnswer, 2);
  assert.equal(sameWeekConflict.listeningProgress[0].comprehensionPassed, true);
  assert.equal(sameWeekConflict.listeningProgress[0].bestShadowScore, 95);
  assert.equal(sameWeekConflict.practicedCharDetails[0].strokeCount, 5);
  assert.equal(sameWeekConflict.practicedCharDetails[0].practicedAt, '2026-12-18T12:00:00.000Z');

  // Different-week conflict keeps newer week's weeklyCheckins and lastActiveDate
  const olderWeekConflict = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      xpEarned: 100,
      lastStreakDate: '2026-12-10', // Previous week (Mon 2026-12-07)
      profile: { lastActiveDate: '2026-12-10' },
      weeklyCheckins: [false, false, true, true, false, false, false],
    },
    { ...newLearner, reviewsCompletedToday: 12, profile: { ...newLearner.profile, reviewsCompletedToday: 12, lastActiveDate: '2026-12-18' } },
    { baseUpdatedAt: '2026-12-10T00:00:00.000Z' },
    '2026-12-18T12:15:00.000Z'
  );
  assert.deepEqual(olderWeekConflict.weeklyCheckins, [true, false, false, false, true, false, false]);
  assert.equal(olderWeekConflict.reviewsCompletedToday, 12);
  assert.equal(olderWeekConflict.profile.lastActiveDate, '2026-12-18');

  // Active fresh device (isFreshStart: true, xpEarned: 400) merging into legacy (isFreshStart: false, xpEarned: 240)
  // keeps legacy scalar prefs, preserves new alerts/chat without mid-thread welcome, advances lastActiveDate, and keeps iOS back-filled dailyCheckins
  const legacyProfile = normalizeBackupPayload(
    'default',
    {
      isFreshStart: false,
      learnerName: 'Legacy',
      xpEarned: 240,
      lastStreakDate: '2026-12-10',
      profile: { lastActiveDate: '2026-12-10' },
      notifications: [{ id: 'n-1', title: 'Old', body: '', time: '2d', unread: false, icon: 'star' }],
      chatMessages: [{ id: 'm-1', sender: 'user', text: 'Earlier' }],
      dailyCheckins: [{ dateIso: '2026-12-14', completedMinutes: 10, reviewsCount: 1 }],
      weeklyCheckins: [true, false, false, false, false, false, false],
    },
    null,
    '2026-12-10T10:00:00.000Z'
  );
  const freshIntoLegacy = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      learnerName: 'Fresh',
      xpEarned: 400,
      reviewsCompletedToday: 5,
      lastStreakDate: '2026-12-16',
      profile: { lastActiveDate: '2026-12-16' },
      notifications: [{ id: 'n-2', title: 'Unlocked JLPT N4!', body: '', time: 'now', unread: true, icon: 'flame' }],
      chatMessages: [
        { id: 'welcome', sender: 'ai', text: 'Welcome' },
        { id: 'u-2', sender: 'user', text: 'New question' },
      ],
      dailyCheckins: [{ dateIso: '2026-12-16', completedMinutes: 8, reviewsCount: 5 }],
      weeklyCheckins: [false, false, true, false, false, false, false],
    },
    legacyProfile,
    { baseUpdatedAt: '2026-12-09T00:00:00.000Z' },
    '2026-12-16T12:00:00.000Z'
  );
  assert.equal(freshIntoLegacy.learnerName, 'Legacy');
  assert.equal(freshIntoLegacy.xpEarned, 400);
  assert.equal(freshIntoLegacy.profile.lastActiveDate, '2026-12-16');
  assert.deepEqual(freshIntoLegacy.notifications.map((n) => n.id), ['n-2', 'n-1']);
  assert.deepEqual(freshIntoLegacy.chatMessages.map((m) => m.id), ['m-1', 'u-2']);
  assert.deepEqual(freshIntoLegacy.weeklyCheckins, [true, false, true, false, false, false, false]);

  // Web omits profile: lastActiveDate follows lastStreakDate across UTC midnight and stale same-date pushes
  const wedWithReviews = { ...newLearner, lastStreakDate: '2026-12-16', reviewsCompletedToday: 12, profile: { ...newLearner.profile, lastStreakDate: '2026-12-16', reviewsCompletedToday: 12, lastActiveDate: '2026-12-16' } };
  const staleWebSameDate = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 150, lastStreakDate: '2026-12-16', reviewsCompletedToday: 0, savedGrammarIds: ['g-bookmark'] },
    wedWithReviews,
    { baseUpdatedAt: '2026-12-15T00:00:00.000Z' },
    '2026-12-18T10:00:00.000Z'
  );
  assert.equal(staleWebSameDate.profile.lastActiveDate, '2026-12-16');
  assert.equal(staleWebSameDate.reviewsCompletedToday, 12);

  const utcMinus8 = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 200, lastStreakDate: '2026-12-17', reviewsCompletedToday: 13 },
    wedWithReviews,
    { baseUpdatedAt: '2026-12-15T00:00:00.000Z' },
    '2026-12-18T04:00:00.000Z'
  );
  assert.equal(utcMinus8.profile.lastActiveDate, '2026-12-17');

  const utcPlus7 = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 220, lastStreakDate: '2026-12-18', reviewsCompletedToday: 5 },
    wedWithReviews,
    { baseUpdatedAt: wedWithReviews.updatedAt },
    '2026-12-17T18:00:00.000Z'
  );
  assert.equal(utcPlus7.profile.lastActiveDate, '2026-12-18');

  const legacyNoStreak = normalizeBackupPayload(
    'default',
    { isFreshStart: false, lastStreakDate: null, reviewsCompletedToday: 12, profile: { lastActiveDate: '2026-12-10' } },
    null,
    '2026-12-10T10:00:00.000Z'
  );
  const newerNullStreak = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, lastStreakDate: null, reviewsCompletedToday: 0, savedGrammarIds: ['g-1'], profile: { lastActiveDate: '2026-12-18' } },
    legacyNoStreak,
    undefined,
    '2026-12-18T10:00:00.000Z'
  );
  assert.equal(newerNullStreak.profile.lastActiveDate, '2026-12-18');
  assert.equal(newerNullStreak.reviewsCompletedToday, 0);

  // Sole backfilled iOS past-day check-in can be unchecked with matching base, stays protected without base,
  // and does not overwrite established prefs/notifications on a fresh device
  const soleBackfill = normalizeBackupPayload(
    'default',
    { isFreshStart: true, xpEarned: 0, streakDays: 0, lastStreakDate: null, dailyCheckins: [{ dateIso: '2026-12-14', completedMinutes: 10, reviewsCount: 0 }] },
    null,
    '2026-12-16T09:00:00.000Z'
  );
  assert.equal(
    resolveUpsertProfileBackup('default', { isFreshStart: true, xpEarned: 0, streakDays: 0, lastStreakDate: null, dailyCheckins: [] }, soleBackfill, undefined, '2026-12-16T09:05:00.000Z'),
    soleBackfill
  );
  assert.deepEqual(
    resolveUpsertProfileBackup('default', { isFreshStart: true, xpEarned: 0, streakDays: 0, lastStreakDate: null, dailyCheckins: [] }, soleBackfill, { baseUpdatedAt: soleBackfill.updatedAt }, '2026-12-16T09:10:00.000Z').dailyCheckins,
    []
  );
  const freshBackfillMerge = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 0, learnerName: 'Kenji', darkMode: false, lastStreakDate: null, dailyCheckins: [{ dateIso: '2026-12-14', completedMinutes: 10, reviewsCount: 0 }], notifications: [{ id: 'n-welcome', title: 'Welcome', body: '', time: 'now', unread: true, icon: 'bell' }] },
    newLearner,
    undefined,
    '2026-12-18T12:20:00.000Z'
  );
  assert.equal(freshBackfillMerge.learnerName, 'Sakura');
  assert.equal(freshBackfillMerge.darkMode, true);
  assert.deepEqual(freshBackfillMerge.notifications.map((n) => n.id), ['n-1']);
  assert.deepEqual(freshBackfillMerge.dailyCheckins.map((c) => c.dateIso), ['2026-12-14']);
});

test('non-welcome chatMessages count as profile data without overriding established prefs', () => {
  const chatOnly = normalizeBackupPayload(
    'default',
    {
      isFreshStart: true,
      xpEarned: 0,
      chatMessages: [
        { id: 'welcome', sender: 'AI', text: 'Hi', isUser: false },
        { id: 'u-1', sender: 'You', text: 'Explain は vs が', isUser: true },
      ],
    },
    null,
    '2026-12-17T08:00:00.000Z'
  );

  assert.equal(
    resolveUpsertProfileBackup(
      'default',
      { isFreshStart: true, xpEarned: 0, chatMessages: [{ id: 'welcome', sender: 'AI', text: 'Hi', isUser: false }] },
      chatOnly,
      undefined,
      '2026-12-17T08:05:00.000Z'
    ),
    chatOnly
  );

  const cleared = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, xpEarned: 0, chatMessages: [{ id: 'welcome', sender: 'AI', text: 'Hi', isUser: false }] },
    chatOnly,
    { baseUpdatedAt: chatOnly.updatedAt },
    '2026-12-17T08:10:00.000Z'
  );
  assert.deepEqual(cleared.chatMessages.map((m) => m.id), ['welcome']);

  const established = normalizeBackupPayload(
    'default',
    {
      isFreshStart: false,
      xpEarned: 300,
      learnerName: 'Sakura',
      darkMode: true,
      notifications: [{ id: 'n-keep', title: 'Keep', body: '', time: '1m', unread: true, icon: 'star' }],
    },
    null,
    '2026-12-17T09:00:00.000Z'
  );
  const merged = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      xpEarned: 0,
      learnerName: 'Kenji',
      darkMode: false,
      chatMessages: [
        { id: 'welcome', sender: 'AI', text: 'Hi', isUser: false },
        { id: 'u-2', sender: 'You', text: 'What is てしまう?', isUser: true },
      ],
      notifications: [{ id: 'n-fresh', title: 'Fresh', body: '', time: 'now', unread: true, icon: 'bell' }],
    },
    established,
    undefined,
    '2026-12-17T09:05:00.000Z'
  );
  assert.equal(merged.xpEarned, 300);
  assert.equal(merged.learnerName, 'Sakura');
  assert.equal(merged.darkMode, true);
  assert.deepEqual(merged.notifications.map((n) => n.id), ['n-keep']);
  assert.ok(merged.chatMessages.some((m) => m.id === 'u-2'));
});

test('lastActiveDate preserves base.profile.lastActiveDate when lastStreakDate is null', () => {
  const utcPlus7Existing = normalizeBackupPayload(
    'default',
    { isFreshStart: false, lastStreakDate: null, reviewsCompletedToday: 3, profile: { lastActiveDate: '2026-12-18' } },
    null,
    '2026-12-17T17:30:00.000Z'
  );
  const utcPlus7Push = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: false, lastStreakDate: null, reviewsCompletedToday: 5 },
    utcPlus7Existing,
    { baseUpdatedAt: utcPlus7Existing.updatedAt },
    '2026-12-17T18:00:00.000Z'
  );
  assert.equal(utcPlus7Push.profile.lastActiveDate, '2026-12-18');
  assert.equal(utcPlus7Push.reviewsCompletedToday, 5);

  const utcMinus8Existing = normalizeBackupPayload(
    'default',
    { isFreshStart: false, lastStreakDate: null, reviewsCompletedToday: 12, profile: { lastActiveDate: '2026-12-17' } },
    null,
    '2026-12-18T01:00:00.000Z'
  );
  const utcMinus8Conflict = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: true, lastStreakDate: null, reviewsCompletedToday: 0, savedGrammarIds: ['g-1'] },
    utcMinus8Existing,
    undefined,
    '2026-12-18T02:00:00.000Z'
  );
  assert.equal(utcMinus8Conflict.profile.lastActiveDate, '2026-12-17');
  assert.equal(utcMinus8Conflict.reviewsCompletedToday, 12);
});

test('/api/ai/* and /api/tts/elevenlabs validate inputs, cap lengths, and share rate limiting', async () => {
  await withServer({ AI_RATE_LIMIT_PER_MIN: '50' }, { isProduction: false }, async (baseUrl) => {
    const post = (p: string, body: unknown) =>
      fetch(`${baseUrl}${p}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
      });

    assert.equal((await post('/api/ai/chat', [])).status, 400);
    assert.equal((await post('/api/ai/chat', { message: 123 })).status, 400);
    assert.equal((await post('/api/ai/chat', { message: 'a'.repeat(8001) })).status, 400);
    assert.equal((await post('/api/ai/chat', { message: 'hi', history: 'bad' })).status, 400);
    assert.equal((await post('/api/ai/chat', { message: 'hi', apiKey: 42 })).status, 400);
    assert.equal((await post('/api/ai/chat', { message: 'hi', model: 42 })).status, 400);
    assert.equal((await post('/api/ai/chat', { message: 'hi', translationLang: 'x'.repeat(101) })).status, 400);
    const safeHistory = await post('/api/ai/chat', {
      message: 'hi',
      track: 'constructor',
      history: [null, { sender: 'user', text: 99 }, { sender: 'user', text: 'ok' }],
    });
    assert.equal(safeHistory.status, 503);

    assert.equal((await post('/api/ai/generate', [])).status, 400);
    assert.equal((await post('/api/ai/generate', { type: 'invalid' })).status, 400);
    assert.equal((await post('/api/ai/generate', { level: 5 })).status, 400);
    assert.equal((await post('/api/ai/generate', { level: 'N'.repeat(101) })).status, 400);
    assert.equal((await post('/api/ai/generate', { topic: 'T'.repeat(501) })).status, 400);
    assert.equal((await post('/api/ai/generate', { apiKey: {} })).status, 400);
    assert.equal((await post('/api/ai/generate', { type: 'quiz' })).status, 503);

    assert.equal((await post('/api/tts/elevenlabs', [])).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 123 })).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 'a'.repeat(5001) })).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 'hi', voiceId: '../foo' })).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 'hi', voiceId: 'v'.repeat(129) })).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 'hi', model: 'm'.repeat(101) })).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 'hi', apiKey: 99 })).status, 400);
    assert.equal((await post('/api/tts/elevenlabs', { text: 'hi' })).status, 400);
  });

  await withServer({ AI_RATE_LIMIT_PER_MIN: '1' }, { isProduction: false }, async (baseUrl) => {
    const first = await fetch(`${baseUrl}/api/ai/chat`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: '' }),
    });
    assert.equal(first.status, 400);
    const second = await fetch(`${baseUrl}/api/tts/elevenlabs`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: '' }),
    });
    assert.equal(second.status, 429);
  });
});

test('/api/tts/elevenlabs and /api/ai/* handle size caps, timeouts, and malformed AI JSON', async () => {
  const originalFetch = globalThis.fetch;
  let upstreamHandler: (url: string, init?: RequestInit) => Promise<Response> | Response = () => {
    throw new Error('Unexpected upstream fetch');
  };
  globalThis.fetch = (async (input: string | URL | Request, init?: RequestInit) => {
    const url = typeof input === 'string' ? input : input instanceof URL ? input.href : input.url;
    if (url.startsWith('http://127.0.0.1:')) {
      return originalFetch(input, init);
    }
    return upstreamHandler(url, init);
  }) as typeof fetch;

  try {
    await withServer(
      { AI_RATE_LIMIT_PER_MIN: '50', GEMINI_API_KEY: 'test-gemini-key' },
      { isProduction: false },
      async (baseUrl) => {
        const post = (p: string, body: unknown) =>
          fetch(`${baseUrl}${p}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body),
          });

        upstreamHandler = (_url, init) => {
          assert.ok(init?.signal, 'Expected AbortSignal on TTS fetch');
          return new Response(Uint8Array.from([1, 2, 3, 4]), {
            status: 200,
            headers: { 'Content-Type': 'audio/mpeg' },
          });
        };
        const ttsOk = await post('/api/tts/elevenlabs', { text: 'hello', apiKey: 'tts-key' });
        assert.equal(ttsOk.status, 200);
        assert.equal(ttsOk.headers.get('content-type'), 'audio/mpeg');
        assert.deepEqual(Buffer.from(await ttsOk.arrayBuffer()), Buffer.from([1, 2, 3, 4]));

        let declaredCancelled = false;
        upstreamHandler = () => {
          const stream = new ReadableStream<Uint8Array>({
            cancel() {
              declaredCancelled = true;
            },
          });
          return new Response(stream, {
            status: 200,
            headers: { 'Content-Length': String(10 * 1024 * 1024 + 1) },
          });
        };
        const ttsTooBigHeader = await post('/api/tts/elevenlabs', { text: 'hello', apiKey: 'tts-key' });
        assert.equal(ttsTooBigHeader.status, 502);
        assert.equal(declaredCancelled, true);

        let chunkCancelled = false;
        let chunksEmitted = 0;
        upstreamHandler = () => {
          const chunk = new Uint8Array(2 * 1024 * 1024);
          const stream = new ReadableStream<Uint8Array>({
            pull(controller) {
              chunksEmitted += 1;
              controller.enqueue(chunk);
            },
            cancel() {
              chunkCancelled = true;
            },
          }, { highWaterMark: 0 });
          return new Response(stream, { status: 200 });
        };
        const ttsTooBigStream = await post('/api/tts/elevenlabs', { text: 'hello', apiKey: 'tts-key' });
        assert.equal(ttsTooBigStream.status, 502);
        assert.equal(chunkCancelled, true);
        assert.equal(chunksEmitted, 6);

        let errCancelled = false;
        upstreamHandler = () => {
          const stream = new ReadableStream<Uint8Array>({
            cancel() {
              errCancelled = true;
            },
          });
          return new Response(stream, {
            status: 502,
            headers: { 'Content-Length': String(128 * 1024) },
          });
        };
        const ttsHugeErr = await post('/api/tts/elevenlabs', { text: 'hello', apiKey: 'tts-key' });
        assert.equal(ttsHugeErr.status, 502);
        assert.equal(errCancelled, true);
        assert.deepEqual(await ttsHugeErr.json(), { error: 'ElevenLabs TTS error' });

        upstreamHandler = () => {
          throw new DOMException('timed out', 'TimeoutError');
        };
        const ttsTimeout = await post('/api/tts/elevenlabs', { text: 'hello', apiKey: 'tts-key' });
        assert.equal(ttsTimeout.status, 504);

        upstreamHandler = (_url, init) => {
          assert.ok(init?.signal, 'Expected AbortSignal on Gemini fetch');
          throw new DOMException('aborted', 'AbortError');
        };
        const chatTimeout = await post('/api/ai/chat', { message: 'hello' });
        assert.equal(chatTimeout.status, 504);

        upstreamHandler = () =>
          new Response(
            JSON.stringify({
              candidates: [{ content: { parts: [{ text: '{bad' }] } }],
            }),
            { status: 200, headers: { 'Content-Type': 'application/json' } }
          );
        const genBadJson = await post('/api/ai/generate', { type: 'flashcards' });
        assert.equal(genBadJson.status, 502);
      }
    );
  } finally {
    globalThis.fetch = originalFetch;
  }
});
