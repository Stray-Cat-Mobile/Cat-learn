export type SyncDirection = 'pull' | 'push';

export interface SyncDecisionInput {
  hasPendingLocalChanges: boolean;
  hasPendingReplacePush?: boolean;
  hasMatchingBase?: boolean;
  localHasData: boolean;
  remoteHasData: boolean;
}

export function decideSyncDirection(input: SyncDecisionInput): SyncDirection {
  if (input.hasPendingReplacePush) return 'push';
  if (
    !input.localHasData &&
    input.remoteHasData &&
    !(input.hasPendingLocalChanges && input.hasMatchingBase)
  ) {
    return 'pull';
  }
  if (!input.remoteHasData && input.localHasData) return 'push';
  if (input.hasPendingLocalChanges) return 'push';
  return 'pull';
}
