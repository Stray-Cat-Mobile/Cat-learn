import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  applySrsReview,
  calculateLearnerLevel,
  calculateRetentionBreakdown,
  evaluatePronunciationMatch,
  formatIntervalHours,
  getIntervalLabels,
  mergeGrammarWithProgress,
} from './srsEngine';
import type { GrammarPointItem } from '../types';

test('formatIntervalHours formats minutes, hours, and days cleanly', () => {
  assert.equal(formatIntervalHours(1 / 6), '10m');
  assert.equal(formatIntervalHours(12), '12h');
  assert.equal(formatIntervalHours(48), '2d');
  assert.equal(formatIntervalHours(36), '1.5d');
});

test('getIntervalLabels scales Good and Easy intervals with multiplier', () => {
  const standard = getIntervalLabels(4, '1.0x');
  const faster = getIntervalLabels(4, '1.5x');
  const slower = getIntervalLabels(4, '0.75x');

  assert.equal(standard.Again, '10m');
  assert.equal(standard.Hard, '12h');
  assert.equal(standard.Good, '2d');
  assert.equal(standard.Easy, '5d');

  assert.equal(faster.Hard, '18h');
  assert.equal(faster.Good, '3d');
  assert.equal(faster.Easy, '7.5d');

  assert.equal(slower.Hard, '9h');
  assert.equal(slower.Good, '1.5d');
});

test('applySrsReview advances stage to Master at stage 6 and drops stage on Again', () => {
  const promoted = applySrsReview(
    { srsStageNum: 5, score: 80, reviewsCount: 10, correctCount: 7 },
    'Good',
    '1.0x',
    '2026-12-09T00:00:00.000Z'
  );
  assert.equal(promoted.srsStageNum, 6);
  assert.equal(promoted.status, 'mastered');
  assert.equal(promoted.srsStage, 'Master');
  assert.equal(promoted.score, 90);
  assert.equal(promoted.reviewsCount, 11);
  assert.equal(promoted.correctCount, 8);
  // stage 5 => stageFactor = 1.25 => Good = 48 * 1.25 = 60h = 2.5d
  assert.equal(promoted.nextDueLabel, '2.5d');
  assert.equal(promoted.dueAt, '2026-12-11T12:00:00.000Z');

  const missed = applySrsReview(
    { srsStageNum: 4, score: 75, reviewsCount: 10, correctCount: 8 },
    'Again',
    '1.0x',
    '2026-12-09T00:00:00.000Z'
  );
  assert.equal(missed.srsStageNum, 3);
  assert.equal(missed.status, 'pending');
  assert.equal(missed.score, 60);
  assert.equal(missed.correctCount, 8);
  assert.equal(missed.nextDueLabel, '10m');
  assert.equal(missed.dueAt, '2026-12-09T00:10:00.000Z');

  // Legacy callers without correctCount start accumulating from 0
  const first = applySrsReview(
    { srsStageNum: 1, score: 0, reviewsCount: 0 },
    'Hard',
    '1.0x',
    '2026-12-09T00:00:00.000Z'
  );
  assert.equal(first.correctCount, 1);
  assert.equal(first.dueAt, '2026-12-09T12:00:00.000Z');
});

test('calculateRetentionBreakdown aggregates mastered and learning items', () => {
  const mockItems: GrammarPointItem[] = [
    {
      id: '1',
      track: 'jlpt',
      title: 'A',
      badge: 'N3',
      level: 'N3',
      pos: 'Verb',
      srsStage: 'Master',
      srsStageNum: 7,
      score: 100,
      status: 'mastered',
      nuance: '',
      formality: '',
      usage: '',
      construction: '',
      examples: [],
      meaningShort: '',
      reviewsCount: 20,
      retention: '100%',
    },
    {
      id: '2',
      track: 'jlpt',
      title: 'B',
      badge: 'N3',
      level: 'N3',
      pos: 'Verb',
      srsStage: 'SRS Stage 3',
      srsStageNum: 3,
      score: 60,
      status: 'pending',
      nuance: '',
      formality: '',
      usage: '',
      construction: '',
      examples: [],
      meaningShort: '',
      reviewsCount: 10,
      retention: '60%',
    },
  ];
  const stats = calculateRetentionBreakdown(mockItems);
  assert.equal(stats.masteredCount, 1);
  assert.equal(stats.pendingCount, 1);
  assert.equal(stats.masteredPct, 50);
  assert.equal(stats.learningPct, 50);
  assert.equal(stats.retentionPct, 80);
  assert.equal(stats.totalReviews, 30);
});

test('evaluatePronunciationMatch scores exact matches near 100 and mismatches lower', () => {
  assert.equal(
    evaluatePronunciationMatch('今夜は寝るわけにはいかない。', '今夜は寝るわけにはいかない'),
    99
  );
  const partial = evaluatePronunciationMatch(
    'All staff are supposed to join the briefing.',
    'All staff are supposed to join'
  );
  assert.ok(partial >= 70 && partial < 99);
  assert.equal(evaluatePronunciationMatch('abc', ''), 0);
});

test('calculateLearnerLevel computes level and progress cleanly', () => {
  const lvl = calculateLearnerLevel(240);
  assert.equal(lvl.level, 2);
  assert.equal(lvl.xpIntoLevel, 40);
  assert.equal(lvl.progressPct, 20);
});

test('mergeGrammarWithProgress computes ratio retention and falls back when reviewsCount is 0', () => {
  const base: GrammarPointItem = {
    id: 'jlpt-wake',
    track: 'jlpt',
    title: 'わけ',
    badge: 'N3',
    level: 'N3',
    pos: 'Noun',
    srsStage: 'Master',
    srsStageNum: 7,
    score: 100,
    status: 'mastered',
    nuance: '',
    formality: '',
    usage: '',
    construction: '',
    examples: [],
    meaningShort: '',
    reviewsCount: 142,
    retention: '84.5%',
  };
  const reviewed = mergeGrammarWithProgress(base, {
    srsStageNum: 8,
    srsStage: 'Master',
    score: 100,
    status: 'mastered',
    reviewsCount: 4,
    correctCount: 3,
    lastReviewedAt: '2026-12-09T00:00:00.000Z',
    dueAt: '2026-12-12T00:00:00.000Z',
    nextDueLabel: '3d',
  });
  assert.equal(reviewed.retention, '75.0%');
  assert.equal(reviewed.correctCount, 3);
  assert.equal(reviewed.dueAt, '2026-12-12T00:00:00.000Z');

  const unreviewed = mergeGrammarWithProgress(base, {
    srsStageNum: 1,
    srsStage: 'SRS Stage 1',
    score: 30,
    status: 'pending',
    reviewsCount: 0,
    correctCount: 0,
    lastReviewedAt: '',
    nextDueLabel: '',
  });
  assert.equal(unreviewed.retention, '50.0%');
});
