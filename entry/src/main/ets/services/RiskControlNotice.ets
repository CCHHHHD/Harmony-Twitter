// Shared risk-control signal for every feed.
//
// X reports throttles and account challenges in several shapes: HTTP 429,
// an errors entry inside an HTTP 200 GraphQL body, or an access-control
// notice attached to otherwise usable data. Callers used to decide on their
// own, which is why the profile page silently degraded to a single post
// while the home feed kept rendering. Observing the result at the transport
// layer gives every page the same signal, including cold-start failures.

type RiskListener = () => void;

class RiskControlNoticeService {
  private activeFlag: boolean = false;
  private verification: boolean = false;
  private listeners: RiskListener[] = [];

  private static has(text: string, needle: string): boolean {
    return text.toLowerCase().indexOf(needle) >= 0;
  }

  // True when the account must be verified in the official X app; waiting
  // alone will not clear this class of challenge.
  private isVerification(status: number, text: string): boolean {
    return RiskControlNoticeService.has(text, 'could not authenticate') ||
      RiskControlNoticeService.has(text, 'not authorized') ||
      RiskControlNoticeService.has(text, 'temporarily locked') ||
      RiskControlNoticeService.has(text, 'account is suspended') ||
      RiskControlNoticeService.has(text, 'user is suspended') ||
      RiskControlNoticeService.has(text, 'login verification') ||
      RiskControlNoticeService.has(text, 'unusual activity');
  }

  private isWait(status: number, text: string): boolean {
    return status === 429 || RiskControlNoticeService.has(text, 'daily limit') ||
      RiskControlNoticeService.has(text, 'rate limit') ||
      RiskControlNoticeService.has(text, '(344)') ||
      RiskControlNoticeService.has(text, 'rate_limit_exceeded') ||
      RiskControlNoticeService.has(text, 'to protect our users') ||
      RiskControlNoticeService.has(text, 'slow down');
  }

  // Called from the transport on both failures and partial successes. Setting
  // the flag is sticky so a later successful cached read cannot erase a
  // warning the reader still needs to see.
  observe(status: number, text: string): void {
    const verification: boolean = this.isVerification(status, text);
    const wait: boolean = this.isWait(status, text);
    if (!verification && !wait) { return; }
    if (verification) { this.verification = true; }
    if (!this.activeFlag) {
      this.activeFlag = true;
      this.notify();
    }
  }

  active(): boolean { return this.activeFlag; }

  needsVerification(): boolean { return this.verification; }

  dismiss(): void {
    if (!this.activeFlag) { return; }
    this.activeFlag = false;
    this.verification = false;
    this.notify();
  }

  subscribe(listener: RiskListener): void {
    if (this.listeners.indexOf(listener) < 0) { this.listeners.push(listener); }
  }

  unsubscribe(listener: RiskListener): void {
    const index: number = this.listeners.indexOf(listener);
    if (index >= 0) { this.listeners.splice(index, 1); }
  }

  private notify(): void {
    const snapshot: RiskListener[] = [...this.listeners];
    for (let i: number = 0; i < snapshot.length; i++) { snapshot[i](); }
  }
}

export const riskControlNotice: RiskControlNoticeService = new RiskControlNoticeService();
