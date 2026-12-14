// Harmony X+ community fork - added file.
// Licensed under Apache-2.0. See LICENSE and NOTICE.

// 后台发帖队列：点发布后立即关闭编辑器，上传与发帖脱离页面生命周期继续。
// 只保留内存态，账号切换时作废旧任务，写操作不做自动重试（结果不确定）。
import { common } from '@kit.AbilityKit';
import promptAction from '@ohos.promptAction';
import util from '@ohos.util';
import { ComposerOptions } from '../models/ComposerOptions';
import { XPrivateClient, XPrivateResult, xPrivateClient } from './XPrivateClient';
import { XPostFeedback } from './XPostFeedback';
import hilog from '@ohos.hilog';

export interface ComposerPublishLabels {
  accountChanged: string;
  mediaFailed: string;
  pollFailed: string;
  scheduleFailed: string;
  unconfirmed: string;
  published: string;
  scheduleSaved: string;
  videoFailed: string;
  videoProcessFailed: string;
  videoProcessTimeout: string;
}

export class ComposerPublishTask {
  id: string = '';
  account: string = '';
  content: string = '';
  replyToId: string = '';
  options: ComposerOptions = new ComposerOptions();
  imageUris: string[] = [];
  gifUri: string = '';
  videoUri: string = '';
  communityId: string = '';
  longPost: boolean = false;
  undoPublish: boolean = false;
  labels: ComposerPublishLabels;
  state: string = 'uploading';
  error: string = '';

  constructor(labels: ComposerPublishLabels) {
    this.labels = labels;
  }
}

class ComposerPublishOutbox {
  private static instance: ComposerPublishOutbox | null = null;
  private readonly tasks: Map<string, ComposerPublishTask> = new Map<string, ComposerPublishTask>();

  static get(): ComposerPublishOutbox {
    if (ComposerPublishOutbox.instance === null) {
      ComposerPublishOutbox.instance = new ComposerPublishOutbox();
    }
    return ComposerPublishOutbox.instance;
  }

  // 返回 false 表示同一内容已有在途任务，避免重复提交。
  enqueue(context: common.UIAbilityContext, task: ComposerPublishTask): boolean {
    const key: string = JSON.stringify([task.account, task.replyToId, task.content,
      task.imageUris, task.gifUri, task.videoUri, task.options.scheduledAt]);
    const existing: ComposerPublishTask | undefined = this.tasks.get(key);
    if (existing !== undefined && (existing.state === 'uploading' || existing.state === 'posting')) {
      return false;
    }
    task.id = util.generateRandomUUID();
    this.tasks.set(key, task);
    // 不 await：页面可以立即关闭，任务由单例持有继续执行。
    void this.run(context, task);
    return true;
  }

