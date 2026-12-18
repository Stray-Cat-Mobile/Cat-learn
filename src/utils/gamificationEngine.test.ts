import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  FLASHCARDS_BY_TRACK,
  GRAMMAR_POINTS,
  QUIZZES_BY_TRACK,
  SRS_ITEMS_BY_TRACK,
  TRACK_META,
} from '../data/tracksData';
import type { StageCompletionRecord, TrackKey } from '../types';
import { getTrackLevels } from './levelRoadmap';
import {
  applyDailyActivity,
  buildAllStagesForTrack,
  buildExercisesForStage,
  buildStagesForLevel,
  calculateStageReward,
  calculateXpLevelInfo,
  checkStageExerciseAnswer,
  diffCalendarDays,
  safeSrsSubtitle,
  findNextPlayableStage,
  findStageById,
  getLocalDateIso,
  isStageUnlocked,
  joinWordBankTokens,
  reconcileStreakOnLaunch,
  slugifyStageLevel,
  tokenizeSentenceForWordBank,
} from './gamificationEngine';
import {
  createDefaultBackupPayload,
  mergeProfileBackups,
  normalizeBackupPayload,
  resolveUpsertProfileBackup,
} from '../../server/mongo';

const TEST_CURRICULUM = {
  grammarPoints: GRAMMAR_POINTS,
  srsItemsByTrack: SRS_ITEMS_BY_TRACK,
  flashcardsByTrack: FLASHCARDS_BY_TRACK,
  quizzesByTrack: QUIZZES_BY_TRACK,
  trackMeta: TRACK_META,
};

const ALL_TRACKS: readonly TrackKey[] = ['jlpt', 'toeic', 'hsk', 'topik'];

