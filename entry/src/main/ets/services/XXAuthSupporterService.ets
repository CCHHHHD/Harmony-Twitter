// Harmony X+ community fork - modified file.
// Licensed under Apache-2.0. See LICENSE and NOTICE.
// Change details: FORK_CHANGES.md

import { common } from '@kit.AbilityKit';
import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import http from '@ohos.net.http';
import { XXAUTH_APP_ID } from './XXAuthService';
import { accountStore } from './AccountStore';
import { SupporterRecord, XXAuthSupporterPolicy } from './XXAuthSupporterPolicy';

export const SUPPORTER_ACTIVE_KEY: string = 'harmonyx.supporter_active';
export const SUPPORTER_EXPIRY_KEY: string = 'harmonyx.supporter_expiry';
const LEGACY_ALIAS: string = 'harmonyx_supporter_v1';
const ACCOUNT_ALIAS: string = 'harmonyx_supporter_account_v2_';
const REFRESH_MS: number = 5 * 60 * 1000;

export enum SupporterOutcome { NONE, SUCCESS, INVALID, NETWORK, STORAGE, NO_ACCOUNT, CONFIG }

interface SupporterLoginRequest { card_no: string; machine_code: string; }
interface SupporterSession { card_id?: string; software_id?: string; expires_at?: string; bound_machine_code?: string; }
interface SupporterEnvelope { code: number; message?: string; data?: SupporterSession; }

// Binding is the stable X rest_id, shared by both product variants and every
// device/version. Cookies/tokens never go to XXAuth. Assets stay bundle-local;
// a fresh install/device/variant restores by verifying the original code.
export class XXAuthSupporterService {
  private records: SupporterRecord[] = [];
  private context: common.Context | null = null;
  private loadedAccounts: Set<string> = new Set<string>();
  private loading: Map<string, Promise<boolean>> = new Map<string, Promise<boolean>>();
  private running: Promise<SupporterOutcome> | null = null;
  private runningAccountId: string = '';
  private runningCode: string = '';
  private lastAttempts: Map<string, number> = new Map<string, number>();

  private bytes(value: string): Uint8Array { return new util.TextEncoder().encodeInto(value); }

  private async readSecret(alias: string): Promise<Uint8Array | null> {
    const query: asset.AssetMap = new Map();
    query.set(asset.Tag.ALIAS, this.bytes(alias));
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
    try {
      const rows: asset.AssetMap[] = await asset.query(query);
      if (rows.length === 0) { return null; }
      const secret: Uint8Array = rows[0].get(asset.Tag.SECRET) as Uint8Array;
      if (!(secret instanceof Uint8Array)) { throw new Error('Invalid supporter asset'); }
      return secret;
    } catch (error) {
      if ((error as BusinessError).code === asset.ErrorCode.NOT_FOUND) { return null; }
      throw new Error('Supporter storage unavailable');
    }
  }

  private async readAsset(accountId: string): Promise<boolean> {
    try {
      const secret: Uint8Array | null = await this.readSecret(ACCOUNT_ALIAS + accountId);
      if (secret !== null) {
        const record: SupporterRecord =
          JSON.parse(new util.TextDecoder('utf-8').decodeToString(secret)) as SupporterRecord;
        if (!XXAuthSupporterPolicy.valid(record) || record.accountId !== accountId) { return false; }
        this.records = XXAuthSupporterPolicy.upsert(this.records, record);
      } else {
        // Read old arrays without overwriting them. The next cloud-confirmed
        // write migrates just this account; other accounts remain recoverable.
        const legacy: Uint8Array | null = await this.readSecret(LEGACY_ALIAS);
        if (legacy !== null) {
          const parsed: SupporterRecord[] =
            JSON.parse(new util.TextDecoder('utf-8').decodeToString(legacy)) as SupporterRecord[];
          if (!(parsed instanceof Array)) { return false; }
          const record: SupporterRecord = XXAuthSupporterPolicy.recordFor(parsed, accountId);
          if (XXAuthSupporterPolicy.valid(record)) {
            this.records = XXAuthSupporterPolicy.upsert(this.records, record);
          }
        }
      }
      this.loadedAccounts.add(accountId);
      return true;
    } catch (error) {
      // Locked/unavailable/corrupt storage is retryable and must never be
      // mistaken for an empty cache that is safe to overwrite.
      return false;
    }
  }

  private async load(accountId: string): Promise<boolean> {
    if (this.loadedAccounts.has(accountId)) { return true; }
    const existing: Promise<boolean> | undefined = this.loading.get(accountId);
    if (existing !== undefined) { return existing; }
    const task: Promise<boolean> = this.readAsset(accountId);
    this.loading.set(accountId, task);
    try { return await task; }
    finally { this.loading.delete(accountId); }
  }

  private async save(record: SupporterRecord): Promise<void> {
    const secret: Uint8Array = this.bytes(JSON.stringify(record));
    if (secret.length > 1024) { throw new Error('Supporter asset too large'); }
    const attributes: asset.AssetMap = new Map();
    attributes.set(asset.Tag.ALIAS, this.bytes(ACCOUNT_ALIAS + record.accountId));
    attributes.set(asset.Tag.SECRET, secret);
    attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
    attributes.set(asset.Tag.SYNC_TYPE, asset.SyncType.NEVER);
    attributes.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    await asset.add(attributes);
    this.records = XXAuthSupporterPolicy.upsert(this.records, record);
  }

