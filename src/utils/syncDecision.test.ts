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
    }),
    'pull'
  );
});

test('decideSyncDirection pulls when remote has data and local is empty, even with pending local setting changes', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: false,
      localHasData: false,
      remoteHasData: true,
    }),
    'pull'
  );
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: null,
      hasPendingLocalChanges: true,
      hasPendingReplacePush: false,
      localHasData: false,
      remoteHasData: true,
    }),
    'pull'
  );
});

test('decideSyncDirection pushes when hasPendingReplacePush is set even if local is empty', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: true,
      hasPendingReplacePush: true,
      localHasData: false,
      remoteHasData: true,
    }),
    'push'
  );
});

test('decideSyncDirection pushes when remote is fresh empty and local has data', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: false,
      localHasData: true,
      remoteHasData: false,
    }),
    'push'
  );
});

test('decideSyncDirection pushes when there are pending local changes and local has data', () => {
  assert.equal(
    decideSyncDirection({
      localLastSyncedAt: '2026-12-10T00:00:00.000Z',
      hasPendingLocalChanges: true,
      localHasData: true,
      remoteHasData: true,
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
    }),
    'pull'
  );
});