test('stage generation covers all 4 tracks, all levels, and valid exercises', () => {
  let totalStages = 0;

  for (const track of ALL_TRACKS) {
    const groups = buildAllStagesForTrack(track, GRAMMAR_POINTS);
    const canonicalLevels = getTrackLevels(track);
    assert.deepEqual(
      groups.map((g) => g.level),
      canonicalLevels,
      `Canonical level order mismatch for ${track}`
    );

    for (const group of groups) {
      assert.ok(group.stages.length >= 2, `${track} ${group.level} must have stages + boss`);
      const regularStages = group.stages.slice(0, -1);
      const bossStage = group.stages[group.stages.length - 1];

      regularStages.forEach((stage, idx) => {
        assert.equal(stage.order, idx + 1);
        assert.equal(stage.isBoss, false);
        assert.equal(stage.baseXp, 25);
        assert.equal(stage.grammarIds.length, 1);
        assert.equal(stage.id, `stage-${stage.grammarIds[0]}`);
      });

      assert.equal(bossStage.isBoss, true);
      assert.equal(bossStage.baseXp, 50);
      assert.equal(bossStage.order, regularStages.length + 1);
      assert.equal(
        bossStage.id,
        `stage-boss-${track}-${slugifyStageLevel(track, group.level)}`
      );
      assert.equal(bossStage.grammarIds.length, regularStages.length);

      for (const stage of group.stages) {
        totalStages += 1;
        const exercises = buildExercisesForStage(stage, TEST_CURRICULUM);
        const repeated = buildExercisesForStage(stage, TEST_CURRICULUM);
        assert.deepEqual(exercises, repeated, `Exercises must be deterministic for ${stage.id}`);

        if (stage.isBoss) {
          assert.ok(
            exercises.length >= 5 && exercises.length <= 6,
            `Boss stage ${stage.id} should have 5–6 exercises, got ${exercises.length}`
          );
        } else {
          assert.ok(
            exercises.length >= 4 && exercises.length <= 5,
            `Stage ${stage.id} should have 4–5 exercises, got ${exercises.length}`
          );
        }

        const ids = new Set(exercises.map((e) => e.id));
        assert.equal(ids.size, exercises.length, `Duplicate exercise IDs in ${stage.id}`);

        for (const ex of exercises) {
          assert.ok(ex.correctAnswer.trim().length > 0);
          assert.ok(ex.explanation.trim().length > 0);
          assert.ok(checkStageExerciseAnswer(ex, ex.correctAnswer));
          assert.ok(
            stage.grammarIds.includes(ex.grammarId),
            `${ex.id} grammarId must belong to ${stage.id}`
          );

          if (ex.kind === 'fill-blank') {
            assert.ok(
              (ex.sentenceBefore || '').trim().length > 0 ||
                (ex.sentenceAfter || '').trim().length > 0,
              `${ex.id} fill-blank must have non-empty sentenceBefore or sentenceAfter`
            );
          }

          if (ex.kind === 'meaning-choice' || ex.kind === 'fill-blank' || ex.kind === 'listen-match') {
            assert.ok(Array.isArray(ex.options), `${ex.id} must have options`);
            assert.equal(ex.options.length, 4, `${ex.id} must have 4 options`);
            assert.equal(new Set(ex.options).size, 4, `${ex.id} options must be unique`);
            assert.ok(
              ex.options.includes(ex.correctAnswer),
              `${ex.id} options must include correctAnswer`
            );
          }

          if (ex.kind === 'sentence-build') {
            assert.ok(Array.isArray(ex.wordBank), `${ex.id} must have wordBank`);
            assert.ok(
              ex.wordBank.length >= 4 && ex.wordBank.length <= 7,
              `${ex.id} wordBank should have 4–7 tiles, got ${ex.wordBank.length}`
            );

            const ordered = tokenizeSentenceForWordBank(ex.correctAnswer, ex.langCode);
            assert.equal(
              joinWordBankTokens(ordered, ex.langCode),
              ex.correctAnswer,
              `${ex.id} wordBank tiles must reconstruct exact sentence`
            );
            assert.deepEqual(
              [...ex.wordBank].sort(),
              [...ordered].sort(),
              `${ex.id} wordBank must contain exact same tiles as ordered tokens`
            );
            assert.notDeepEqual(
              ex.wordBank,
              ordered,
              `${ex.id} wordBank should be scrambled`
            );
          }

          if (ex.kind === 'type-answer') {
            assert.ok(Array.isArray(ex.acceptedAnswers) && ex.acceptedAnswers.length >= 1);
            assert.ok(checkStageExerciseAnswer(ex, `  ${ex.correctAnswer}  `));
          }
        }
      }
    }
  }

  assert.ok(totalStages >= 70);

  for (const stageId of ['stage-jlpt-kakatte', 'stage-jlpt-kkonai', 'stage-jlpt-kuseni']) {
    const stage = findStageById(stageId, GRAMMAR_POINTS);
    assert.ok(stage, `${stageId} must exist`);
    const fillBlank = buildExercisesForStage(stage, TEST_CURRICULUM).find(
      (e) => e.kind === 'fill-blank'
    );
    assert.ok(fillBlank, `${stageId} must have a fill-blank exercise`);
    assert.notEqual(fillBlank.correctAnswer.trim(), 'は', `${stageId} must not get the N5 は quiz`);
    if (stageId === 'stage-jlpt-kuseni') {
      assert.equal(
        (fillBlank.subtitle || '').includes(fillBlank.correctAnswer.trim()),
        false,
        'stage-jlpt-kuseni subtitle must not leak the answer'
      );
    }
  }

  const normCue = (s: string) =>
    s
      .normalize('NFKC')
      .replace(/[’‘]/g, "'")
      .trim()
      .toLowerCase()
      .replace(/\s+/g, ' ')
      .replace(/[.?!。？！]+$/, '')
      .trim();
  for (const track of ['jlpt', 'toeic', 'hsk', 'topik'] as const) {
    const stages = buildAllStagesForTrack(track, GRAMMAR_POINTS).flatMap((g) => g.stages);
    for (const st of stages) {
      for (const ex of buildExercisesForStage(st, TEST_CURRICULUM)) {
        if (!ex.subtitle) continue;
        if (ex.kind === 'fill-blank' || ex.kind === 'type-answer') {
          const completed = `${ex.sentenceBefore || ''}${ex.correctAnswer}${ex.sentenceAfter || ''}`;
          assert.notEqual(
            normCue(ex.subtitle),
            normCue(completed),
            `${ex.id} subtitle must not equal completed sentence`
          );
          if (ex.id === 'stage-toeic-900-inversion-ex-2' || ex.id === 'stage-toeic-900-inversion-ex-5') {
            assert.equal(/\bshould\b/i.test(ex.subtitle), false, `${ex.id} subtitle must not leak "should"`);
          }
        } else if (ex.kind === 'sentence-build') {
          assert.notEqual(
            normCue(ex.subtitle),
            normCue(ex.correctAnswer),
            `${ex.id} sentence-build subtitle must not equal target sentence`
          );
        }
      }
    }
  }

  const foundBoss = findStageById('stage-boss-jlpt-n5', GRAMMAR_POINTS);
  assert.ok(foundBoss && foundBoss.isBoss && foundBoss.level === 'JLPT N5');
  const n5BossEx5 = buildExercisesForStage(foundBoss, TEST_CURRICULUM).find(
    (e) => e.id === 'stage-boss-jlpt-n5-ex-5'
  );
  assert.equal(n5BossEx5?.grammarId, 'jlpt-n5-teiru');
  assert.equal(n5BossEx5?.correctAnswer, 'ている');

  const hsk1Boss = findStageById('stage-boss-hsk-1', GRAMMAR_POINTS);
  assert.ok(hsk1Boss && hsk1Boss.isBoss);
  const hsk1BossEx5 = buildExercisesForStage(hsk1Boss, TEST_CURRICULUM).find(
    (e) => e.id === 'stage-boss-hsk-1-ex-5'
  );
  assert.equal(hsk1BossEx5?.grammarId, 'hsk-1-ma');
  assert.equal(hsk1BossEx5?.correctAnswer, '吗');

  const n3Boss = findStageById('stage-boss-jlpt-n3', GRAMMAR_POINTS);
  assert.ok(n3Boss && n3Boss.isBoss);
  const n3BossExercises = buildExercisesForStage(n3Boss, TEST_CURRICULUM);
  assert.equal(
    new Set(n3BossExercises.map((e) => e.grammarId)).size,
    6,
    'stage-boss-jlpt-n3 must cover 6 distinct grammar points'
  );
});

