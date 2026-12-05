// Harmony X+ community fork - modified file.
// Licensed under Apache-2.0. See LICENSE and NOTICE.
// Change details: FORK_CHANGES.md

import { XXAuthAnnouncement, XXAuthArticle, XXAuthBanner, XXAuthResult,
  XXAuthVariable, XXAuthVersion, XXAuthVersionCheck } from '../models/XXAuth';

// Public software identifier kept for compatibility with local chat decoration.
// This build never contacts any remote announcement/update endpoint.
export const XXAUTH_APP_ID: string = '2778143c-260a-4e04-83ad-2889f6aaad0d';
export const XXAUTH_PLATFORM: string = 'harmonyos';
export const XXAUTH_CHANNEL: string = 'stable';

class LocalVersionCheck implements XXAuthVersionCheck {
  is_latest: boolean = true;
}

class EmptyPayload {
}

function emptyResult<T>(): XXAuthResult<T> {
  const result: XXAuthResult<T> = new XXAuthResult<T>();
  result.ok = true;
  result.status = 200;
  result.code = 0;
  return result;
}

export class XXAuthService {
  announcements(): Promise<XXAuthResult<XXAuthAnnouncement[]>> {
    const result: XXAuthResult<XXAuthAnnouncement[]> = emptyResult<XXAuthAnnouncement[]>();
    result.data = [];
    return Promise.resolve(result);
  }

  articles(): Promise<XXAuthResult<XXAuthArticle[]>> {
    const result: XXAuthResult<XXAuthArticle[]> = emptyResult<XXAuthArticle[]>();
    result.data = [];
    return Promise.resolve(result);
  }

  banners(): Promise<XXAuthResult<XXAuthBanner[]>> {
    const result: XXAuthResult<XXAuthBanner[]> = emptyResult<XXAuthBanner[]>();
    result.data = [];
    return Promise.resolve(result);
  }

  latestVersion(): Promise<XXAuthResult<XXAuthVersion>> {
    return Promise.resolve(emptyResult<XXAuthVersion>());
  }

  checkVersion(_version: string, _deviceId: string): Promise<XXAuthResult<XXAuthVersionCheck>> {
    const result: XXAuthResult<XXAuthVersionCheck> = emptyResult<XXAuthVersionCheck>();
    result.data = new LocalVersionCheck();
    return Promise.resolve(result);
  }

  versions(): Promise<XXAuthResult<XXAuthVersion[]>> {
    const result: XXAuthResult<XXAuthVersion[]> = emptyResult<XXAuthVersion[]>();
    result.data = [];
    return Promise.resolve(result);
  }

  variables(): Promise<XXAuthResult<XXAuthVariable[]>> {
    const result: XXAuthResult<XXAuthVariable[]> = emptyResult<XXAuthVariable[]>();
    result.data = [];
    return Promise.resolve(result);
  }

  variable(_key: string): Promise<XXAuthResult<Object>> {
    const result: XXAuthResult<Object> = emptyResult<Object>();
    result.data = new EmptyPayload();
    return Promise.resolve(result);
  }
}

export const xxAuthService: XXAuthService = new XXAuthService();
