import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

const HIDDEN_KEY: string = 'harmonyx.status_bar_hidden';

let barQueue: Promise<void> = Promise.resolve();

// Hide the system status bar (time/battery/VPN row) while a full-screen media
// viewer is on top, and restore it when the viewer leaves. The bottom
// navigation indicator is always kept. Calls are serialized so a delayed hide
// can never clear a newer "show" request when viewers are opened back to back.
//
// The AppStorage flag is set synchronously so the home feed's status-bar cover
// can react immediately, while the actual window change is asynchronous.
export function setViewerStatusBar(context: common.UIAbilityContext, hidden: boolean): void {
  AppStorage.setOrCreate<boolean>(HIDDEN_KEY, hidden);
  barQueue = barQueue.then(async (): Promise<void> => {
    const win: window.Window = await window.getLastWindow(context);
    const names: Array<'status' | 'navigation'> = hidden ? ['navigation'] : ['status', 'navigation'];
    await win.setWindowSystemBarEnable(names);
  }).catch((): void => {});
}
