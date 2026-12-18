export type SyncDirection = 'pull' | 'push';

export interface SyncDecisionInput {
  localLastSyncedAt: string | null;
  hasPendingLocalChanges: boolean;
  localHasData: boolean;
  remoteHasData: boolean;
  remoteIsFreshEmpty: boolean;
}

export function decideSyncDirection(input: SyncDecisionInput): SyncDirection {
  if (!input.localLastSyncedAt && !input.hasPendingLocalChanges && input.remoteHasData) return 'pull';
  if (input.remoteHasData && !input.localHasData && !input.hasPendingLocalChanges) return 'pull';
  if (input.remoteIsFreshEmpty && input.localHasData) return 'push';
  if (input.hasPendingLocalChanges) return 'push';
  return 'pull';
}
