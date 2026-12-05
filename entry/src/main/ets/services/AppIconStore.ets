// Harmony X+ community fork - modified file.
// Licensed under Apache-2.0. See LICENSE and NOTICE.
// Change details: FORK_CHANGES.md

import { bundleManager } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';

// Clear the launcher selection left by versions that shipped alternate icons.
export async function restoreDefaultAppIcon(): Promise<void> {
  if (!deviceInfo.apiAvailable('26.0.0')) { return; }
  try {
    await bundleManager.setAlternateIcon('');
  } catch (_error) {
    // Clones and some system themes can reject launcher icon changes.
  }
}