test('fill-blank and boss quizzes skip prompts without a non-empty blank split', () => {
  const n5WaStage = findStageById('stage-jlpt-n5-wa', GRAMMAR_POINTS);
  const n5Boss = findStageById('stage-boss-jlpt-n5', GRAMMAR_POINTS);
  assert.ok(n5WaStage && n5Boss);

  const syntheticCurriculum = {
    ...TEST_CURRICULUM,
    srsItemsByTrack: { ...SRS_ITEMS_BY_TRACK, jlpt: [] },
    quizzesByTrack: {
      ...QUIZZES_BY_TRACK,
      jlpt: {
        daily: [
          {
            cat: 'Test',
            level: 'JLPT N5',
            prompt: 'No blank marker here',
            en: 'No blank',
            options: ['ている', 'は', 'が', 'を'],
            answer: 0,
          },
          {
            cat: 'Test',
            level: 'JLPT N5',
            prompt: '（　　）',
            en: 'Only blank',
            options: ['ている', 'は', 'が', 'を'],
            answer: 1,
          },
        ],
        mini: [],
      },
    },
  };

  const regularFill = buildExercisesForStage(n5WaStage, syntheticCurriculum).find(
    (e) => e.kind === 'fill-blank'
  );
  assert.ok(regularFill);
  assert.equal(regularFill.sentenceBefore, '私');
  assert.equal(regularFill.sentenceAfter, '学生です。');
  assert.notEqual(regularFill.subtitle, 'Only blank');

  const bossEx5 = buildExercisesForStage(n5Boss, syntheticCurriculum).find(
    (e) => e.id === 'stage-boss-jlpt-n5-ex-5'
  );
  assert.equal(bossEx5?.kind, 'meaning-choice');
  assert.equal(bossEx5?.grammarId, 'jlpt-n5-teiru');
});

test('checkStageExerciseAnswer strips leading/trailing grammar markers before NFKC and rejects wrong answers', () => {
  const hskMaStage = findStageById('stage-hsk-1-ma', GRAMMAR_POINTS);
  const jpTeiruStage = findStageById('stage-jlpt-n5-teiru', GRAMMAR_POINTS);
  assert.ok(hskMaStage && jpTeiruStage);

  const hskMa = buildExercisesForStage(hskMaStage, TEST_CURRICULUM).find(
    (e) => e.id === 'stage-hsk-1-ma-ex-5'
  );
  const jpTeiru = buildExercisesForStage(jpTeiruStage, TEST_CURRICULUM).find(
    (e) => e.id === 'stage-jlpt-n5-teiru-ex-5'
  );
  assert.ok(hskMa && jpTeiru);

  assert.equal(checkStageExerciseAnswer(hskMa, '……吗？'), true);
  assert.equal(checkStageExerciseAnswer(hskMa, '……吗'), true);
  assert.equal(checkStageExerciseAnswer(hskMa, '　……吗？　'), true);
  assert.equal(checkStageExerciseAnswer(hskMa, '是'), false);
  assert.equal(checkStageExerciseAnswer(hskMa, '……'), false);
  assert.equal(checkStageExerciseAnswer(hskMa, ''), false);
  assert.equal(checkStageExerciseAnswer(hskMa, '   '), false);

  assert.equal(checkStageExerciseAnswer(jpTeiru, '〜ている'), true);
  assert.equal(checkStageExerciseAnswer(jpTeiru, '～ている'), true);
  assert.equal(checkStageExerciseAnswer(jpTeiru, '  〜ている。 '), true);
  assert.equal(checkStageExerciseAnswer(jpTeiru, 'ていた'), false);
  assert.equal(checkStageExerciseAnswer(jpTeiru, ''), false);
  assert.equal(checkStageExerciseAnswer(jpTeiru, '〜'), false);
});

