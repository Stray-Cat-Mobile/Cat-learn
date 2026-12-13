export const BACKEND_URL_STORAGE_KEY = 'bunpro_ai_server_url';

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

export function buildApiUrl(path: string, overrideBase?: string): string {
  const cleanPath = path.startsWith('/') ? path : `/${path}`;
  const base =
    typeof overrideBase === 'string'
      ? normalizeServerUrl(overrideBase)
      : getStoredBackendUrl();
  return base ? `${base}${cleanPath}` : cleanPath;
}
