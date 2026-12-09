import { useState } from 'react';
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
import { speakUtterance } from '../utils/speech';

const MULTIPLIERS: SrsMultiplier[] = ['0.75x', '1.0x', '1.25x', '1.5x'];
const TRANSLATION_LANGS: TranslationLang[] = ['English', 'Vietnamese', 'Japanese'];
const VOICE_LABELS: Record<VoicePreset, string> = {
  keiko: 'Keiko',
  kenji: 'Kenji',
  haruka: 'Haruka',
};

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
  } = useApp();

  const meta = TRACK_META[activeTrack];
  const [resetSheetOpen, setResetSheetOpen] = useState(false);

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

  return (
    <div className="flex flex-col">
      <MainAppBar title="Settings" />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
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
                    Freeze your 28-day streak while away from reviews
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
                        Restore default SRS stages, XP, and custom decks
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
                      showToast(`Previewing ${VOICE_LABELS[voicePreset]} voice`);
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
                    <option value="keiko">Keiko (Natural Female · Built-in)</option>
                    <option value="kenji">Kenji (Calm Male · Built-in)</option>
                    <option value="haruka">Haruka (Slow Clear · Built-in)</option>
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
        subtitle="This restores default SRS stages and clears custom cards"
      >
        <div className="flex flex-col gap-3">
          <p className="font-body text-body-md text-ink-2 text-pretty">
            Consider exporting a JSON backup first. Resetting cannot be undone on this device.
          </p>
          <button
            type="button"
            onClick={() => {
              resetAllProgress();
              setResetSheetOpen(false);
              showToast('Study progress reset');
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