test('sequential stage unlocking enforces prerequisites and level locks', () => {
  const n5Stages = buildStagesForLevel('jlpt', 'JLPT N5', GRAMMAR_POINTS);
  const n4Stages = buildStagesForLevel('jlpt', 'JLPT N4', GRAMMAR_POINTS);
  assert.equal(n5Stages.length, 4); // 3 grammar + 1 boss

  const completed: Record<string, StageCompletionRecord> = {};

  // Stage 1 is unlocked on current level; Stage 2..Boss are locked
  assert.equal(isStageUnlocked(n5Stages[0], n5Stages, completed, 'JLPT N5'), true);
  assert.equal(isStageUnlocked(n5Stages[1], n5Stages, completed, 'JLPT N5'), false);
  assert.equal(isStageUnlocked(n5Stages[2], n5Stages, completed, 'JLPT N5'), false);
  assert.equal(isStageUnlocked(n5Stages[3], n5Stages, completed, 'JLPT N5'), false);
  assert.equal(findNextPlayableStage(n5Stages, completed, 'JLPT N5')?.id, n5Stages[0].id);

  // Higher level stages are locked even for Stage 1
  assert.equal(isStageUnlocked(n4Stages[0], n4Stages, completed, 'JLPT N5'), false);

  // Completing Stage 1 unlocks Stage 2 only
  completed[n5Stages[0].id] = {
    stageId: n5Stages[0].id,
    track: 'jlpt',
    level: 'JLPT N5',
    stars: 2,
    bestAccuracy: 80,
    attempts: 1,
    xpEarned: 45,
    completedAt: '2026-12-13T08:00:00.000Z',
  };
  assert.equal(isStageUnlocked(n5Stages[1], n5Stages, completed, 'JLPT N5'), true);
  assert.equal(isStageUnlocked(n5Stages[2], n5Stages, completed, 'JLPT N5'), false);
  assert.equal(findNextPlayableStage(n5Stages, completed, 'JLPT N5')?.id, n5Stages[1].id);

  // Completing Stages 2 and 3 unlocks the Boss Checkpoint
  for (const st of [n5Stages[1], n5Stages[2]]) {
    completed[st.id] = {
      stageId: st.id,
      track: 'jlpt',
      level: 'JLPT N5',
      stars: 3,
      bestAccuracy: 100,
      attempts: 1,
      xpEarned: 60,
      completedAt: '2026-12-13T08:10:00.000Z',
    };
  }
  assert.equal(isStageUnlocked(n5Stages[3], n5Stages, completed, 'JLPT N5'), true);
  assert.equal(findNextPlayableStage(n5Stages, completed, 'JLPT N5')?.id, n5Stages[3].id);

  // Once currentTrackLevel advances to JLPT N4, N4 Stage 1 unlocks
  assert.equal(isStageUnlocked(n4Stages[0], n4Stages, completed, 'JLPT N4'), true);
  assert.equal(isStageUnlocked(n4Stages[1], n4Stages, completed, 'JLPT N4'), false);
});

test('calculateStageReward computes stars, bonuses, and failure cases accurately', () => {
  // 3 stars at 100% first clear
  const perfect = calculateStageReward({
    baseXp: 25,
    correctCount: 5,
    totalCount: 5,
    maxCombo: 5,
    heartsLeft: 5,
    isFirstClear: true,
    isBoss: false,
  });
  assert.equal(perfect.passed, true);
  assert.equal(perfect.accuracyPct, 100);
  assert.equal(perfect.stars, 3);
  assert.equal(perfect.baseXp, 25);
  assert.equal(perfect.comboBonus, 12);
  assert.equal(perfect.accuracyBonus, 15);
  assert.equal(perfect.firstClearBonus, 15);
  assert.equal(perfect.totalXp, 67);

  // 2 stars at 80% replay
  const twoStar = calculateStageReward({
    baseXp: 25,
    correctCount: 4,
    totalCount: 5,
    maxCombo: 3,
    heartsLeft: 4,
    isFirstClear: false,
    isBoss: false,
  });
  assert.equal(twoStar.passed, true);
  assert.equal(twoStar.accuracyPct, 80);
  assert.equal(twoStar.stars, 2);
  assert.equal(twoStar.comboBonus, 6);
  assert.equal(twoStar.accuracyBonus, 8);
  assert.equal(twoStar.firstClearBonus, 0);
  assert.equal(twoStar.totalXp, 39);

  // 1 star at 60%
  const oneStar = calculateStageReward({
    baseXp: 25,
    correctCount: 3,
    totalCount: 5,
    maxCombo: 2,
    heartsLeft: 3,
    isFirstClear: true,
    isBoss: false,
  });
  assert.equal(oneStar.passed, true);
  assert.equal(oneStar.accuracyPct, 60);
  assert.equal(oneStar.stars, 1);
  assert.equal(oneStar.accuracyBonus, 0);
  assert.equal(oneStar.totalXp, 43);

  // Boss first clear gets +30 firstClearBonus
  const bossClear = calculateStageReward({
    baseXp: 50,
    correctCount: 6,
    totalCount: 6,
    maxCombo: 6,
    heartsLeft: 5,
    isFirstClear: true,
    isBoss: true,
  });
  assert.equal(bossClear.passed, true);
  assert.equal(bossClear.stars, 3);
  assert.equal(bossClear.firstClearBonus, 30);
  assert.equal(bossClear.totalXp, 110);

  // Fail at 0 hearts
  const zeroHearts = calculateStageReward({
    baseXp: 25,
    correctCount: 5,
    totalCount: 5,
    maxCombo: 5,
    heartsLeft: 0,
    isFirstClear: true,
    isBoss: false,
  });
  assert.equal(zeroHearts.passed, false);
  assert.equal(zeroHearts.stars, 0);
  assert.equal(zeroHearts.totalXp, 0);

  // Fail below 60% accuracy
  const lowAcc = calculateStageReward({
    baseXp: 25,
    correctCount: 2,
    totalCount: 5,
    maxCombo: 1,
    heartsLeft: 2,
    isFirstClear: true,
    isBoss: false,
  });
  assert.equal(lowAcc.passed, false);
  assert.equal(lowAcc.stars, 0);
  assert.equal(lowAcc.totalXp, 0);
});

