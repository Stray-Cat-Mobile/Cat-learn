import { test } from 'node:test';
import assert from 'node:assert/strict';
import { decideSyncDirection } from './syncDecision';

test('decideSyncDirection pulls on fresh install when remote has data and no pending local changes', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: null,
      hasPendingLocalChanges: false,
      localHasData: true,
      remoteHasData: true,
      remoteIsFreshEmpty: false,
    }),
    'pull'
  );
});

test('decideSyncDirection pulls when remote has data, local is empty, and no pending local changes', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: false,
      localHasData: false,
      remoteHasData: true,
      remoteIsFreshEmpty: false,
    }),
    'pull'
  );
});

test('decideSyncDirection pushes when remote is fresh empty and local has data', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: false,
      localHasData: true,
      remoteHasData: false,
      remoteIsFreshEmpty: true,
    }),
    'push'
  );
});

test('decideSyncDirection pushes when there are pending local changes', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: true,
      localHasData: true,
      remoteHasData: true,
      remoteIsFreshEmpty: false,
    }),
    'push'
  );
});

test('decideSyncDirection defaults to pull when synced with no pending changes', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: false,
      localHasData: true,
      remoteHasData: true,
      remoteIsFreshEmpty: false,
    }),
    'pull'
  );
});
