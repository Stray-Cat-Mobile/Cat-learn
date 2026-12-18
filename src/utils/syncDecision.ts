export type SyncDirection = 'pull' | 'push';

export interface SyncDecisionInput {
  localLastSyncedAt: string | null;
  hasPendingLocalChanges: boolean;
  hasPendingReplacePush?: boolean;
  localHasData: boolean;
  remoteHasData: boolean;
}

export function decideSyncDirection(input: SyncDecisionInput): SyncDirection {
  if (input.hasPendingReplacePush) return 'push';
  if (!input.localHasData && input.remoteHasData) return 'pull';
  if (!input.localLastSyncedAt && !input.hasPendingLocalChanges && input.remoteHasData) return 'pull';
  if (!input.remoteHasData && input.localHasData) return 'push';
  if (input.hasPendingLocalChanges) return 'push';
  return 'pull';
}