test('calendar streak handles same-day, next-day, 1-day freeze, 3-day reset, and vacationMode', () => {
  assert.equal(getLocalDateIso(new Date(2026, 11, 13, 15, 30, 0)), '2026-12-13');
  assert.equal(diffCalendarDays('2026-12-12', '2026-12-13'), 1);
  assert.equal(diffCalendarDays('2026-03-07', '2026-03-08'), 1);
  assert.equal(diffCalendarDays('2026-12-31', '2027-01-01'), 1);

  // Fresh user first activity today
  const first = applyDailyActivity(
    {
      streakDays: 0,
      longestStreak: 0,
      xpToday: 0,
      dailyXpGoal: 50,
      lastStreakDate: null,
      streakFreezes: 2,
    },
    30,
    '2026-12-10',
    false
  );
  assert.equal(first.nextState.streakDays, 1);
  assert.equal(first.nextState.longestStreak, 1);
  assert.equal(first.nextState.xpToday, 30);
  assert.equal(first.streakExtendedToday, true);
  assert.equal(first.dailyGoalJustReached, false);
  assert.equal(first.freezeUsed, false);

  // Same-day XP accumulates without double-incrementing streak and triggers daily goal once
  const sameDay = applyDailyActivity(first.nextState, 25, '2026-12-10', false);
  assert.equal(sameDay.nextState.streakDays, 1);
  assert.equal(sameDay.nextState.xpToday, 55);
  assert.equal(sameDay.streakExtendedToday, false);
  assert.equal(sameDay.dailyGoalJustReached, true);

  const sameDayAgain = applyDailyActivity(sameDay.nextState, 20, '2026-12-10', false);
  assert.equal(sameDayAgain.nextState.streakDays, 1);
  assert.equal(sameDayAgain.nextState.xpToday, 75);
  assert.equal(sameDayAgain.dailyGoalJustReached, false);

  // Next day increments streak and resets daily XP before adding
  const nextDayLaunch = reconcileStreakOnLaunch(sameDayAgain.nextState, '2026-12-11', false);
  assert.equal(nextDayLaunch.xpToday, 0);
  assert.equal(nextDayLaunch.streakDays, 1);
  assert.equal(nextDayLaunch.completedToday, false);

  const nextDay = applyDailyActivity(nextDayLaunch, 40, '2026-12-11', false);
  assert.equal(nextDay.nextState.streakDays, 2);
  assert.equal(nextDay.nextState.longestStreak, 2);
  assert.equal(nextDay.nextState.xpToday, 40);
  assert.equal(nextDay.streakExtendedToday, true);
  assert.equal(nextDay.freezeUsed, false);

  // 1-day missed gap (lastStreakDate Dec 11 -> today Dec 13, Dec 12 missed) consumes 1 freeze
  const oneDayGapLaunch = reconcileStreakOnLaunch(nextDay.nextState, '2026-12-13', false);
  assert.equal(oneDayGapLaunch.streakDays, 2);
  assert.equal(oneDayGapLaunch.xpToday, 0);
  assert.equal(oneDayGapLaunch.streakFreezes, 2);

  const recovered = applyDailyActivity(oneDayGapLaunch, 50, '2026-12-13', false);
  assert.equal(recovered.nextState.streakDays, 3);
  assert.equal(recovered.nextState.longestStreak, 3);
  assert.equal(recovered.nextState.streakFreezes, 1);
  assert.equal(recovered.freezeUsed, true);
  assert.equal(recovered.streakExtendedToday, true);
  assert.equal(recovered.dailyGoalJustReached, true);

  // 3-day missed gap (Dec 13 -> Dec 17) resets streak to 0 on launch and 1 on activity
  const threeDayGapLaunch = reconcileStreakOnLaunch(recovered.nextState, '2026-12-17', false);
  assert.equal(threeDayGapLaunch.streakDays, 0);
  assert.equal(threeDayGapLaunch.longestStreak, 3);
  assert.equal(threeDayGapLaunch.streakFreezes, 1);

  const restarted = applyDailyActivity(threeDayGapLaunch, 25, '2026-12-17', false);
  assert.equal(restarted.nextState.streakDays, 1);
  assert.equal(restarted.nextState.longestStreak, 3);
  assert.equal(restarted.freezeUsed, false);

  // vacationMode preserves streak across a 10-day gap without consuming a freeze
  const vacationLaunch = reconcileStreakOnLaunch(recovered.nextState, '2026-12-23', true);
  assert.equal(vacationLaunch.streakDays, 3);
  assert.equal(vacationLaunch.streakFreezes, 1);
  assert.equal(vacationLaunch.xpToday, 0);

  const vacationReturn = applyDailyActivity(vacationLaunch, 25, '2026-12-23', true);
  assert.equal(vacationReturn.nextState.streakDays, 4);
  assert.equal(vacationReturn.nextState.longestStreak, 4);
  assert.equal(vacationReturn.nextState.streakFreezes, 1);
  assert.equal(vacationReturn.freezeUsed, false);
});