  private async run(context: common.UIAbilityContext, task: ComposerPublishTask): Promise<void> {
    try {
      xPrivateClient.load(context);
      const generation: number = xPrivateClient.sessionGeneration();
      const mediaIds: string[] = [];
      if (task.videoUri.length > 0) {
        const upload: XPrivateResult = await xPrivateClient.uploadVideo(task.videoUri, (): void => {});
        const mediaId: string = upload.ok ? XPrivateClient.mediaIdFrom(upload.body) : '';
        if (mediaId.length === 0) {
          task.error = upload.errorText === 'video_processing_failed' ? task.labels.videoProcessFailed :
            upload.errorText === 'video_processing_timeout' ? task.labels.videoProcessTimeout :
              task.labels.videoFailed + (upload.status > 0 ? ' · HTTP ' + upload.status.toString() : '');
          this.fail(task);
          return;
        }
        mediaIds.push(mediaId);
      } else {
        const mediaUris: string[] = task.imageUris.slice();
        if (task.gifUri.length > 0) { mediaUris.push(task.gifUri); }
        hilog.info(0xFF00, 'HarmonyX-Publish', 'media upload start count=%{public}d', mediaUris.length);
        for (let i: number = 0; i < mediaUris.length; i++) {
          hilog.info(0xFF00, 'HarmonyX-Publish', 'media upload %{public}d/%{public}d uri=%{public}s',
            i + 1, mediaUris.length, mediaUris[i]);
          const upload: XPrivateResult = await xPrivateClient.uploadMedia(mediaUris[i], '');
          if (!upload.ok || (XPrivateClient.mediaIdFrom(upload.body)).length === 0) {
            hilog.warn(0xFF00, 'HarmonyX-Publish', 'media upload %{public}d/%{public}d failed status=%{public}d ok=%{public}d code=%{public}s body=%{public}s',
              i + 1, mediaUris.length, upload.status, upload.ok ? 1 : 0, upload.errorText,
              upload.body.length > 0 ? upload.body.substring(0, 240) : '(empty)');
          } else {
            hilog.info(0xFF00, 'HarmonyX-Publish', 'media upload %{public}d/%{public}d ok id=%{public}s',
              i + 1, mediaUris.length, XPrivateClient.mediaIdFrom(upload.body));
          }
          if (generation !== xPrivateClient.sessionGeneration()) {
            task.error = task.labels.accountChanged;
            this.fail(task);
            return;
          }
          const mediaId: string = upload.ok ? XPrivateClient.mediaIdFrom(upload.body) : '';
          if (mediaId.length === 0) {
            task.error = task.labels.mediaFailed + (upload.status > 0 ? ' · HTTP ' + upload.status.toString() : '');
            this.fail(task);
            return;
          }
          mediaIds.push(mediaId);
        }
      }
      if (generation !== xPrivateClient.sessionGeneration()) {
        task.error = task.labels.accountChanged;
        this.fail(task);
        return;
      }
      if (task.options.scheduledAt > 0) {
        const schedule: XPrivateResult = await xPrivateClient.createScheduledTweet(task.content, task.replyToId,
          mediaIds, task.options.scheduledAt, task.options);
        if (generation !== xPrivateClient.sessionGeneration()) {
          task.error = task.labels.accountChanged;
          this.fail(task);
          return;
        }
        if (schedule.ok) {
          this.succeed(task, task.labels.scheduleSaved, false);
          return;
        }
        task.error = task.labels.scheduleFailed +
          (schedule.status > 0 ? ' · HTTP ' + schedule.status.toString() : '') + ' · ' + schedule.errorText;
        this.fail(task);
        return;
      }
      let cardUri: string = '';
      if (task.options.pollChoices.length > 0) {
        const imageIds: string[] = [];
        for (let i: number = 0; i < task.options.pollChoices.length; i++) {
          const uri: string = i < task.options.pollImages.length ? task.options.pollImages[i] : '';
          let imageId: string = '';
          if (uri.length > 0) {
            const upload: XPrivateResult = await xPrivateClient.uploadMedia(uri, '');
            if (generation !== xPrivateClient.sessionGeneration()) {
              task.error = task.labels.accountChanged;
              this.fail(task);
              return;
            }
            imageId = upload.ok ? XPrivateClient.mediaIdFrom(upload.body) : '';
            if (imageId.length === 0) {
              task.error = task.labels.mediaFailed + ' · ' + upload.errorText;
              this.fail(task);
              return;
            }
          }
          imageIds.push(imageId);
        }
        const card: XPrivateResult = await xPrivateClient.createComposePoll(task.options, imageIds);
        if (!card.ok) {
          task.error = task.labels.pollFailed +
            (card.status > 0 ? ' · HTTP ' + card.status.toString() : '') + ' · ' + card.errorText;
          this.fail(task);
          return;
        }
        cardUri = XPrivateClient.composeCardUri(card.body);
      }
      if (generation !== xPrivateClient.sessionGeneration()) {
        task.error = task.labels.accountChanged;
        this.fail(task);
        return;
      }
      task.state = 'posting';
      let result: XPrivateResult;
      if (task.communityId.length > 0) {
        result = await xPrivateClient.createCommunityTweet(task.content, task.communityId, mediaIds, task.options, cardUri);
      } else if (task.longPost) {
        result = await xPrivateClient.createNoteTweetWithMedia(task.content, task.replyToId, mediaIds, task.options, cardUri);
      } else if (task.undoPublish && !task.options.hasSettings()) {
        result = await xPrivateClient.createTweetWithUndo(task.content, task.replyToId, mediaIds, task.options, cardUri);
      } else {
        result = await xPrivateClient.createTweetWithMedia(task.content, task.replyToId, mediaIds, task.options, cardUri);
      }
      if (generation !== xPrivateClient.sessionGeneration()) {
        task.error = task.labels.accountChanged;
        this.fail(task);
        return;
      }
      if (result.ok) {
        this.succeed(task, task.labels.published, true);
        return;
      }
      // 226 / 未确认回执不能自动重发，X 端可能已经创建帖子。
      task.error = XPostFeedback.failure(context, result.status, result.postReceipt);
      this.fail(task);
    } catch (error) {
      task.error = task.labels.unconfirmed;
      this.fail(task);
    }
  }

  private succeed(task: ComposerPublishTask, message: string, refresh: boolean): void {
    task.state = 'succeeded';
    if (refresh) {
      const current: number = AppStorage.get<number>('harmonyx.posts_changed') ?? 0;
      AppStorage.setOrCreate<number>('harmonyx.posts_changed', current + 1);
    }
    try {
      promptAction.showToast({ message: message, duration: 1800 });
    } catch (error) {
    }
  }

  private fail(task: ComposerPublishTask): void {
    task.state = 'failed';
    try {
      promptAction.showToast({ message: task.error, duration: 3500 });
    } catch (error) {
    }
  }

  activeCount(): number {
    let count: number = 0;
    this.tasks.forEach((task: ComposerPublishTask): void => {
      if (task.state === 'uploading' || task.state === 'posting') { count += 1; }
    });
    return count;
  }
}

export const composerPublishOutbox: ComposerPublishOutbox = ComposerPublishOutbox.get();
