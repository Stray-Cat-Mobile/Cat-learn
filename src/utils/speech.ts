import type { VoicePreset } from '../types';

export function speakUtterance(
  text: string,
  lang: string,
  preset: VoicePreset = 'keiko',
  rateOverride?: number
): boolean {
  if (typeof window === 'undefined' || !('speechSynthesis' in window)) {
    return false;
  }
  try {
    window.speechSynthesis.cancel();
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = lang || 'ja-JP';

    if (typeof rateOverride === 'number') {
      utterance.rate = rateOverride;
    } else if (preset === 'haruka') {
      utterance.rate = 0.82;
    } else {
      utterance.rate = 1.0;
    }

    if (preset === 'kenji') {
      utterance.pitch = 0.88;
    } else if (preset === 'haruka') {
      utterance.pitch = 1.05;
    } else {
      utterance.pitch = 1.0;
    }

    const voices = window.speechSynthesis.getVoices();
    const langPrefix = (lang || 'ja-JP').split('-')[0].toLowerCase();
    const matching = voices.filter((v) => v.lang.toLowerCase().startsWith(langPrefix));
    if (matching.length > 0) {
      if (preset === 'kenji') {
        const male = matching.find((v) => /male|kenji|ichiro|david|daniel/i.test(v.name));
        utterance.voice = male || matching[matching.length - 1];
      } else {
        utterance.voice = matching[0];
      }
    }

    window.speechSynthesis.speak(utterance);
    return true;
  } catch {
    return false;
  }
}