test('calculateXpLevelInfo computes Sakura ranks and level progress cleanly', () => {
  const lv1 = calculateXpLevelInfo(0);
  assert.equal(lv1.level, 1);
  assert.equal(lv1.title, 'Sakura Seed');
  assert.equal(lv1.xpIntoLevel, 0);
  assert.equal(lv1.xpForNextLevel, 150);
  assert.equal(lv1.progressPct, 0);

  const lv2 = calculateXpLevelInfo(225);
  assert.equal(lv2.level, 2);
  assert.equal(lv2.title, 'Petal Reader');
  assert.equal(lv2.xpIntoLevel, 75);
  assert.equal(lv2.progressPct, 50);

  const master = calculateXpLevelInfo(900);
  assert.equal(master.level, 7);
  assert.equal(master.title, 'Sakura Master');
  assert.equal(master.xpIntoLevel, 0);
});

test('MongoDB backup normalization preserves gamification & streak fields', () => {
  const defaults = createDefaultBackupPayload('default', '2026-12-13T08:00:00.000Z');
  assert.deepEqual(defaults.completedStages, {});
  assert.equal(defaults.xpToday, 0);
  assert.equal(defaults.dailyXpGoal, 50);
  assert.equal(defaults.lastStreakDate, null);
  assert.equal(defaults.longestStreak, 0);
  assert.equal(defaults.streakFreezes, 2);
  assert.equal(defaults.profile.dailyXpGoal, 50);
  assert.equal(defaults.profile.streakFreezes, 2);

  const normalized = normalizeBackupPayload(
    'default',
    {
      xpEarned: 320,
      streakDays: 5,
      xpToday: 65,
      dailyXpGoal: 100,
      lastStreakDate: '2026-12-13',
      longestStreak: 12,
      streakFreezes: 1,
      completedStages: {
        'stage-jlpt-n5-wa': {
          stageId: 'stage-jlpt-n5-wa',
          track: 'jlpt',
          level: 'JLPT N5',
          stars: 3,
          bestAccuracy: 100,
          attempts: 2,
          xpEarned: 67,
          completedAt: '2026-12-13T08:15:00.000Z',
        },
      },
    },
    defaults,
    '2026-12-13T08:15:00.000Z'
  );

  assert.equal(normalized.xpToday, 65);
  assert.equal(normalized.dailyXpGoal, 100);
  assert.equal(normalized.lastStreakDate, '2026-12-13');
  assert.equal(normalized.longestStreak, 12);
  assert.equal(normalized.streakFreezes, 1);
  assert.equal(normalized.completedStages['stage-jlpt-n5-wa']?.stars, 3);
  assert.equal(normalized.profile.completedStages['stage-jlpt-n5-wa']?.bestAccuracy, 100);
  assert.equal(normalized.profile.lastStreakDate, '2026-12-13');

  // Explicit reset back to empty stages and null lastStreakDate
  const reset = normalizeBackupPayload(
    'default',
    {
      streakDays: 0,
      xpToday: 0,
      dailyXpGoal: 50,
      lastStreakDate: null,
      longestStreak: 0,
      streakFreezes: 2,
      completedStages: {},
    },
    normalized,
    '2026-12-13T09:00:00.000Z'
  );
  assert.deepEqual(reset.completedStages, {});
  assert.equal(reset.lastStreakDate, null);
  assert.equal(reset.longestStreak, 0);
  assert.equal(reset.streakFreezes, 2);
});

