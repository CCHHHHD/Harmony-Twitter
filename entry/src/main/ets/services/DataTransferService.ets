// Local backup restore: import account credentials and all app preferences
// from a backup file written by a compatible build. Public-facing version only
// exposes import; export lives in a local-only build and is never published.
// Licensed under Apache-2.0. See LICENSE and NOTICE.
import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { fileIo, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

const BACKUP_FORMAT: string = 'harmony-twitter-backup';
const BACKUP_VERSION: number = 1;
const MAX_BACKUP_BYTES: number = 20000000;

// Every private preferences store the app uses. Order is irrelevant; unknown
// stores in an incoming file are ignored so a future/foreign file cannot
// create arbitrary stores.
export const BACKUP_STORES: string[] = [
  'harmonyx_accounts', 'harmony_x_auth', 'harmonyx_x_session', 'harmony_x_oauth_flow',
  'harmonyx_oauth_config', 'harmonyx_web_session', 'harmonyx_gateway', 'harmonyx_proxy',
  'harmonyx_dns', 'harmonyx_huawei_account', 'harmonyx_notification_delivery',
  'harmonyx_anti_peep', 'harmonyx_app_font', 'harmonyx_appearance', 'harmonyx_bottom_bar',
  'harmonyx_browsing_history', 'harmonyx_chat_preferences', 'harmonyx_cloud_sync',
  'harmonyx_community_favorites', 'harmonyx_component_hdr', 'harmonyx_composer',
  'harmonyx_content_filter', 'harmonyx_eye_reading', 'harmonyx_festival', 'harmonyx_grok',
  'harmonyx_hds_tabs', 'harmonyx_home_lists', 'harmonyx_home_seen', 'harmonyx_home_sources',
  'harmonyx_home_timelines', 'harmonyx_home_topics', 'harmonyx_interaction', 'harmonyx_lab',
  'harmonyx_landscape_video_controls', 'harmonyx_language', 'harmonyx_layout', 'harmonyx_links',
  'harmonyx_local_account_groups', 'harmonyx_logo_participation', 'harmonyx_media',
  'harmonyx_menus', 'harmonyx_meow_push', 'harmonyx_motion', 'harmonyx_notifications',
  'harmonyx_offline_reading', 'harmonyx_offline_videos', 'harmonyx_onboarding',
  'harmonyx_page_background', 'harmonyx_page_transition', 'harmonyx_post_display',
  'harmonyx_post_moderation', 'harmonyx_press_effect', 'harmonyx_read_aloud',
  'harmonyx_reply_quality', 'harmonyx_scene_mode', 'harmonyx_search', 'harmonyx_sheet_material',
  'harmonyx_sidebar', 'harmonyx_spaces_drafts', 'harmonyx_spaces_preferences',
  'harmonyx_splash_v1', 'harmonyx_startup', 'harmonyx_tab_order', 'harmonyx_timeline',
  'harmonyx_translation', 'harmonyx_video_seen'
];

export class BackupPayload {
  format: string = '';
  version: number = 0;
  createdAt: number = 0;
  stores: Record<string, Object> = {};
}

export class DataTransferService {
  private cancelled(error: Error): boolean {
    return (error.message ?? '').toLowerCase().indexOf('cancel') >= 0;
  }

  private readText(uri: string): string {
    const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const size: number = fileIo.statSync(file.fd).size;
      if (size <= 0 || size > MAX_BACKUP_BYTES) { throw new Error('Invalid backup size'); }
      const bytes: ArrayBuffer = new ArrayBuffer(size);
      const count: number = fileIo.readSync(file.fd, bytes);
      if (count !== size) { throw new Error('Incomplete backup'); }
      return util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(bytes)).replace(/^\uFEFF/, '');
    } finally {
      fileIo.closeSync(file.fd);
    }
  }

  async selectBackupFile(context: common.UIAbilityContext): Promise<BackupPayload | null> {
    let uris: string[] = [];
    try {
      const options: picker.DocumentSelectOptions = {
        maxSelectNumber: 1,
        fileSuffixFilters: ['JSON|.json']
      };
      uris = await new picker.DocumentViewPicker(context).select(options);
    } catch (error) {
      if (this.cancelled(error as Error)) { return null; }
      throw error as Error;
    }
    if (uris.length === 0) { return null; }
    const parsed: BackupPayload = JSON.parse(this.readText(uris[0])) as BackupPayload;
    if (parsed.format !== BACKUP_FORMAT || parsed.version !== BACKUP_VERSION ||
      parsed.stores === undefined || typeof parsed.stores !== 'object') {
      throw new Error('Unsupported backup format');
    }
    return parsed;
  }

  // Returns the number of store entries restored. Unknown stores are skipped.
  async applyBackup(context: common.UIAbilityContext, payload: BackupPayload): Promise<number> {
    let restored: number = 0;
    const names: string[] = Object.keys(payload.stores);
    for (let i: number = 0; i < names.length; i++) {
      const name: string = names[i];
      if (BACKUP_STORES.indexOf(name) < 0) { continue; }
      const raw: Object = payload.stores[name];
      const values: Record<string, preferences.ValueType> =
        JSON.parse(JSON.stringify(raw)) as Record<string, preferences.ValueType>;
      const keys: string[] = Object.keys(values);
      if (keys.length === 0) { continue; }
      const store: preferences.Preferences = preferences.getPreferencesSync(context, { name: name });
      for (let k: number = 0; k < keys.length; k++) {
        store.putSync(keys[k], values[keys[k]]);
      }
      await store.flush();
      restored += keys.length;
    }
    return restored;
  }
}

export const dataTransferService: DataTransferService = new DataTransferService();