  private currentAccountId(context: common.Context): string {
    try {
      const account = accountStore.active(context);
      const id: string = account === null ? '' : account.userId;
      return XXAuthSupporterPolicy.accountIdValid(id) ? id : '';
    } catch (error) { return ''; }
  }

  private selectedAccountId(): string {
    return this.context === null ? '' : this.currentAccountId(this.context);
  }

  active(): boolean {
    // Read the actual account even if a component's watcher was skipped while
    // another refresh was running. Old async work never owns current UI state.
    return XXAuthSupporterPolicy.active(this.records, this.selectedAccountId(), Date.now());
  }

  // An unread/locked entitlement must never be interpreted as an ad-eligible user.
  cachedStateReady(): boolean {
    const accountId: string = this.selectedAccountId();
    return accountId.length > 0 && this.loadedAccounts.has(accountId);
  }

  private publish(): void {
    const record: SupporterRecord = XXAuthSupporterPolicy.recordFor(this.records, this.selectedAccountId());
    const live: boolean = this.active();
    AppStorage.setOrCreate<boolean>(SUPPORTER_ACTIVE_KEY, live);
    AppStorage.setOrCreate<number>(SUPPORTER_EXPIRY_KEY, live ? record.expiresAt : 0);
  }

  async sync(context: common.Context): Promise<void> {
    this.context = context;
    this.publish();
    // A switch during the asset read loads the latest account as well.
    let accountId: string = this.currentAccountId(context);
    while (accountId.length > 0) {
      await this.load(accountId);
      const current: string = this.currentAccountId(context);
      if (current === accountId) { break; }
      accountId = current;
    }
    this.publish();
  }

  async refresh(context: common.Context, force: boolean = false): Promise<SupporterOutcome> {
    const accountId: string = this.currentAccountId(context);
    await this.sync(context);
    if (accountId.length === 0 || this.currentAccountId(context) !== accountId) { return SupporterOutcome.NONE; }
    if (!this.loadedAccounts.has(accountId)) { return SupporterOutcome.STORAGE; }
    const record: SupporterRecord = XXAuthSupporterPolicy.recordFor(this.records, accountId);
    if (record.cardNo.length === 0) { return SupporterOutcome.NONE; }
    const lastAttempt: number = this.lastAttempts.get(accountId) ?? 0;
    const elapsed: number = Date.now() - lastAttempt;
    if (!force && elapsed >= 0 && elapsed < REFRESH_MS) { return SupporterOutcome.NONE; }
    return this.verifySerial(context, record.cardNo, accountId);
  }

  async activate(context: common.Context, input: string): Promise<SupporterOutcome> {
    // Capture before the first await: a code typed for A must never bind to B.
    const accountId: string = this.currentAccountId(context);
    await this.sync(context);
    if (accountId.length === 0) { return SupporterOutcome.NO_ACCOUNT; }
    if (this.currentAccountId(context) !== accountId) { return SupporterOutcome.NONE; }
    if (!this.loadedAccounts.has(accountId)) { return SupporterOutcome.STORAGE; }
    const code: string = input.trim();
    if (!/^[A-Za-z0-9_-]{8,256}$/.test(code)) { return SupporterOutcome.INVALID; }
    return this.verifySerial(context, code, accountId);
  }

  private async verifySerial(context: common.Context, code: string, accountId: string): Promise<SupporterOutcome> {
    while (this.running !== null) {
      if (this.runningAccountId === accountId && this.runningCode === code) { return this.running; }
      await this.running;
      if (this.currentAccountId(context) !== accountId) { return SupporterOutcome.NONE; }
    }
    if (this.currentAccountId(context) !== accountId) { return SupporterOutcome.NONE; }
    this.lastAttempts.set(accountId, Date.now());
    this.runningAccountId = accountId;
    this.runningCode = code;
    this.running = this.verify(code, accountId);
    try {
      const outcome: SupporterOutcome = await this.running;
      if (outcome === SupporterOutcome.NETWORK || outcome === SupporterOutcome.STORAGE || outcome === SupporterOutcome.CONFIG) {
        this.lastAttempts.delete(accountId);
      }
      return outcome;
    }
    finally {
      this.running = null;
      this.runningAccountId = '';
      this.runningCode = '';
      this.publish();
    }
  }

  private async invalidate(code: string, accountId: string): Promise<SupporterOutcome> {
    const current: SupporterRecord = XXAuthSupporterPolicy.recordFor(this.records, accountId);
    if (current.cardNo !== code) { return SupporterOutcome.INVALID; }
    const retired: SupporterRecord = new SupporterRecord();
    retired.cardNo = code;
    retired.accountId = accountId;
    retired.verifiedAt = Date.now();
    // An explicit cloud revocation takes effect in memory even if disk fails.
    this.records = XXAuthSupporterPolicy.upsert(this.records, retired);
    try { await this.save(retired); }
    catch (error) { return SupporterOutcome.STORAGE; }
    return SupporterOutcome.INVALID;
  }

  private async verify(code: string, accountId: string): Promise<SupporterOutcome> {
    // Local build: the supporter/paid-code system has been removed. Never
    // contact the third-party card validation endpoint.
    return SupporterOutcome.INVALID;
  }
}

export const xxAuthSupporterService: XXAuthSupporterService = new XXAuthSupporterService();