test('applyDailyActivity supports 0 XP countsAsActivity and preserves legacy streak without date', () => {
  // 0 XP without countsAsActivity does not record streak date or increment streak
  const idle = applyDailyActivity(
    {
      streakDays: 0,
      longestStreak: 0,
      xpToday: 0,
      dailyXpGoal: 50,
      lastStreakDate: null,
      streakFreezes: 2,
    },
    0,
    '2026-12-18',
    false,
    false
  );
  assert.equal(idle.nextState.streakDays, 0);
  assert.equal(idle.nextState.lastStreakDate, null);

  // 0 XP with countsAsActivity records lastStreakDate and starts/increments streak
  const started = applyDailyActivity(idle.nextState, 0, '2026-12-18', false, true);
  assert.equal(started.nextState.streakDays, 1);
  assert.equal(started.nextState.lastStreakDate, '2026-12-18');
  assert.equal(started.nextState.xpToday, 0);
  assert.equal(started.streakExtendedToday, true);

  const nextDay = applyDailyActivity(started.nextState, 0, '2026-12-19', false, true);
  assert.equal(nextDay.nextState.streakDays, 2);
  assert.equal(nextDay.nextState.lastStreakDate, '2026-12-19');
  assert.equal(nextDay.streakExtendedToday, true);

  // Legacy user with streakDays=28 and lastStreakDate=null keeps 28 instead of dropping to 1
  const legacy = applyDailyActivity(
    {
      streakDays: 28,
      longestStreak: 28,
      xpToday: 0,
      dailyXpGoal: 50,
      lastStreakDate: null,
      streakFreezes: 2,
    },
    20,
    '2026-12-18',
    false
  );
  assert.equal(legacy.nextState.streakDays, 28);
  assert.equal(legacy.nextState.longestStreak, 28);
  assert.equal(legacy.nextState.lastStreakDate, '2026-12-18');
  assert.equal(legacy.streakExtendedToday, false);

  // Backward calendar date (gap < 0) keeps lastStreakDate and avoids inflating/resetting on return
  const backwardOneDay = applyDailyActivity(
    {
      streakDays: 5,
      longestStreak: 10,
      xpToday: 20,
      dailyXpGoal: 50,
      lastStreakDate: '2026-12-15',
      streakFreezes: 2,
    },
    15,
    '2026-12-14',
    false
  );
  assert.equal(backwardOneDay.nextState.lastStreakDate, '2026-12-15');
  assert.equal(backwardOneDay.nextState.streakDays, 5);
  assert.equal(backwardOneDay.nextState.longestStreak, 10);
  assert.equal(backwardOneDay.streakExtendedToday, false);

  const returnedAfterOneDay = applyDailyActivity(backwardOneDay.nextState, 10, '2026-12-15', false);
  assert.equal(returnedAfterOneDay.nextState.lastStreakDate, '2026-12-15');
  assert.equal(returnedAfterOneDay.nextState.streakDays, 5);
  assert.equal(returnedAfterOneDay.streakExtendedToday, false);

  const backwardTenDays = applyDailyActivity(backwardOneDay.nextState, 10, '2026-12-05', false);
  assert.equal(backwardTenDays.nextState.lastStreakDate, '2026-12-15');
  assert.equal(backwardTenDays.nextState.streakDays, 5);

  const returnedAfterTenDays = applyDailyActivity(backwardTenDays.nextState, 10, '2026-12-15', false);
  assert.equal(returnedAfterTenDays.nextState.lastStreakDate, '2026-12-15');
  assert.equal(returnedAfterTenDays.nextState.streakDays, 5);
  assert.equal(returnedAfterTenDays.streakExtendedToday, false);
});

