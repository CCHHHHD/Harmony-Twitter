// Reading positions for a profile feed.
//
// A bookmark is not "save this post": it is "I stopped reading here". Resuming
// it puts that post back at the top of that person's feed together with the
// posts already loaded underneath it, then keeps paging forward with the saved
// cursor. Nothing above it is requested again, which is what keeps a long
// backlog from being re-downloaded (and the page from growing without bound).
//
// Bookmarks are taken from the profile screen (three-dot menu), not from the
// home sidebar: opening the drawer to save a position would tear the timeline
// down before it could be captured.
import fs from '@ohos.file.fs';
import { common } from '@kit.AbilityKit';
import hilog from '@ohos.hilog';
import type { Tweet, TweetAuthor } from '../models/Tweet';

const DOMAIN = 0xFF00;
const TAG = 'HarmonyX-FeedBookmarks';
const FILE_NAME = 'feed_bookmarks.json';
const MAX_BOOKMARKS: number = 40;

export const BOOKMARK_SCOPE_PROFILE: string = 'profile';

export interface FeedBookmark {
  // Tweet the reader was looking at. The id doubles as the row key.
  id: string;
  accountId: string;
  // Which surface the position belongs to. Only profile positions are kept.
  scope: string;
  profileId: string;
  profileHandle: string;
  author: TweetAuthor;
  // Tab and filters restore the same slice of the profile the reader was in.
  tab: number;
  postsFilter: string;
  mediaFilter: string;
  tweet: Tweet;
  // Posts that were already below the anchor when the bookmark was taken. They
  // belong after the anchor, so the resumed feed keeps its original order.
  tail: Tweet[];
  cursor: string;
  savedAt: number;
  label: string;
  snippet: string;
  // Written automatically as the reader scrolls (and before a crash), one per
  // profile, so a killed process still comes back to the last position.
  auto: boolean;
}

export class FeedBookmarkStore {
  private static path(context: common.Context): string {
    return context.filesDir + '/' + FILE_NAME;
  }

  loadAll(context: common.Context): FeedBookmark[] {
    let file: fs.File | undefined = undefined;
    try {
      const path: string = FeedBookmarkStore.path(context);
      if (!fs.accessSync(path)) {
        return [];
      }
      file = fs.openSync(path, fs.OpenMode.READ_ONLY);
      const parsed: FeedBookmark[] = JSON.parse(fs.readTextSync(path)) as FeedBookmark[];
      if (parsed === null || parsed === undefined) {
        return [];
      }
      return parsed.filter((item: FeedBookmark): boolean => item !== null && item !== undefined &&
        (item.id ?? '').length > 0 && item.tweet !== undefined && item.tweet !== null &&
        item.scope === BOOKMARK_SCOPE_PROFILE);
    } catch (error) {
      hilog.debug(DOMAIN, TAG, 'read failed: %{public}s', JSON.stringify(error));
      return [];
    } finally {
      if (file !== undefined) {
        try {
          fs.closeSync(file);
        } catch (error) {
        }
      }
    }
  }

  load(context: common.Context, accountId: string): FeedBookmark[] {
    const all: FeedBookmark[] = this.loadAll(context);
    let result: FeedBookmark[] = [];
    for (let i: number = 0; i < all.length; i++) {
      if (all[i].accountId === accountId) {
        result.push(all[i]);
      }
    }
    // Rows written before the account key was unified (or while the viewer id
    // was still resolving) carry a different id. Showing them beats showing an
    // empty list, and the file is already local to this device.
    if (result.length === 0 && all.length > 0) {
      result = all.slice();
    }
    result.sort((left: FeedBookmark, right: FeedBookmark): number => right.savedAt - left.savedAt);
    return result;
  }

  loadForProfile(context: common.Context, accountId: string, profileId: string): FeedBookmark[] {
    return this.load(context, accountId).filter((item: FeedBookmark): boolean => item.profileId === profileId);
  }

  // Re-saving the same post moves it to the top instead of duplicating it, and
  // an automatic snapshot always replaces the previous one for that profile.
  add(context: common.Context, bookmark: FeedBookmark): FeedBookmark[] {
    let all: FeedBookmark[] = this.loadAll(context).filter((item: FeedBookmark): boolean =>
      !(item.accountId === bookmark.accountId && item.scope === bookmark.scope &&
        item.profileId === bookmark.profileId && item.id === bookmark.id));
    if (bookmark.auto) {
      // One automatic snapshot for the whole app: it answers "where did I stop",
      // and keeping one per profile would let the file grow without bound.
      all = all.filter((item: FeedBookmark): boolean =>
        !(item.accountId === bookmark.accountId && item.auto));
    }
    all.unshift(bookmark);
    const kept: FeedBookmark[] = all.slice(0, MAX_BOOKMARKS);
    this.writeAll(context, kept);
    return this.load(context, bookmark.accountId);
  }

  remove(context: common.Context, accountId: string, id: string): FeedBookmark[] {
    // The post id is the bookmark's identity; matching on the account key too
    // would leave rows behind whenever that key was resolved differently.
    const kept: FeedBookmark[] = this.loadAll(context).filter((item: FeedBookmark): boolean =>
      item.id !== id);
    this.writeAll(context, kept);
    return this.load(context, accountId);
  }

  private writeAll(context: common.Context, items: FeedBookmark[]): void {
    let file: fs.File | undefined = undefined;
    try {
      const path: string = FeedBookmarkStore.path(context);
      file = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, JSON.stringify(items));
    } catch (error) {
      hilog.debug(DOMAIN, TAG, 'write failed: %{public}s', JSON.stringify(error));
    } finally {
      if (file !== undefined) {
        try {
          fs.closeSync(file);
        } catch (error) {
        }
      }
    }
  }
}

export const feedBookmarkStore: FeedBookmarkStore = new FeedBookmarkStore();
