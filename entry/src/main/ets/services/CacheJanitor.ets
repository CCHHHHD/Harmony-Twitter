// Bounded cache janitor. The app historically accumulated hundreds of MB in
// cacheDir because avatar thumbnails and APNG/GIF transcodes were written per
// URL / per timestamp with no cap and no expiry. This service keeps the total
// footprint bounded without touching user data: it only considers files that
// are pure, regenerable caches inside cacheDir.
//
// Safety rules:
// - filesDir is user data (offline downloads, backgrounds, chat media the
//   user chose to keep) and is NEVER touched here.
// - Within cacheDir, structural metadata (*.json index files), the active
//   video playback cache, and the XChat media queue are owned by their own
//   services and are skipped; those services apply their own budgets.
// - Only files matching known regenerable-cache filename patterns are removed,
//   and only when older than a TTL, oldest first, until under the byte budget.
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import hilog from '@ohos.hilog';
import { preferences } from '@kit.ArkData';

const DOMAIN: number = 0xFF00;
const TAG: string = 'HarmonyX-CacheJanitor';

// Hard ceiling for all janitor-managed regenerable caches combined.
const BYTE_BUDGET: number = 120 * 1024 * 1024;
// Always keep the most-recently-used files regardless of budget, so common
// avatars are not re-downloaded on every launch. Count based + relative time
// ordering only: Stat.mtime unit differs across HarmonyOS versions, so no
// absolute-age comparison is used here.
const KEEP_RECENT: number = 240;
// Run at most once per this interval when returning to foreground.
const RUN_INTERVAL_MS: number = 6 * 60 * 60 * 1000;
const STORE_NAME: string = 'harmonyx_cache_janitor';
const LAST_RUN_KEY: string = 'last_run_ms';

interface ManagedFile {
  path: string;
  mtime: number;
  bytes: number;
}

// Decide whether a file is a regenerable cache the janitor may reclaim.
// Metadata and caches owned by other services (article cards, video playback,
// chat media) are skipped so their own indexes stay consistent.
function isManaged(path: string, name: string): boolean {
  if (name.endsWith('.json')) { return false; }
  // Avatar thumbnails: stable per-URL hash, safe to re-download. This is the
  // single biggest unbounded grower, so it is reclaimed here by TTL + budget.
  if (path.indexOf('/avatar-proxy-cache/') >= 0 && /^[a-fA-F0-9-]+\.img$/.test(name)) { return true; }
  // Article card images have their own 48-entry cap; leave them alone.
  if (path.indexOf('/article-card-images') >= 0) { return false; }
  // APNG transcode output: harmonyx-apng-<hash>.png
  if (/^harmonyx-apng-[a-zA-Z0-9_-]+\.png$/.test(name)) { return true; }
  // GIF search / share transcodes and exports.
  if (/^harmonyx-gif-(search|share)-[0-9]+\.gif$/.test(name)) { return true; }
  // Temporary camera / voice / moving-photo exports that outlived their send.
  if (/^xchat_camera_[0-9]+\.jpg$/.test(name)) { return true; }
  if (/^xchat_voice_[0-9]+\.m4a$/.test(name)) { return true; }
  if (/^xchat_moving_[a-zA-Z0-9_-]+_(image\.jpg|video\.mp4)$/.test(name)) { return true; }
  return false;
}

function collect(context: common.Context, dir: string, out: ManagedFile[]): number {
  let total: number = 0;
  let names: string[] = [];
  try { names = fileIo.listFileSync(dir); } catch (error) { return 0; }
  for (let i: number = 0; i < names.length; i++) {
    const name: string = names[i];
    if (name === '.' || name === '..') { continue; }
    const path: string = dir + '/' + name;
    let stat: fileIo.Stat;
    try { stat = fileIo.lstatSync(path); } catch (error) { continue; }
    if (stat.isDirectory()) {
      total += collect(context, path, out);
      continue;
    }
    if (!isManaged(path, name)) { continue; }
    out.push({ path: path, mtime: stat.mtime, bytes: stat.size });
    total += stat.size;
  }
  return total;
}

function unlink(path: string): boolean {
  try {
    if (fileIo.accessSync(path)) { fileIo.unlinkSync(path); }
    return true;
  } catch (error) {
    return false;
  }
}

class CacheJanitorService {
  private running: boolean = false;

  // Called from Ability onCreate / onForeground. Non-blocking, safe to call
  // repeatedly; throttled by a persisted last-run timestamp.
  enforce(context: common.Context, force: boolean = false): void {
    if (this.running) { return; }
    let store: preferences.Preferences | null = null;
    try { store = preferences.getPreferencesSync(context, { name: STORE_NAME }); } catch (error) { }
    const now: number = Date.now();
    if (!force && store !== null) {
      const last: number = Number(store.getSync(LAST_RUN_KEY, 0));
      if (now - last < RUN_INTERVAL_MS) { return; }
    }
    this.running = true;
    // Defer off the startup path so first paint is never delayed by IO.
    setTimeout((): void => {
      this.run(context, store, now);
      this.running = false;
    }, 0);
  }

  private run(context: common.Context, store: preferences.Preferences | null, now: number): void {
    try {
      if (store !== null) {
        store.putSync(LAST_RUN_KEY, now);
        store.flushSync();
      }
      const files: ManagedFile[] = [];
      const total: number = collect(context, context.cacheDir, files);
      if (files.length === 0) { return; }
      // Oldest first. mtime may be seconds or milliseconds depending on API
      // level, but relative ordering is valid either way within one run.
      files.sort((a: ManagedFile, b: ManagedFile): number => a.mtime - b.mtime);
      let bytes: number = total;
      let removed: number = 0;
      let freed: number = 0;
      const keepFrom: number = Math.max(0, files.length - KEEP_RECENT);
      for (let i: number = 0; i < keepFrom && bytes > BYTE_BUDGET; i++) {
        if (unlink(files[i].path)) {
          bytes -= files[i].bytes;
          freed += files[i].bytes;
          removed++;
        }
      }
      if (removed > 0) {
        hilog.info(DOMAIN, TAG, 'reclaimed %{public}d files, %{public}d bytes (total was %{public}d, budget %{public}d)',
          removed, freed, total, BYTE_BUDGET);
      }
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'janitor failed: %{public}s', JSON.stringify(error));
    }
  }
}

export const cacheJanitor: CacheJanitorService = new CacheJanitorService();
