export const BACKEND_URL_STORAGE_KEY = 'bunpro_ai_server_url';
// shortcut: single-user SPA keeps the API auth token and optional client API keys in localStorage without server session cookies.
export const API_AUTH_TOKEN_STORAGE_KEY = 'bunpro_api_auth_token';

export function normalizeServerUrl(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return '';
  if (!/^https?:\/\//i.test(trimmed)) {
    return '';
  }
  return trimmed.replace(/\/+$/, '');
}

export function getEnvBackendUrl(): string {
  const envUrl =
    typeof import.meta !== 'undefined' &&
    import.meta.env &&
    typeof import.meta.env.VITE_API_BASE_URL === 'string'
      ? import.meta.env.VITE_API_BASE_URL
      : '';
  return normalizeServerUrl(envUrl);
}

export function getStoredBackendUrl(): string {
  if (typeof window === 'undefined') return getEnvBackendUrl();
  try {
    const stored = localStorage.getItem(BACKEND_URL_STORAGE_KEY);
    if (stored !== null && stored.trim()) {
      const normalized = normalizeServerUrl(stored);
      if (normalized) return normalized;
    }
  } catch {
    // ignore storage errors
  }
  return getEnvBackendUrl();
}

export function saveBackendUrl(raw: string): string {
  const normalized = normalizeServerUrl(raw);
  if (typeof window !== 'undefined') {
    try {
      if (normalized) {
        localStorage.setItem(BACKEND_URL_STORAGE_KEY, normalized);
      } else {
        localStorage.removeItem(BACKEND_URL_STORAGE_KEY);
      }
    } catch {
      // ignore storage errors
    }
  }
  return normalized;
}

export function getStoredApiAuthToken(): string {
  if (typeof window === 'undefined') return '';
  try {
    return (localStorage.getItem(API_AUTH_TOKEN_STORAGE_KEY) ?? '').trim();
  } catch {
    return '';
  }
}

export function saveApiAuthToken(raw: string): string {
  const trimmed = raw.trim();
  if (typeof window !== 'undefined') {
    try {
      if (trimmed) {
        localStorage.setItem(API_AUTH_TOKEN_STORAGE_KEY, trimmed);
      } else {
        localStorage.removeItem(API_AUTH_TOKEN_STORAGE_KEY);
      }
    } catch {
      // ignore storage errors
    }
  }
  return trimmed;
}

export function buildApiHeaders(
  extra?: Record<string, string>,
  overrideToken?: string
): Record<string, string> {
  const headers: Record<string, string> = { ...(extra ?? {}) };
  const token =
    typeof overrideToken === 'string' ? overrideToken.trim() : getStoredApiAuthToken();
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }
  return headers;
}

export function buildApiUrl(path: string, overrideBase?: string): string {
  const cleanPath = path.startsWith('/') ? path : `/${path}`;
  const base =
    typeof overrideBase === 'string'
      ? normalizeServerUrl(overrideBase)
      : getStoredBackendUrl();
  return base ? `${base}${cleanPath}` : cleanPath;
}

export async function fetchWithTimeout(
  input: RequestInfo | URL,
  init?: RequestInit,
  timeoutMs = 15_000
): Promise<Response> {
  const controller = new AbortController();
  const outerSignal = init?.signal;
  const onOuterAbort = () => controller.abort(outerSignal?.reason);
  if (outerSignal) {
    if (outerSignal.aborted) {
      controller.abort(outerSignal.reason);
    } else {
      outerSignal.addEventListener('abort', onOuterAbort, { once: true });
    }
  }
  const timer = setTimeout(() => {
    controller.abort(new Error(`Request timed out after ${Math.round(timeoutMs / 1000)}s`));
  }, timeoutMs);
  try {
    return await fetch(input, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timer);
    outerSignal?.removeEventListener('abort', onOuterAbort);
  }
}
