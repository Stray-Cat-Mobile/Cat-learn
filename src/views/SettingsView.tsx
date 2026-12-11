import { useEffect, useState } from 'react';
import { MainAppBar } from '../components/AppBar';
import { IosSheet } from '../components/IosSheet';
import { PWAInstallButton } from '../components/PWAInstallButton';
import {
  useApp,
  type SrsMultiplier,
  type TranslationLang,
} from '../context/AppContext';
import { TRACK_META } from '../data/tracksData';
import type { VoicePreset } from '../types';
import { speakUtterance, testElevenLabsSpeech } from '../utils/speech';

const MULTIPLIERS: SrsMultiplier[] = ['0.75x', '1.0x', '1.25x', '1.5x'];
const TRANSLATION_LANGS: TranslationLang[] = ['English', 'Vietnamese', 'Japanese'];
const VOICE_LABELS: Record<VoicePreset, string> = {
  keiko: 'Keiko',
  kenji: 'Kenji',
  haruka: 'Haruka',
};
const GEMINI_MODELS = ['gemini-2.5-flash', 'gemini-2.5-pro', 'gemini-2.0-flash'];
const ELEVENLABS_MODELS = [
  { id: 'eleven_multilingual_v2', label: 'Multilingual v2 (JP / EN / ZH / KO)' },
  { id: 'eleven_flash_v2_5', label: 'Flash v2.5 (Fast Low-Latency)' },
  { id: 'eleven_turbo_v2_5', label: 'Turbo v2.5 (Balanced)' },
];

