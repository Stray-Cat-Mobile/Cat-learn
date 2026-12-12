import { useEffect, useMemo, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { IosSheet } from '../components/IosSheet';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import type { NewsArticle, NewsSegment, VoicePreset } from '../types';
import { speakUtterance } from '../utils/speech';

export function DailyNewsView() {
  const {
    activeTrack,
    currentTrackLevel,
    isItemLevelUnlocked,
    isGrammarUnlocked,
    curriculum,
    grammarPoints,
    customNews,
    readNewsIds,
    markNewsRead,
    furiganaOn,
    setFuriganaOn,
    voicePreset,
    setVoicePreset,
    addCustomFlashcard,
    addXp,
    addStudyHistory,
    haptic,
    navigate,
    showToast,
  } = useApp();

  const meta = curriculum.trackMeta[activeTrack];
  const articles = useMemo(() => {
    const customForTrack = customNews.filter((n) => n.track === activeTrack);
    const all = [...customForTrack, ...(curriculum.newsByTrack[activeTrack] || [])];
    const unlocked = all.filter((a) => isItemLevelUnlocked(activeTrack, a.level));
    return unlocked.length > 0 ? unlocked : all;
  }, [activeTrack, curriculum.newsByTrack, customNews, isItemLevelUnlocked]);

  const [selectedArticleId, setSelectedArticleId] = useState<string>(articles[0]?.id || '');
  const [showEn, setShowEn] = useState(false);
  const [imgError, setImgError] = useState(false);
  const [dictWord, setDictWord] = useState<{ word: string; reading: string; meaning: string } | null>(null);

  useEffect(() => {
    setSelectedArticleId(articles[0]?.id || '');
    setShowEn(false);
    setDictWord(null);
  }, [activeTrack, currentTrackLevel, articles]);

  const activeArticle: NewsArticle =
    articles.find((a) => a.id === selectedArticleId) || articles[0];
  const earlierArticles = articles.filter((a) => a.id !== activeArticle.id);
  const matchedGrammar = grammarPoints.filter(
    (g) => activeArticle.grammarIds.includes(g.id) && isGrammarUnlocked(g)
  );
  const isArticleRead = readNewsIds.includes(activeArticle.id);

  const handleMarkRead = () => {
    if (isArticleRead) return;
    haptic('success');
    markNewsRead(activeArticle.id);
    addXp(15);
    addStudyHistory({
      track: activeTrack,
      title: `Daily News · ${meta.shortName}`,
      subtitle: `${activeArticle.badge} · ${activeArticle.readTime}`,
      xp: 15,
      kind: 'news',
    });
    showToast('Article completed! +15 XP');
  };

  const renderSegments = (segments: NewsSegment[]) =>
    segments.map((seg, i) => {
      const content =
        seg.ruby ? (
          <ruby>
            {seg.text}
            <rt
              className="text-label-sm text-ink-2"
              style={{ visibility: furiganaOn ? 'visible' : 'hidden' }}
            >
              {seg.ruby}
            </rt>
          </ruby>
        ) : (
          seg.text
        );

      if (seg.dictWord) {
        return (
          <button
            key={i}
            type="button"
            onClick={() => setDictWord(seg.dictWord!)}
            className={`px-1 rounded-sm font-semibold underline cursor-pointer ${
              seg.grammarId
                ? 'bg-primary-soft text-on-primary-soft'
                : 'bg-surface-2 text-on-surface-2'
            }`}
          >
            {content}
          </button>
        );
      }

      return <span key={i}>{content}</span>;
    });

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title="Daily News"
        subtitle={`${currentTrackLevel} Graded Reading · ${activeArticle.date}`}
        rightSlot={
          <button
            type="button"
            aria-pressed={furiganaOn}
            onClick={() => setFuriganaOn(!furiganaOn)}
            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 transition-colors cursor-pointer"
          >
            <span className="material-symbols-outlined text-[16px]" aria-hidden="true">translate</span>
            <span className="font-label text-label-sm">
              Furigana: {furiganaOn ? 'On' : 'Off'}
            </span>
          </button>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        <TrackSwitcher ariaLabel="News language track" />

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* Featured Daily Article */}
          <section aria-label="Featured Article" className="lg:col-span-7">
            <article className="bg-surface border border-line rounded-3xl overflow-hidden shadow-sm flex flex-col">
              {!imgError ? (
                <img
                  src={curriculum.assets.heroNewsImage}
                  alt="Tokyo commuter train and neighborhood street"
                  referrerPolicy="no-referrer"
                  onError={() => setImgError(true)}
                  className="w-full h-44 md:h-56 object-cover"
                />
              ) : (
                <div className="w-full h-44 md:h-56 bg-gradient-to-br from-primary-soft via-surface-2 to-primary/20 flex items-center justify-center gap-2 text-ink">
                  <span className="material-symbols-outlined text-[32px] text-primary" aria-hidden="true">
                    newspaper
                  </span>
                  <span className="font-headline text-headline-sm">Daily Graded Reader</span>
                </div>
              )}

              <div className="p-4 md:p-5 flex flex-col gap-3">
                <div className="flex items-center justify-between gap-2 flex-wrap">
                  <span className="font-label text-label-sm bg-secondary text-on-secondary px-3 py-1 rounded-full">
                    {activeArticle.badge} · {activeArticle.readTime}
                  </span>
                  <div className="flex items-center gap-1.5">
                    <select
                      aria-label="Choose reading voice"
                      value={voicePreset}
                      onChange={(e) => setVoicePreset(e.target.value as VoicePreset)}
                      className="bg-surface-2 border border-line rounded-full px-2.5 py-1 font-label text-label-sm text-ink focus:outline-none focus:border-primary"
                    >
                      <option value="keiko">Keiko</option>
                      <option value="kenji">Kenji</option>
                      <option value="haruka">Haruka</option>
                    </select>
                    <button
                      type="button"
                      onClick={() => {
                        speakUtterance(activeArticle.speech, activeArticle.lang, voicePreset);
                        showToast(`Reading article (${activeArticle.lang})…`);
                      }}
                      className="inline-flex items-center gap-1 px-3 py-1 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft transition-colors cursor-pointer"
                    >
                      <span className="material-symbols-outlined text-[16px]" aria-hidden="true">volume_up</span>
                      <span className="font-label text-label-sm">Listen</span>
                    </button>
                  </div>
                </div>

                <h2 className="font-headline text-headline-md text-ink text-balance leading-snug">
                  {renderSegments(activeArticle.titleSegments)}
                </h2>

                <div className="flex flex-col gap-3">
                  {activeArticle.paragraphs.map((para, pIdx) => (
                    <p key={pIdx} className="font-body text-body-md text-ink leading-relaxed text-pretty">
                      {renderSegments(para)}
                    </p>
                  ))}
                </div>

                {/* Translation Toggle */}
                <div className="pt-2 border-t border-line flex flex-col gap-2">
                  <button
                    type="button"
                    onClick={() => setShowEn((v) => !v)}
                    className="inline-flex items-center justify-between w-full text-left text-ink-2 hover:text-ink cursor-pointer py-1"
                  >
                    <span className="font-label text-label-md">
                      {showEn ? 'Hide English Translation' : 'Show English Translation'}
                    </span>
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                      {showEn ? 'expand_less' : 'expand_more'}
                    </span>
                  </button>
                  {showEn && (
                    <p className="font-body text-body-sm text-ink-2 bg-surface-2 rounded-2xl p-3 text-pretty">
                      {activeArticle.translation}
                    </p>
                  )}
                  <button
                    type="button"
                    disabled={isArticleRead}
                    onClick={handleMarkRead}
                    className={`mt-1 w-full py-2.5 px-4 rounded-full font-label text-label-md inline-flex items-center justify-center gap-1.5 transition-colors cursor-pointer ios-press ${
                      isArticleRead
                        ? 'bg-success text-on-success'
                        : 'bg-primary-soft text-on-primary-soft hover:opacity-95'
                    }`}
                  >
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                      {isArticleRead ? 'check_circle' : 'task_alt'}
                    </span>
                    <span>{isArticleRead ? 'Completed (+15 XP)' : 'Mark Article Read (+15 XP)'}</span>
                  </button>
                </div>
              </div>
            </article>
          </section>

          {/* Right column: Grammar in Article & Earlier Articles */}
          <div className="lg:col-span-5 flex flex-col gap-6">
            {matchedGrammar.length > 0 && (
              <section aria-label="Grammar in this article" className="flex flex-col gap-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="font-headline text-headline-sm text-ink">
                    {currentTrackLevel} Grammar in Article
                  </h2>
                  <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-2 py-0.5 rounded-full tabular-nums">
                    {matchedGrammar.length}
                  </span>
                </div>

                <ul className="flex flex-col gap-2">
                  {matchedGrammar.map((gp) => (
                    <li key={gp.id}>
                      <button
                        type="button"
                        onClick={() => navigate('grammar-point', gp.id)}
                        className="w-full text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 hover:border-primary transition-colors cursor-pointer"
                      >
                        <div className="flex flex-col gap-0.5 min-w-0">
                          <span className="font-title text-title-md text-ink">{gp.title}</span>
                          <span className="font-body text-body-sm text-ink-2 truncate">{gp.nuance}</span>
                        </div>
                        <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                          chevron_right
                        </span>
                      </button>
                    </li>
                  ))}
                </ul>
              </section>
            )}

            <section aria-label="Earlier Articles" className="flex flex-col gap-3">
              <h2 className="font-headline text-headline-sm text-ink">Earlier &amp; Saved Articles</h2>
              <ul className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm">
                {earlierArticles.length > 0 ? (
                  earlierArticles.map((art) => (
                    <li key={art.id}>
                      <button
                        type="button"
                        onClick={() => {
                          setSelectedArticleId(art.id);
                          setShowEn(false);
                          setDictWord(null);
                        }}
                        className="w-full text-left p-4 flex items-center justify-between gap-3 hover:bg-surface-2 transition-colors first:rounded-t-3xl last:rounded-b-3xl cursor-pointer"
                      >
                        <div className="flex flex-col gap-0.5 min-w-0">
                          <span className="font-title text-title-md text-ink truncate">
                            {art.titleSegments.map((s) => s.text).join('')}
                          </span>
                          <span className="font-body text-body-sm text-ink-2">
                            {art.badge} · {art.readTime}
                          </span>
                        </div>
                        <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                          {art.isCustom ? 'auto_awesome' : 'chevron_right'}
                        </span>
                      </button>
                    </li>
                  ))
                ) : (
                  <li className="p-4 font-body text-body-sm text-ink-2">
                    Generate more graded articles for {meta.shortName} in the AI Tutor &amp; Generator.
                  </li>
                )}
              </ul>
            </section>
          </div>
        </div>
      </main>

      {/* iOS Smart Dictionary Sheet */}
      <IosSheet
        open={Boolean(dictWord)}
        onClose={() => setDictWord(null)}
        title={dictWord?.word || 'Word Lookup'}
        subtitle={dictWord?.reading}
      >
        {dictWord && (
          <div className="flex flex-col gap-4">
            <p className="font-body text-body-md text-ink bg-surface-2 rounded-2xl p-4">
              {dictWord.meaning}
            </p>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => {
                  haptic('selection');
                  speakUtterance(dictWord.word, activeArticle.lang, voicePreset);
                }}
                className="px-4 py-3 rounded-2xl bg-surface-2 text-on-surface-2 font-label text-label-md inline-flex items-center gap-1.5 cursor-pointer ios-press"
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  volume_up
                </span>
                <span>Listen</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  haptic('success');
                  addCustomFlashcard({
                    track: activeTrack,
                    lang: activeArticle.lang,
                    stage: `${activeTrack.toUpperCase()} · News Lookup`,
                    pattern: dictWord.word,
                    pos: dictWord.reading,
                    meaning: dictWord.meaning,
                    nuance: 'Saved from Daily News',
                    jp: dictWord.word,
                    en: dictWord.meaning,
                  });
                  showToast(`Saved "${dictWord.word}" to Flashcards`);
                  setDictWord(null);
                }}
                className="flex-1 px-4 py-3 rounded-2xl bg-primary text-on-primary font-label text-label-md cursor-pointer ios-press"
              >
                Save to Flashcards
              </button>
            </div>
          </div>
        )}
      </IosSheet>
    </div>
  );
}
