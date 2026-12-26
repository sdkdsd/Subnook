import { Ledger, Preset, Subscription } from '../model/Types';
import { draft, saveSub, settle, roll } from '../model/Billing';
import { PRESETS } from '../model/Catalog';
import { localDay, shift, utc } from '../model/Dates';
import { decodeLocal } from '../model/LocalCodec';

// Test-only adapter. All statements are in memory. Never included in release.
const DEMO = false;

function fixture(): Ledger {
  const state = new Ledger();
  if (DEMO) {
    const day = localDay();
    const names = ['iqiyi', 'spotify', 'netflix', 'applemusic', 'youtube', 'tencentvideo', 'youku'];
    const offsets = [-2, 0, 3, 6, 7, 8, 12];
    for (let i = 0; i < names.length; i++) {
      const p = PRESETS.find((q: Preset) => q.key === names[i]);
      const s = draft(day, 'CNY', p);
      s.nextBillingDay = day + offsets[i];
      s.anchorDay = utc(s.nextBillingDay).getUTCDate();
      s.active = i !== 6;
      s.autoRenew = i !== 0 && i !== 4;
      if (!s.autoRenew) {
        s.payMethod = 'MANUAL';
      }
      if (i === 3 || i === 4) {
        s.nextBillingDay = shift(s.nextBillingDay, -1, 'MONTH', s.anchorDay);
      }
      const id = saveSub(state, s);
      if (i === 3 || i === 4) {
        settle(state, id, s.nextBillingDay, true);
      }
    }
    const extra = draft(day, 'CNY');
    extra.name = '家庭云盘';
    extra.amount = 198;
    extra.cycleUnit = 'YEAR';
    extra.nextBillingDay = day + 14;
    extra.anchorDay = utc(extra.nextBillingDay).getUTCDate();
    extra.category = 'CLOUD';
    extra.color = -15003324;
    saveSub(state, extra);
  }
  return state;
}

export class Storage {
  private value: string = JSON.stringify(fixture());
  constructor(dir: string) {}
  read(): Ledger { return decodeLocal(this.value); }
  hasPrevious(): boolean { return false; }
  async recover(): Promise<Ledger> { return this.read(); }
  async update(change?: (state: Ledger) => void, today: number = localDay()): Promise<Ledger> {
    const state = this.read();
    if (change) {
      change(state);
    }
    if (roll(state, today) > 0 || change) {
      state.revision++;
      this.value = JSON.stringify(state);
    }
    return state;
  }
  async transaction(change: (state: Ledger) => Promise<boolean>): Promise<Ledger> {
    const s = this.read();
    if (await change(s)) {
      s.revision++;
      this.value = JSON.stringify(s);
    }
    return s;
  }
}
