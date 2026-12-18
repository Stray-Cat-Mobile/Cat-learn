import type { VoicePreset } from '../types';
import { fetchWithTimeout } from './apiBase';

const DEFAULT_ELEVENLABS_VOICES: Record<VoicePreset, string> = {
  keiko: 'EXAVITQu4vr4xnSDxMaL', // Sarah (warm natural female)
  kenji: 'pNInz6obpgDQGcFmaJgB', // Adam (calm male)
  haruka: 'XB0fDUnXU5powFXDhCwa', // Charlotte (clear, slightly slower)
};

let activeAudioEl: HTMLAudioElement | null = null;
let speechSeq = 0;
const audioUrlCache = new Map<string, string>();

export function stopActiveAudio(): void {
  speechSeq += 1;
  if (activeAudioEl) {
    try {
      activeAudioEl.pause();
      activeAudioEl.currentTime = 0;
    } catch {
      // ignore
    }
    activeAudioEl = null;
  }
  if (typeof window !== 'undefined' && 'speechSynthesis' in window) {
    try {
      window.speechSynthesis.cancel();
    } catch {
      // ignore
    }
  }
}

function readElevenLabsConfig(): {
  apiKey: string;
  voiceId: string;
  model: string;
} {
  if (typeof window === 'undefined') {
    return { apiKey: '', voiceId: '', model: 'eleven_multilingual_v2' };
  }
  try {
    return {
      apiKey: (localStorage.getItem('bunpro_elevenlabs_api_key') || '').trim(),
      voiceId: (localStorage.getItem('bunpro_elevenlabs_voice_id') || '').trim(),
      model:
        (localStorage.getItem('bunpro_elevenlabs_model') || '').trim() ||
        'eleven_multilingual_v2',
    };
  } catch {
    return { apiKey: '', voiceId: '', model: 'eleven_multilingual_v2' };
  }
}

function speakWithBrowserSynthesis(
  text: string,
  lang: string,
  preset: VoicePreset,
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

async function fetchAndPlayElevenLabs(
  text: string,
  preset: VoicePreset,
  apiKey: string,
  voiceIdOverride: string,
  model: string,
  seq: number,
  rateOverride?: number
): Promise<void> {
  const effectiveVoiceId =
    voiceIdOverride.trim() || DEFAULT_ELEVENLABS_VOICES[preset] || DEFAULT_ELEVENLABS_VOICES.keiko;
  const effectiveModel = model.trim() || 'eleven_multilingual_v2';
  const cacheKey = `${effectiveVoiceId}|${effectiveModel}|${text}`;

  let objectUrl = audioUrlCache.get(cacheKey);
  if (!objectUrl) {
    const res = await fetchWithTimeout(
      `https://api.elevenlabs.io/v1/text-to-speech/${encodeURIComponent(effectiveVoiceId)}`,
      {
        method: 'POST',
        headers: {
          'xi-api-key': apiKey,
          'Content-Type': 'application/json',
          Accept: 'audio/mpeg',
        },
        body: JSON.stringify({
          text,
          model_id: effectiveModel,
          voice_settings: {
            stability: 0.5,
            similarity_boost: 0.75,
          },
        }),
      },
      20_000
    );
    if (seq !== speechSeq) return;
    if (!res.ok) {
      const errTxt = await res.text().catch(() => '');
      if (seq !== speechSeq) return;
      throw new Error(errTxt || `ElevenLabs HTTP ${res.status}`);
    }
    const blob = await res.blob();
    if (seq !== speechSeq) return;
    objectUrl = URL.createObjectURL(blob);
    if (audioUrlCache.size >= 25) {
      const oldestKey = audioUrlCache.keys().next().value;
      if (oldestKey) {
        const oldestUrl = audioUrlCache.get(oldestKey);
        if (oldestUrl) URL.revokeObjectURL(oldestUrl);
        audioUrlCache.delete(oldestKey);
      }
    }
    audioUrlCache.set(cacheKey, objectUrl);
  }

  if (seq !== speechSeq) return;
  const audio = new Audio(objectUrl);
  audio.playbackRate =
    typeof rateOverride === 'number'
      ? rateOverride
      : preset === 'haruka'
      ? 0.85
      : 1.0;
  activeAudioEl = audio;
  await audio.play();
}

export function speakUtterance(
  text: string,
  lang: string,
  preset: VoicePreset = 'keiko',
  rateOverride?: number
): boolean {
  const trimmed = text.trim();
  if (!trimmed) return false;
  stopActiveAudio();
  const seq = speechSeq;

  const config = readElevenLabsConfig();
  if (config.apiKey) {
    void fetchAndPlayElevenLabs(
      trimmed,
      preset,
      config.apiKey,
      config.voiceId,
      config.model,
      seq,
      rateOverride
    ).catch(() => {
      if (seq !== speechSeq) return;
      speakWithBrowserSynthesis(trimmed, lang, preset, rateOverride);
    });
    return true;
  }

  return speakWithBrowserSynthesis(trimmed, lang, preset, rateOverride);
}

export async function testElevenLabsSpeech(
  text: string,
  lang: string,
  preset: VoicePreset,
  apiKey: string,
  voiceId: string,
  model: string
): Promise<{ ok: boolean; error?: string }> {
  const cleanKey = apiKey.trim();
  if (!cleanKey) {
    return { ok: false, error: 'Please enter an ElevenLabs API key first.' };
  }
  stopActiveAudio();
  const seq = speechSeq;
  try {
    await fetchAndPlayElevenLabs(text.trim(), preset, cleanKey, voiceId, model, seq);
    return { ok: true };
  } catch (err) {
    const msg = err instanceof Error ? err.message : 'ElevenLabs request failed';
    if (seq === speechSeq) {
      speakWithBrowserSynthesis(text.trim(), lang, preset);
    }
    return { ok: false, error: msg };
  }
}