export function SettingsView() {
  const {
    activeTrack,
    darkMode,
    setDarkMode,
    voicePreset,
    setVoicePreset,
    srsMultiplier,
    setSrsMultiplier,
    vacationMode,
    setVacationMode,
    hapticsEnabled,
    setHapticsEnabled,
    translationLang,
    setTranslationLang,
    furiganaOn,
    setFuriganaOn,
    exportProgressJson,
    resetAllProgress,
    navigate,
    showToast,
    geminiApiKey,
    setGeminiApiKey,
    geminiModel,
    setGeminiModel,
    elevenLabsApiKey,
    setElevenLabsApiKey,
    elevenLabsVoiceId,
    setElevenLabsVoiceId,
    elevenLabsModel,
    setElevenLabsModel,
    streakDays,
  } = useApp();

  const meta = TRACK_META[activeTrack];
  const [resetSheetOpen, setResetSheetOpen] = useState(false);

  const [geminiKeyDraft, setGeminiKeyDraft] = useState(geminiApiKey);
  const [geminiModelDraft, setGeminiModelDraft] = useState(geminiModel);
  const [showGeminiKey, setShowGeminiKey] = useState(false);

  const [elevenKeyDraft, setElevenKeyDraft] = useState(elevenLabsApiKey);
  const [elevenVoiceDraft, setElevenVoiceDraft] = useState(elevenLabsVoiceId);
  const [elevenModelDraft, setElevenModelDraft] = useState(elevenLabsModel);
  const [showElevenKey, setShowElevenKey] = useState(false);
  const [testingEleven, setTestingEleven] = useState(false);

  useEffect(() => {
    setGeminiKeyDraft(geminiApiKey);
    setGeminiModelDraft(geminiModel);
  }, [geminiApiKey, geminiModel]);

  useEffect(() => {
    setElevenKeyDraft(elevenLabsApiKey);
    setElevenVoiceDraft(elevenLabsVoiceId);
    setElevenModelDraft(elevenLabsModel);
  }, [elevenLabsApiKey, elevenLabsVoiceId, elevenLabsModel]);

  const cycleMultiplier = () => {
    const idx = MULTIPLIERS.indexOf(srsMultiplier);
    const next = MULTIPLIERS[(idx + 1) % MULTIPLIERS.length];
    setSrsMultiplier(next);
    showToast(`SRS Interval set to ${next}`);
  };

  const cycleTranslationLang = () => {
    const idx = TRANSLATION_LANGS.indexOf(translationLang);
    const next = TRANSLATION_LANGS[(idx + 1) % TRANSLATION_LANGS.length];
    setTranslationLang(next);
    showToast(`Translation language: ${next}`);
  };

  const handleSaveGemini = () => {
    setGeminiApiKey(geminiKeyDraft.trim());
    setGeminiModel(geminiModelDraft);
    showToast(geminiKeyDraft.trim() ? 'Gemini API key saved' : 'Gemini key cleared (server default)');
  };

  const handleClearGemini = () => {
    setGeminiKeyDraft('');
    setGeminiApiKey('');
    showToast('Gemini API key cleared');
  };

  const handleSaveElevenLabs = () => {
    setElevenLabsApiKey(elevenKeyDraft.trim());
    setElevenLabsVoiceId(elevenVoiceDraft.trim());
    setElevenLabsModel(elevenModelDraft);
    showToast(
      elevenKeyDraft.trim()
        ? 'ElevenLabs (11Labs) API saved'
        : 'ElevenLabs key cleared (using built-in voice)'
    );
  };

  const handleClearElevenLabs = () => {
    setElevenKeyDraft('');
    setElevenVoiceDraft('');
    setElevenLabsApiKey('');
    setElevenLabsVoiceId('');
    showToast('ElevenLabs API key cleared');
  };

  const handleTestElevenLabs = async () => {
    const key = elevenKeyDraft.trim();
    if (!key) {
      showToast('Enter your ElevenLabs API key first');
      return;
    }
    setElevenLabsApiKey(key);
    setElevenLabsVoiceId(elevenVoiceDraft.trim());
    setElevenLabsModel(elevenModelDraft);
    setTestingEleven(true);
    const sample =
      activeTrack === 'jlpt'
        ? '明日テストがあるので、今夜は寝るわけにはいかない。'
        : 'Welcome to Bunpro voice preview powered by ElevenLabs.';
    const res = await testElevenLabsSpeech(
      sample,
      meta.langCode,
      voicePreset,
      key,
      elevenVoiceDraft.trim(),
      elevenModelDraft
    );
    setTestingEleven(false);
    if (res.ok) {
      showToast('Playing ElevenLabs voice preview');
    } else {
      showToast(`11Labs error: ${res.error || 'Fallback voice used'}`);
    }
  };

  const handleExportProgress = () => {
    try {
      const json = exportProgressJson();
      const blob = new Blob([json], { type: 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `bunpro-backup-${new Date().toISOString().slice(0, 10)}.json`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
      showToast('Study progress exported (JSON)');
    } catch {
      showToast('Could not export backup');
    }
  };

  const hasGeminiKey = Boolean(geminiApiKey.trim());
  const hasElevenKey = Boolean(elevenLabsApiKey.trim());

  return (
    <div className="flex flex-col">
      <MainAppBar title="Settings" />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        {/* Prominent Group 0: API Keys (Gemini & ElevenLabs) */}
        <section aria-label="API Keys (Gemini and ElevenLabs)" className="flex flex-col gap-3">
          <div className="flex items-center justify-between gap-2 flex-wrap">
            <h2 className="font-headline text-headline-sm text-ink">
              API Keys (Gemini &amp; ElevenLabs)
            </h2>
            <span className="font-label text-label-sm bg-surface-2 text-on-surface-2 px-2.5 py-0.5 rounded-full">
              Stored locally on device
            </span>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 items-start">
            {/* Google Gemini API Card */}
            <article className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2.5 min-w-0">
                  <div className="w-9 h-9 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                      auto_awesome
                    </span>
                  </div>
                  <div className="flex flex-col min-w-0">
                    <span className="font-title text-title-md text-ink">Google Gemini API</span>
                    <span className="font-body text-body-sm text-ink-2">
                      Powers AI Tutor chat &amp; lesson generator
                    </span>
                  </div>
                </div>
                <span
                  className={`font-label text-label-sm px-2.5 py-0.5 rounded-full shrink-0 ${
                    hasGeminiKey
                      ? 'bg-success text-on-success'
                      : 'bg-surface-2 text-on-surface-2'
                  }`}
                >
                  {hasGeminiKey ? 'Key Set' : 'Not Set'}
                </span>
              </div>

              <div className="flex flex-col gap-1">
                <label htmlFor="settings-gemini-key" className="font-label text-label-sm text-ink-2">
                  Gemini API Key
                </label>
                <div className="flex items-center gap-2">
                  <input
                    id="settings-gemini-key"
                    type={showGeminiKey ? 'text' : 'password'}
                    value={geminiKeyDraft}
                    onChange={(e) => setGeminiKeyDraft(e.target.value)}
                    placeholder="AIza..."
                    autoComplete="off"
                    className="flex-1 min-w-0 bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  />
                  <button
                    type="button"
                    onClick={() => setShowGeminiKey((v) => !v)}
                    aria-label={showGeminiKey ? 'Hide Gemini key' : 'Show Gemini key'}
                    className="w-9 h-9 rounded-xl bg-surface-2 border border-line text-ink-2 flex items-center justify-center shrink-0 cursor-pointer"
                  >
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                      {showGeminiKey ? 'visibility_off' : 'visibility'}
                    </span>
                  </button>
                </div>
              </div>

              <div className="flex flex-col gap-1">
                <label htmlFor="settings-gemini-model" className="font-label text-label-sm text-ink-2">
                  Gemini Model
                </label>
                <select
                  id="settings-gemini-model"
                  value={geminiModelDraft}
                  onChange={(e) => setGeminiModelDraft(e.target.value)}
                  className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                >
                  {GEMINI_MODELS.map((m) => (
                    <option key={m} value={m}>
                      {m}
                    </option>
                  ))}
                </select>
              </div>

              <div className="flex items-center gap-2 pt-1">
                <button
                  type="button"
                  onClick={handleSaveGemini}
                  className="flex-1 py-2.5 px-4 rounded-full bg-primary text-on-primary font-label text-label-md hover:opacity-95 cursor-pointer ios-press"
                >
                  Save Gemini Key
                </button>
                {hasGeminiKey && (
                  <button
                    type="button"
                    onClick={handleClearGemini}
                    className="py-2.5 px-4 rounded-full bg-surface-2 border border-line text-ink-2 font-label text-label-md hover:text-danger cursor-pointer ios-press"
                  >
                    Clear
                  </button>
                )}
              </div>
            </article>

            {/* ElevenLabs (11Labs) API Card */}
            <article className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2.5 min-w-0">
                  <div className="w-9 h-9 rounded-full bg-secondary text-on-secondary flex items-center justify-center shrink-0">
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                      record_voice_over
                    </span>
                  </div>
                  <div className="flex flex-col min-w-0">
                    <span className="font-title text-title-md text-ink">
                      ElevenLabs (11Labs) API
                    </span>
                    <span className="font-body text-body-sm text-ink-2">
                      Natural neural voices for sentences &amp; listening
                    </span>
                  </div>
                </div>
                <span
                  className={`font-label text-label-sm px-2.5 py-0.5 rounded-full shrink-0 ${
                    hasElevenKey
                      ? 'bg-success text-on-success'
                      : 'bg-surface-2 text-on-surface-2'
                  }`}
                >
                  {hasElevenKey ? '11Labs Active' : 'Built-in Voice'}
                </span>
              </div>

              <div className="flex flex-col gap-1">
                <label htmlFor="settings-eleven-key" className="font-label text-label-sm text-ink-2">
                  ElevenLabs API Key
                </label>
                <div className="flex items-center gap-2">
                  <input
                    id="settings-eleven-key"
                    type={showElevenKey ? 'text' : 'password'}
                    value={elevenKeyDraft}
                    onChange={(e) => setElevenKeyDraft(e.target.value)}
                    placeholder="sk_..."
                    autoComplete="off"
                    className="flex-1 min-w-0 bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  />
                  <button
                    type="button"
                    onClick={() => setShowElevenKey((v) => !v)}
                    aria-label={showElevenKey ? 'Hide ElevenLabs key' : 'Show ElevenLabs key'}
                    className="w-9 h-9 rounded-xl bg-surface-2 border border-line text-ink-2 flex items-center justify-center shrink-0 cursor-pointer"
                  >
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                      {showElevenKey ? 'visibility_off' : 'visibility'}
                    </span>
                  </button>
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                <div className="flex flex-col gap-1">
                  <label htmlFor="settings-eleven-voice" className="font-label text-label-sm text-ink-2">
                    Voice ID (Optional)
                  </label>
                  <input
                    id="settings-eleven-voice"
                    type="text"
                    value={elevenVoiceDraft}
                    onChange={(e) => setElevenVoiceDraft(e.target.value)}
                    placeholder="Preset default (or Voice ID)"
                    className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  />
                </div>
                <div className="flex flex-col gap-1">
                  <label htmlFor="settings-eleven-model" className="font-label text-label-sm text-ink-2">
                    11Labs Model
                  </label>
                  <select
                    id="settings-eleven-model"
                    value={elevenModelDraft}
                    onChange={(e) => setElevenModelDraft(e.target.value)}
                    className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  >
                    {ELEVENLABS_MODELS.map((m) => (
                      <option key={m.id} value={m.id}>
                        {m.label}
                      </option>
                    ))}
                  </select>
                </div>
              </div>

              <div className="flex items-center gap-2 flex-wrap pt-1">
                <button
                  type="button"
                  onClick={handleSaveElevenLabs}
                  className="flex-1 py-2.5 px-4 rounded-full bg-primary text-on-primary font-label text-label-md hover:opacity-95 cursor-pointer ios-press"
                >
                  Save 11Labs
                </button>
                <button
                  type="button"
                  disabled={testingEleven}
                  onClick={() => void handleTestElevenLabs()}
                  className="py-2.5 px-4 rounded-full bg-secondary text-on-secondary font-label text-label-md hover:opacity-95 disabled:opacity-60 cursor-pointer ios-press"
                >
                  {testingEleven ? 'Testing…' : 'Test 11Labs Voice'}
                </button>
                {hasElevenKey && (
                  <button
                    type="button"
                    onClick={handleClearElevenLabs}
                    className="py-2.5 px-3.5 rounded-full bg-surface-2 border border-line text-ink-2 font-label text-label-md hover:text-danger cursor-pointer ios-press"
                  >
                    Clear
                  </button>
                )}
              </div>
            </article>
          </div>
        </section>

        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-start">
          {/* Group 1: SRS & Study */}
          <section aria-label="SRS and Study" className="flex flex-col gap-3">
            <h2 className="font-headline text-headline-sm text-ink">SRS &amp; Study</h2>
            <ul className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm overflow-hidden">
              <li>
                <button
                  type="button"
                  onClick={cycleMultiplier}
                  className="w-full p-4 flex items-center justify-between gap-3 text-left hover:bg-surface-2 transition-colors cursor-pointer ios-press"
                >
                  <div className="flex flex-col gap-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="font-title text-title-md text-ink">SRS Interval Multiplier</span>
                      <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-2.5 py-0.5 rounded-full">
                        {srsMultiplier === '1.0x' ? 'Standard (1.0x)' : srsMultiplier}
                      </span>
                    </div>
                    <span className="font-body text-body-sm text-ink-2 text-pretty">
                      Tap to adjust timing intervals for review stages 1 through 10
                    </span>
                  </div>
                  <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                    chevron_right
                  </span>
                </button>
              </li>

              <li className="p-4 flex items-center justify-between gap-3">
                <div className="flex flex-col gap-1 min-w-0">
                  <span className="font-title text-title-md text-ink">Vacation Mode</span>
                  <span className="font-body text-body-sm text-ink-2 text-pretty">
                    Freeze your {streakDays}-day streak while away from reviews
                  </span>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={vacationMode}
                  aria-label="Vacation Mode"
                  onClick={() => {
                    const next = !vacationMode;
                    setVacationMode(next);
                    showToast(next ? 'Vacation Mode enabled — streak frozen' : 'Vacation Mode disabled');
                  }}
                  className={`relative inline-flex h-[31px] w-[51px] shrink-0 cursor-pointer rounded-full border border-transparent transition-colors duration-200 ${
                    vacationMode ? 'bg-success' : 'bg-surface-2 border-line'
                  }`}
                >
                  <span
                    className={`inline-block h-[27px] w-[27px] translate-y-[1px] rounded-full bg-white shadow-sm transition-transform duration-200 ${
                      vacationMode ? 'translate-x-[21px]' : 'translate-x-[2px]'
                    }`}
                  />
                </button>
              </li>

              <li className="p-4 flex items-center justify-between gap-3">
                <div className="flex flex-col gap-1 min-w-0">
                  <span className="font-title text-title-md text-ink">iOS Haptic Feedback</span>
                  <span className="font-body text-body-sm text-ink-2 text-pretty">
                    Subtle tactile response on card flips, grading, and navigation
                  </span>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={hapticsEnabled}
                  aria-label="Haptic Feedback"
                  onClick={() => {
                    const next = !hapticsEnabled;
                    setHapticsEnabled(next);
                    showToast(next ? 'Haptic feedback enabled' : 'Haptic feedback off');
                  }}
                  className={`relative inline-flex h-[31px] w-[51px] shrink-0 cursor-pointer rounded-full border border-transparent transition-colors duration-200 ${
                    hapticsEnabled ? 'bg-success' : 'bg-surface-2 border-line'
                  }`}
                >
                  <span
                    className={`inline-block h-[27px] w-[27px] translate-y-[1px] rounded-full bg-white shadow-sm transition-transform duration-200 ${
                      hapticsEnabled ? 'translate-x-[21px]' : 'translate-x-[2px]'
                    }`}
                  />
                </button>
              </li>
            </ul>

            {/* Group 3: iOS App & Data */}
            <div className="flex flex-col gap-3 pt-2">
              <h2 className="font-headline text-headline-sm text-ink">iOS App &amp; Data</h2>
              <ul className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm overflow-hidden">
                <li>
                  <PWAInstallButton variant="row" alwaysShowGuide />
                </li>
                <li>
                  <button
                    type="button"
                    onClick={handleExportProgress}
                    className="w-full p-4 flex items-center justify-between gap-3 text-left hover:bg-surface-2 transition-colors cursor-pointer ios-press"
                  >
                    <div className="flex flex-col gap-0.5 min-w-0">
                      <span className="font-title text-title-md text-ink">Export Study Backup</span>
                      <span className="font-body text-body-sm text-ink-2">
                        Download your SRS progress, custom cards, and history as JSON
                      </span>
                    </div>
                    <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                      download
                    </span>
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => setResetSheetOpen(true)}
                    className="w-full p-4 flex items-center justify-between gap-3 text-left hover:bg-danger/5 transition-colors cursor-pointer ios-press"
                  >
                    <div className="flex flex-col gap-0.5 min-w-0">
                      <span className="font-title text-title-md text-danger">Reset Study Progress</span>
                      <span className="font-body text-body-sm text-ink-2">
                        Reset XP, streak, SRS stages, history, and preferences to zero
                      </span>
                    </div>
                    <span className="material-symbols-outlined text-danger text-[20px] shrink-0" aria-hidden="true">
                      restart_alt
                    </span>
                  </button>
                </li>
              </ul>
            </div>
          </section>

          {/* Group 2: Audio & Display */}
          <section aria-label="Audio and Display" className="flex flex-col gap-3">
            <h2 className="font-headline text-headline-sm text-ink">Audio &amp; Display</h2>
            <ul className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm overflow-hidden">
              <li className="p-4 flex flex-col gap-3">
                <div className="flex items-center justify-between gap-2">
                  <div className="flex flex-col gap-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="font-title text-title-md text-ink">Native Audio Voice</span>
                      <span className="font-label text-label-sm bg-surface-2 text-on-surface-2 px-2.5 py-0.5 rounded-full">
                        {VOICE_LABELS[voicePreset]}
                      </span>
                      {hasElevenKey && (
                        <span className="font-label text-label-sm bg-secondary text-on-secondary px-2.5 py-0.5 rounded-full">
                          11Labs
                        </span>
                      )}
                    </div>
                    <span className="font-body text-body-sm text-ink-2 text-pretty">
                      Choose speech persona for example sentences and reading audio
                    </span>
                  </div>
                  <button
                    type="button"
                    onClick={() => {
                      speakUtterance(
                        activeTrack === 'jlpt'
                          ? '明日テストがあるので、今夜は寝るわけにはいかない。'
                          : 'Welcome to Bunpro audio preview.',
                        meta.langCode,
                        voicePreset
                      );
                      showToast(
                        hasElevenKey
                          ? `Previewing ${VOICE_LABELS[voicePreset]} (11Labs)`
                          : `Previewing ${VOICE_LABELS[voicePreset]} voice`
                      );
                    }}
                    aria-label="Test voice preset"
                    className="w-9 h-9 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft flex items-center justify-center shrink-0 cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">volume_up</span>
                  </button>
                </div>

                <div className="flex flex-col gap-1.5">
                  <label htmlFor="voice-preset-select" className="font-label text-label-sm text-ink-2">
                    Voice Preset
                  </label>
                  <select
                    id="voice-preset-select"
                    value={voicePreset}
                    onChange={(e) => {
                      const v = e.target.value as VoicePreset;
                      setVoicePreset(v);
                      showToast(`Voice preset: ${VOICE_LABELS[v]}`);
                    }}
                    className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  >
                    <option value="keiko">Keiko (Natural Female · Built-in / 11Labs)</option>
                    <option value="kenji">Kenji (Calm Male · Built-in / 11Labs)</option>
                    <option value="haruka">Haruka (Slow Clear · Built-in / 11Labs)</option>
                  </select>
                </div>
              </li>

              <li>
                <button
                  type="button"
                  onClick={cycleTranslationLang}
                  className="w-full p-4 flex items-center justify-between gap-3 text-left hover:bg-surface-2 transition-colors cursor-pointer ios-press"
                >
                  <div className="flex flex-col gap-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="font-title text-title-md text-ink">Translation Language</span>
                      <span className="font-label text-label-sm bg-surface-2 text-on-surface-2 px-2.5 py-0.5 rounded-full">
                        {translationLang}
                      </span>
                    </div>
                    <span className="font-body text-body-sm text-ink-2 text-pretty">
                      Primary glosses and AI grammar explanations language
                    </span>
                  </div>
                  <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                    chevron_right
                  </span>
                </button>
              </li>

              <li>
                <button
                  type="button"
                  onClick={() => {
                    const next = !furiganaOn;
                    setFuriganaOn(next);
                    showToast(next ? 'Furigana Display: Always Show' : 'Furigana Display: Off');
                  }}
                  className="w-full p-4 flex items-center justify-between gap-3 text-left hover:bg-surface-2 transition-colors cursor-pointer ios-press"
                >
                  <div className="flex flex-col gap-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="font-title text-title-md text-ink">Furigana Display</span>
                      <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-2.5 py-0.5 rounded-full">
                        {furiganaOn ? 'Always Show' : 'Hidden'}
                      </span>
                    </div>
                    <span className="font-body text-body-sm text-ink-2 text-pretty">
                      Show reading guides above kanji compounds
                    </span>
                  </div>
                  <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                    chevron_right
                  </span>
                </button>
              </li>

              <li className="p-4 flex items-center justify-between gap-3">
                <div className="flex flex-col gap-1 min-w-0">
                  <span className="font-title text-title-md text-ink">Dark Mode</span>
                  <span className="font-body text-body-sm text-ink-2 text-pretty">
                    Use dark theme for late night study sessions
                  </span>
                </div>
                <button
                  type="button"
                  role="switch"
                  aria-checked={darkMode}
                  aria-label="Dark Mode"
                  onClick={() => {
                    const next = !darkMode;
                    setDarkMode(next);
                    showToast(next ? 'Dark Mode enabled' : 'Light Mode enabled');
                  }}
                  className={`relative inline-flex h-[31px] w-[51px] shrink-0 cursor-pointer rounded-full border border-transparent transition-colors duration-200 ${
                    darkMode ? 'bg-success' : 'bg-surface-2 border-line'
                  }`}
                >
                  <span
                    className={`inline-block h-[27px] w-[27px] translate-y-[1px] rounded-full bg-white shadow-sm transition-transform duration-200 ${
                      darkMode ? 'translate-x-[21px]' : 'translate-x-[2px]'
                    }`}
                  />
                </button>
              </li>
            </ul>

            {/* AI Studio Card */}
            <div className="flex flex-col gap-3 pt-2">
              <div className="flex items-center justify-between gap-2">
                <h2 className="font-headline text-headline-sm text-ink">AI Tutor &amp; Generator</h2>
                <button
                  type="button"
                  onClick={() => navigate('ai-studio')}
                  className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full hover:bg-surface-2 transition-colors cursor-pointer ios-press"
                >
                  Open AI Tutor
                </button>
              </div>
              <div className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3">
                <div className="flex items-center gap-3 min-w-0">
                  <div className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">auto_awesome</span>
                  </div>
                  <div className="flex flex-col gap-0.5 min-w-0">
                    <span className="font-title text-title-md text-ink">AI Lesson Studio</span>
                    <span className="font-body text-body-sm text-ink-2 text-pretty">
                      Generate custom flashcards, mini tests, and graded reading in {translationLang}
                    </span>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => navigate('ai-studio')}
                  className="px-3.5 py-2 rounded-full bg-primary text-on-primary font-label text-label-sm hover:opacity-95 shrink-0 cursor-pointer ios-press"
                >
                  Launch
                </button>
              </div>
            </div>
          </section>
        </div>
      </main>

      {/* Destructive Confirmation iOS Sheet */}
      <IosSheet
        open={resetSheetOpen}
        onClose={() => setResetSheetOpen(false)}
        title="Reset Study Progress?"
        subtitle="Clears all XP, streak, SRS stages, history, saved items, and preferences"
      >
        <div className="flex flex-col gap-3">
          <p className="font-body text-body-md text-ink-2 text-pretty">
            All study progress, custom cards, and preferences will reset to zero/defaults. Your Gemini &amp; ElevenLabs API keys stay preserved.
          </p>
          <button
            type="button"
            onClick={() => {
              resetAllProgress();
              setResetSheetOpen(false);
              showToast('All study data reset to zero');
            }}
            className="w-full py-3 rounded-full bg-danger text-on-danger font-label text-label-lg cursor-pointer ios-press"
          >
            Reset Everything
          </button>
          <button
            type="button"
            onClick={() => setResetSheetOpen(false)}
            className="w-full py-3 rounded-full bg-surface-2 text-ink font-label text-label-lg cursor-pointer ios-press"
          >
            Cancel
          </button>
        </div>
      </IosSheet>
    </div>
  );
}