test('mergeProfileBackups keeps best progress and only replace bypasses merge', () => {
  const existing = normalizeBackupPayload(
    'default',
    {
      isFreshStart: false,
      xpEarned: 500,
      streakDays: 5,
      longestStreak: 14,
      completedStages: {
        'stage-a': {
          stageId: 'stage-a',
          track: 'jlpt',
          level: 'JLPT N5',
          stars: 3,
          bestAccuracy: 95,
          attempts: 2,
          xpEarned: 60,
          completedAt: '2026-12-15T10:00:00.000Z',
        },
        'stage-only-existing': {
          stageId: 'stage-only-existing',
          track: 'jlpt',
          level: 'JLPT N5',
          stars: 2,
          bestAccuracy: 80,
          attempts: 1,
          xpEarned: 40,
          completedAt: '2026-12-14T10:00:00.000Z',
        },
      },
      grammarProgress: {
        g1: {
          srsStageNum: 5,
          srsStage: 'SRS Stage 5',
          score: 90,
          status: 'pending',
          reviewsCount: 8,
          correctCount: 7,
          lastReviewedAt: '2026-12-16T12:00:00.000Z',
          nextDueLabel: '2d',
        },
        g2: {
          srsStageNum: 3,
          srsStage: 'SRS Stage 3',
          score: 70,
          status: 'pending',
          reviewsCount: 4,
          correctCount: 3,
          lastReviewedAt: '2026-12-16T12:00:00.000Z',
          nextDueLabel: '1d',
        },
      },
    },
    createDefaultBackupPayload('default', '2026-12-10T00:00:00.000Z'),
    '2026-12-16T12:00:00.000Z'
  );

  const incoming = normalizeBackupPayload(
    'default',
    {
      isFreshStart: false,
      xpEarned: 320,
      streakDays: 6,
      longestStreak: 10,
      completedStages: {
        'stage-a': {
          stageId: 'stage-a',
          track: 'jlpt',
          level: 'JLPT N5',
          stars: 1,
          bestAccuracy: 100,
          attempts: 4,
          xpEarned: 30,
          completedAt: '2026-12-17T08:00:00.000Z',
        },
      },
      grammarProgress: {
        g1: {
          srsStageNum: 2,
          srsStage: 'SRS Stage 2',
          score: 50,
          status: 'pending',
          reviewsCount: 99,
          correctCount: 2,
          lastReviewedAt: '2026-12-12T12:00:00.000Z',
          nextDueLabel: '12h',
        },
        g2: {
          srsStageNum: 4,
          srsStage: 'SRS Stage 4',
          score: 85,
          status: 'pending',
          reviewsCount: 6,
          correctCount: 5,
          lastReviewedAt: '2026-12-16T12:00:00.000Z',
          nextDueLabel: '2d',
        },
      },
    },
    createDefaultBackupPayload('default', '2026-12-10T00:00:00.000Z'),
    '2026-12-17T08:00:00.000Z'
  );

  const merged = mergeProfileBackups(existing, incoming);
  assert.equal(merged.xpEarned, 500);
  assert.equal(merged.profile.xpEarned, 500);
  assert.equal(merged.longestStreak, 14);
  assert.equal(merged.profile.longestStreak, 14);
  assert.equal(merged.completedStages['stage-a'].stars, 3);
  assert.equal(merged.completedStages['stage-a'].bestAccuracy, 100);
  assert.equal(merged.completedStages['stage-a'].attempts, 4);
  assert.equal(merged.completedStages['stage-a'].xpEarned, 60);
  assert.equal(merged.completedStages['stage-a'].completedAt, '2026-12-17T08:00:00.000Z');
  assert.ok(merged.completedStages['stage-only-existing']);
  assert.equal(merged.profile.completedStages['stage-a'].stars, 3);
  // g1 keeps newer existing timestamp; g2 ties on timestamp and picks higher reviewsCount
  assert.equal(merged.grammarProgress.g1.srsStageNum, 5);
  assert.equal(merged.grammarProgress.g2.reviewsCount, 6);

  // Fresh-device push without replace preserves existing cloud data
  const preserved = resolveUpsertProfileBackup(
    'default',
    {
      isFreshStart: true,
      xpEarned: 0,
      streakDays: 0,
      longestStreak: 0,
      completedStages: {},
      grammarProgress: {},
      studyHistory: [],
    },
    existing
  );
  assert.equal(preserved.xpEarned, 500);
  assert.equal(preserved.streakDays, 5);
  assert.equal(preserved.longestStreak, 14);
  assert.ok(preserved.completedStages['stage-a']);
  assert.ok(preserved.completedStages['stage-only-existing']);
  assert.equal(preserved.grammarProgress.g1.srsStageNum, 5);

  // Explicit replace bypasses merge and resets omitted fields (including streakDays/longestStreak)
  const replaced = resolveUpsertProfileBackup(
    'default',
    { isFreshStart: false, xpEarned: 10, completedStages: {}, grammarProgress: {} },
    existing,
    { replace: true }
  );
  assert.equal(replaced.xpEarned, 10);
  assert.equal(replaced.streakDays, 0);
  assert.equal(replaced.longestStreak, 0);
  assert.equal(replaced.profile.streakDays, 0);
  assert.equal(replaced.profile.longestStreak, 0);
  assert.deepEqual(replaced.completedStages, {});
  assert.deepEqual(replaced.grammarProgress, {});
});

test('safeSrsSubtitle blocks whole-word TOEIC blanks without matching substrings', () => {
  assert.equal(
    safeSrsSubtitle('However, the plan failed.', 'However, the plan failed.', undefined, 'toeic', 'however', 'fallback'),
    'fallback'
  );
  assert.equal(
    safeSrsSubtitle('Submit your report prior to Friday.', 'x', undefined, 'toeic', 'prior to', 'fallback'),
    'fallback'
  );
  assert.equal(
    safeSrsSubtitle('Please review the agenda', 'x', undefined, 'toeic', 'agenda', 'fallback'),
    'fallback'
  );
  assert.equal(
    safeSrsSubtitle('Check the list carefully.', 'x', undefined, 'toeic', 'is', 'fallback'),
    'Check the list carefully.'
  );
  assert.equal(
    safeSrsSubtitle('Either option works fine.', 'x', undefined, 'toeic', 'neither / either', 'fallback'),
    'fallback'
  );
  assert.equal(
    safeSrsSubtitle('I will be there shortly.', 'x', undefined, 'toeic', 'short', 'fallback'),
    'I will be there shortly.'
  );
});
