import { common } from '@kit.AbilityKit';
import { UIContext } from '@kit.ArkUI';
import promptAction from '@ohos.promptAction';
import { AnimatedSaveFormat } from './MediaDownloadService';

// Ask the reader which format to save an X animation in. GIF stays the first
// (default) option for compatibility; MP4 keeps the untouched original quality;
// PNG is a true-color APNG whose playback support varies by gallery app.
export async function chooseAnimatedSaveFormat(uiContext: UIContext): Promise<AnimatedSaveFormat | null> {
  const context: common.UIAbilityContext = uiContext.getHostContext() as common.UIAbilityContext;
  const label = (resource: Resource): string => context.resourceManager.getStringSync(resource);
  try {
    const options: promptAction.ActionMenuOptions = {
      title: label($r('app.string.animated_save_format_title')),
      buttons: [
        { text: label($r('app.string.animated_save_gif')), color: $r('app.color.text_primary') },
        { text: label($r('app.string.animated_save_mp4')), color: $r('app.color.text_primary') },
        { text: label($r('app.string.animated_save_png')), color: $r('app.color.text_primary') }
      ]
    };
    const result: promptAction.ActionMenuSuccessResponse = await uiContext.getPromptAction().showActionMenu(options);
    if (result.index === 0) { return AnimatedSaveFormat.GIF; }
    if (result.index === 1) { return AnimatedSaveFormat.MP4; }
    if (result.index === 2) { return AnimatedSaveFormat.PNG; }
    return null;
  } catch (error) {
    // Dismissing the menu must not start a download.
    return null;
  }
}
