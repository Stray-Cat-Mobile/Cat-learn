export type HapticStyle = 'selection' | 'light' | 'medium' | 'success' | 'warning' | 'error';

const PATTERNS: Record<HapticStyle, number | number[]> = {
  selection: 6,
  light: 10,
  medium: 18,
  success: [12, 30, 16],
  warning: [16, 40, 16],
  error: [22, 30, 22, 30, 22],
};

export function triggerHaptic(style: HapticStyle = 'light', enabled = true): void {
  if (!enabled || typeof navigator === 'undefined') return;
  if ('vibrate' in navigator && typeof navigator.vibrate === 'function') {
    try {
      navigator.vibrate(PATTERNS[style]);
    } catch {
      // ignore unsupported environments
    }
  }
}
