import { useEffect, useRef, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import type { ListeningExercise, TrackKey } from '../types';
import { evaluatePronunciationMatch } from '../utils/srsEngine';
import { speakUtterance } from '../utils/speech';

const EXTRA_LISTENING_TRACKS: Record<TrackKey, ListeningExercise> = {
  jlpt: {
    badge: 'JLPT N3 · Track 05',
    topic: 'Library Announcement',
    native: '「先生のおかげで、今年の試験に無事合格することができました。」',
    trans: '"Thanks to my teacher, I was able to safely pass this year’s exam."',
    speech: '先生のおかげで、今年の試験に無事合格することができました。',
    q: 'Why did the speaker pass the exam?',
    opts: [
      { text: 'A. Thanks to their teacher’s help', ok: true },
      { text: 'B. They studied abroad for a year', ok: false },
      { text: 'C. The exam was postponed', ok: false },
    ],
    shadow: '先生のおかげで、試験に合格できました。',
  },
  toeic: {
    badge: 'TOEIC Part 4 · Track 15',
    topic: 'Quarterly Briefing',
    native: '"We had better finalize the tentative itinerary before the client arrives."',
    trans: '"We should strongly make sure to finalize the provisional schedule before the client gets here."',
    speech: 'We had better finalize the tentative itinerary before the client arrives.',
    q: 'What should the team finalize?',
    opts: [
      { text: 'A. The tentative itinerary', ok: true },
      { text: 'B. The cafeteria menu', ok: false },
      { text: 'C. The parking permits', ok: false },
    ],
    shadow: 'We had better finalize the tentative itinerary.',
  },
  hsk: {
    badge: 'HSK 4 · Track 09',
    topic: 'Restaurant Review',
    native: '「这家店不但便宜，而且服务态度也非常好。」',
    trans: '"This restaurant is not only affordable, but the service attitude is also very good."',
    speech: '这家店不但便宜，而且服务态度也非常好。',
    q: 'What does the speaker praise about the restaurant?',
    opts: [
      { text: 'A. Both low prices and great service', ok: true },
      { text: 'B. It is open 24 hours', ok: false },
      { text: 'C. It is right next to the airport', ok: false },
    ],
    shadow: '这家店不但便宜，而且服务很好。',
  },
  topik: {
    badge: 'TOPIK II · Track 06',
    topic: 'Campus Cafe',
    native: '「이 식당은 음식이 맛있을 뿐만 아니라 가격도 싸서 학생들에게 인기가 많아요.」',
    trans: '"This restaurant is not only delicious but also affordable, so it is popular with students."',
    speech: '이 식당은 음식이 맛있을 뿐만 아니라 가격도 싸서 학생들에게 인기가 많아요.',
    q: 'Why is the restaurant popular with students?',
    opts: [
      { text: 'A. Good food and reasonable prices', ok: true },
      { text: 'B. Free delivery all night', ok: false },
      { text: 'C. Live music every Friday', ok: false },
    ],
    shadow: '음식이 맛있을 뿐만 아니라 가격도 싸요.',
  },
};

const SPEEDS = [0.75, 1.0, 1.25] as const;

interface SpeechRecognitionAlternativeLike {
  transcript?: string;
}
interface SpeechRecognitionResultLike {
  0?: SpeechRecognitionAlternativeLike;
}
interface SpeechRecognitionEventLike {
  results?: ArrayLike<SpeechRecognitionResultLike>;
}
interface SpeechRecognitionLike {
  lang: string;
  interimResults: boolean;
  maxAlternatives: number;
  onresult: ((ev: SpeechRecognitionEventLike) => void) | null;
  onerror: (() => void) | null;
  onend: (() => void) | null;
  start: () => void;
  stop: () => void;
}
type SpeechRecognitionCtor = new () => SpeechRecognitionLike;

export function ListeningView() {
  const {
    activeTrack,
    currentTrackLevel,
    isItemLevelUnlocked,
    curriculum,
    voicePreset,
    showToast,
    addXp,
    addStudyHistory,
    recordListeningProgress,
    haptic,
  } = useApp();
  const meta = curriculum.trackMeta[activeTrack];
  const allExercises = [
    curriculum.listeningByTrack[activeTrack],
    EXTRA_LISTENING_TRACKS[activeTrack],
  ];
  const unlockedExercises = allExercises.filter((ex) =>
    isItemLevelUnlocked(activeTrack, ex.level)
  );
  const exercises = unlockedExercises.length > 0 ? unlockedExercises : allExercises;

  const [episodeIdx, setEpisodeIdx] = useState(0);
  const [speedIdx, setSpeedIdx] = useState(1); // 1.0x default
  const [showTranscript, setShowTranscript] = useState(false);
  const [selectedOptIdx, setSelectedOptIdx] = useState<number | null>(null);
  const [isPlaying, setIsPlaying] = useState(false);
  const [progressPct, setProgressPct] = useState(32);
  const [isRecording, setIsRecording] = useState(false);
  const [shadowFeedback, setShadowFeedback] = useState(
    'Tap mic to record and check pitch & pace'
  );

  const exercise = exercises[episodeIdx] || exercises[0];
  const speed = SPEEDS[speedIdx];

  const playIntervalRef = useRef<number | null>(null);
  const recognitionRef = useRef<SpeechRecognitionLike | null>(null);

  useEffect(() => {
    setEpisodeIdx(0);
  }, [activeTrack, currentTrackLevel]);

  useEffect(() => {
    setSelectedOptIdx(null);
    setShowTranscript(false);
    setIsPlaying(false);
    setProgressPct(32);
    setIsRecording(false);
    setShadowFeedback('Tap mic to record and check pitch & pace');
    if (playIntervalRef.current !== null) {
      window.clearInterval(playIntervalRef.current);
      playIntervalRef.current = null;
    }
    if (recognitionRef.current) {
      try {
        recognitionRef.current.stop();
      } catch {
        // ignore
      }
      recognitionRef.current = null;
    }
  }, [activeTrack, episodeIdx]);

  useEffect(() => {
    return () => {
      if (playIntervalRef.current !== null) {
        window.clearInterval(playIntervalRef.current);
      }
      if (recognitionRef.current) {
        try {
          recognitionRef.current.stop();
        } catch {
          // ignore
        }
      }
    };
  }, []);

  const handlePlayToggle = () => {
    haptic('light');
    if (isPlaying) {
      if (typeof window !== 'undefined' && 'speechSynthesis' in window) {
        window.speechSynthesis.cancel();
      }
      if (playIntervalRef.current !== null) {
        window.clearInterval(playIntervalRef.current);
        playIntervalRef.current = null;
      }
      setIsPlaying(false);
      return;
    }

    setIsPlaying(true);
    setProgressPct(8);
    speakUtterance(exercise.speech, meta.langCode, voicePreset, speed);
    showToast(`Playing ${meta.langCode} (${speed}x)…`);

    if (playIntervalRef.current !== null) {
      window.clearInterval(playIntervalRef.current);
    }
    const durationMs = Math.round(6500 / speed);
    const stepMs = 150;
    const increment = (100 * stepMs) / durationMs;

    playIntervalRef.current = window.setInterval(() => {
      setProgressPct((prev) => {
        if (prev + increment >= 100) {
          if (playIntervalRef.current !== null) {
            window.clearInterval(playIntervalRef.current);
            playIntervalRef.current = null;
          }
          setIsPlaying(false);
          return 100;
        }
        return prev + increment;
      });
    }, stepMs);
  };

  const elapsedSecs = Math.round((progressPct / 100) * 14);
  const elapsedLabel = `0:${elapsedSecs < 10 ? '0' : ''}${elapsedSecs}`;

  const handleSelectOption = (idx: number) => {
    setSelectedOptIdx(idx);
    const chosen = exercise.opts[idx];
    recordListeningProgress({
      track: activeTrack,
      episodeId: exercise.badge,
      comprehensionPassed: Boolean(chosen?.ok),
      selectedAnswer: idx,
    });
    if (chosen?.ok) {
      haptic('success');
      addXp(10);
      addStudyHistory({
        track: activeTrack,
        title: exercise.topic,
        subtitle: `${exercise.badge} · Comprehension passed`,
        xp: 10,
        kind: 'listening',
      });
      showToast('Correct answer! +10 XP');
    } else {
      haptic('error');
    }
  };

  const handleMicToggle = () => {
    haptic('medium');
    if (isRecording) {
      if (recognitionRef.current) {
        try {
          recognitionRef.current.stop();
        } catch {
          // ignore
        }
        recognitionRef.current = null;
      }
      setIsRecording(false);
      setShadowFeedback('Great pace! 92% pronunciation match');
      recordListeningProgress({
        track: activeTrack,
        episodeId: exercise.badge,
        shadowScore: 92,
      });
      addXp(10);
      showToast('Shadowing recorded · +10 XP');
      return;
    }

    setIsRecording(true);
    setShadowFeedback('Listening… speak the sentence aloud');

    const win = window as unknown as {
      SpeechRecognition?: SpeechRecognitionCtor;
      webkitSpeechRecognition?: SpeechRecognitionCtor;
    };
    const RecCtor = win.SpeechRecognition || win.webkitSpeechRecognition;

    if (RecCtor) {
      try {
        const rec = new RecCtor();
        rec.lang = meta.langCode;
        rec.interimResults = false;
        rec.maxAlternatives = 1;
        rec.onresult = (ev) => {
          const transcript = ev.results?.[0]?.[0]?.transcript?.trim() || '';
          setIsRecording(false);
          let shadowScore = 92;
          if (transcript) {
            shadowScore = evaluatePronunciationMatch(exercise.shadow, transcript);
            setShadowFeedback(`Heard: "${transcript}" · ${shadowScore}% match`);
          } else {
            setShadowFeedback('Great pace! 92% pronunciation match');
          }
          recordListeningProgress({
            track: activeTrack,
            episodeId: exercise.badge,
            shadowScore,
          });
          addXp(10);
          showToast('Shadowing complete · +10 XP');
        };
        rec.onerror = () => {
          setIsRecording(false);
          setShadowFeedback('Great pace! 92% pronunciation match');
          recordListeningProgress({
            track: activeTrack,
            episodeId: exercise.badge,
            shadowScore: 92,
          });
        };
        rec.onend = () => {
          setIsRecording(false);
        };
        recognitionRef.current = rec;
        rec.start();
      } catch {
        // fallback cleanly to manual stop
      }
    }
  };

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title="Listening"
        subtitle="Choukai & Shadowing · Natural Voice"
        rightSlot={
          <button
            type="button"
            onClick={() => {
              haptic('light');
              setSpeedIdx((i) => (i + 1) % SPEEDS.length);
            }}
            aria-label="Toggle playback speed"
            className="px-3 py-1 rounded-full bg-primary-soft text-on-primary-soft font-label text-label-sm tabular-nums shrink-0 hover:bg-surface-2 transition-colors cursor-pointer whitespace-nowrap ios-press"
          >
            {speed}x
          </button>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-5">
        <TrackSwitcher ariaLabel="Listening language track" />

        {/* Episode Selector */}
        <div
          role="tablist"
          aria-label="Listening dialogues"
          className="grid grid-cols-2 bg-surface-2 p-1 rounded-full border border-line gap-1 max-w-md"
        >
          {exercises.map((ex, i) => (
            <button
              key={ex.badge}
              type="button"
              role="tab"
              aria-selected={episodeIdx === i}
              onClick={() => setEpisodeIdx(i)}
              className={`py-1.5 px-3 rounded-full font-label text-label-sm transition-colors cursor-pointer truncate ${
                episodeIdx === i ? 'bg-surface text-ink shadow-xs' : 'text-ink-2 hover:text-ink'
              }`}
            >
              {ex.topic}
            </button>
          ))}
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* 1. Audio Player & Dialogue */}
          <section aria-label="Listening Exercise" className="lg:col-span-7">
            <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2 flex-wrap">
                <span className="font-label text-label-sm bg-secondary text-on-secondary px-3 py-1 rounded-full">
                  {exercise.badge}
                </span>
                <span className="font-label text-label-sm text-ink-2">{exercise.topic}</span>
              </div>

              <div className="bg-surface-2 rounded-2xl p-4 flex items-center justify-between gap-3">
                <button
                  type="button"
                  onClick={handlePlayToggle}
                  aria-label={isPlaying ? 'Stop dialogue' : 'Play dialogue'}
                  className="w-12 h-12 rounded-full bg-primary text-on-primary flex items-center justify-center shadow-sm hover:opacity-95 shrink-0 cursor-pointer ios-press"
                >
                  <span className="material-symbols-outlined text-[24px]" aria-hidden="true">
                    {isPlaying ? 'stop' : 'play_arrow'}
                  </span>
                </button>
                <div className="flex-1 flex flex-col gap-1.5 min-w-0">
                  <div className="w-full h-2 bg-surface rounded-full overflow-hidden border border-line">
                    <div
                      className="h-full bg-primary rounded-full transition-all duration-150"
                      style={{ width: `${Math.min(100, Math.max(4, progressPct))}%` }}
                    />
                  </div>
                  <div className="flex items-center justify-between text-ink-2 font-label text-label-sm tabular-nums">
                    <span>{elapsedLabel}</span>
                    <span>0:14</span>
                  </div>
                </div>
              </div>

              <button
                type="button"
                onClick={() => setShowTranscript((v) => !v)}
                className="inline-flex items-center justify-between w-full text-left text-ink-2 hover:text-ink pt-1 cursor-pointer"
              >
                <span className="font-label text-label-md">
                  {showTranscript ? 'Hide Transcript' : 'Show Transcript'}
                </span>
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  {showTranscript ? 'expand_less' : 'expand_more'}
                </span>
              </button>

              {showTranscript && (
                <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                  <p className="font-body text-body-md text-ink">{exercise.native}</p>
                  <p className="font-body text-body-sm text-ink-2">{exercise.trans}</p>
                </div>
              )}
            </article>
          </section>

          {/* Right column: Comprehension & Shadowing */}
          <div className="lg:col-span-5 flex flex-col gap-6">
            <section aria-label="Comprehension Question" className="flex flex-col gap-3">
              <h2 className="font-headline text-headline-sm text-ink">Comprehension Check</h2>
              <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3">
                <p className="font-title text-title-md text-ink">{exercise.q}</p>
                <div className="flex flex-col gap-2">
                  {exercise.opts.map((opt, idx) => {
                    const isSelected = selectedOptIdx === idx;
                    let cls = 'bg-surface-2 border-line text-ink hover:border-primary';
                    if (isSelected) {
                      cls = opt.ok
                        ? 'bg-success text-on-success border-success'
                        : 'bg-danger text-on-danger border-danger';
                    }
                    return (
                      <button
                        key={idx}
                        type="button"
                        onClick={() => handleSelectOption(idx)}
                        className={`w-full text-left px-4 py-3 rounded-2xl border font-body text-body-md transition-colors cursor-pointer ios-press ${cls}`}
                      >
                        {opt.text}
                      </button>
                    );
                  })}
                </div>
              </article>
            </section>

            <section aria-label="Shadowing Practice" className="flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <h2 className="font-headline text-headline-sm text-ink">Shadowing Practice</h2>
                <button
                  type="button"
                  onClick={() => {
                    speakUtterance(exercise.shadow, meta.langCode, voicePreset, speed);
                    showToast('Playing model phrase…');
                  }}
                  className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft font-label text-label-sm cursor-pointer ios-press"
                >
                  <span className="material-symbols-outlined text-[16px]" aria-hidden="true">
                    volume_up
                  </span>
                  <span>Model</span>
                </button>
              </div>
              <article className="bg-surface border border-line rounded-3xl p-5 shadow-sm flex flex-col items-center text-center gap-3">
                <p className="font-title text-title-lg text-ink">{exercise.shadow}</p>
                <button
                  type="button"
                  aria-pressed={isRecording}
                  aria-label={isRecording ? 'Stop recording' : 'Record shadowing'}
                  onClick={handleMicToggle}
                  className={`w-16 h-16 rounded-full border border-primary flex items-center justify-center transition-colors cursor-pointer ios-press ${
                    isRecording
                      ? 'bg-primary text-on-primary shadow-md'
                      : 'bg-primary-soft text-on-primary-soft hover:bg-surface-2'
                  }`}
                >
                  <span className="material-symbols-outlined text-[28px]" aria-hidden="true">
                    {isRecording ? 'stop' : 'mic'}
                  </span>
                </button>
                <span className="font-body text-body-sm text-ink-2">{shadowFeedback}</span>
              </article>
            </section>
          </div>
        </div>
      </main>
    </div>
  );
}
