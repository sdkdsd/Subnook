import { Ledger, Payment, Preset, Subscription, label } from './Types';
import { CYCLES, CATEGORIES, PRESETS } from './Catalog';
import { advance, MAX_DAY, shift, utc } from './Dates';
import { MAX_PAYMENTS, MAX_SUBS, validSub, validPng } from './Backup';
import { monthly } from './Money';

export const PAYABLE_DAYS = 3;

export function findSub(state: Ledger, id: number): Subscription {
  const sub = state.data.subscriptions.find((s: Subscription) => s.id === id);
  if (!sub) {
    throw new Error('订阅已变更，请刷新');
  }
  return sub;
}

export function defaultAuto(method: string): boolean {
  return method !== 'MANUAL' && method !== 'OTHER';
}

export function cycleText(count: number, unit: string): string {
  return '每' + (count === 1 ? '' : count.toString()) + label(CYCLES, unit);
}

export function presetSearch(query: string, category: string): Preset[] {
  const text = query.trim().toLowerCase();
  return PRESETS.filter((p: Preset) => (category === '' || p.category === category) &&
    (text === '' || p.name.toLowerCase().includes(text) || p.key.includes(text) ||
      label(CATEGORIES, p.category).toLowerCase().includes(text)));
}

export function draft(today: number, currency: string, preset?: Preset): Subscription {
  const s = new Subscription();
  s.currency = currency;
  if (preset) {
    s.presetKey = preset.key;
    s.name = preset.name;
    s.color = preset.color;
    s.iconType = preset.path ? 'PRESET' : 'MATERIAL';
    s.iconValue = preset.path ? preset.key : preset.material;
    s.category = preset.category;
    s.amount = preset.price;
    s.currency = preset.currency;
    s.cycleCount = preset.cycleCount;
    s.cycleUnit = preset.cycleUnit;
    s.payMethod = preset.payMethod;
    s.autoRenew = defaultAuto(preset.payMethod);
  }
  s.anchorDay = utc(today).getUTCDate();
  s.nextBillingDay = shift(today, s.cycleCount, s.cycleUnit, s.anchorDay);
  return s;
}

export function payable(s: Subscription, today: number): boolean {
  return s.active && s.nextBillingDay - today <= PAYABLE_DAYS;
}

export function shouldRemind(s: Subscription, today: number, reached: boolean): boolean {
  if (!s.active || !s.remindEnabled || !reached || s.remindedForDay === today || s.overdueNotifiedDay === today) {
    return false;
  }
  const days = s.nextBillingDay - today;
  return days < 0 ? !s.autoRenew : days <= s.remindDaysBefore;
}

export function reminderSent(s: Subscription, today: number): void {
  if (s.nextBillingDay < today) {
    s.overdueNotifiedDay = today;
  } else {
    s.remindedForDay = today;
  }
}

export function sorted(state: Ledger, filter: string = 'ALL'): Subscription[] {
  const items = state.data.subscriptions.filter((s: Subscription) => s.active &&
    (filter === 'ALL' || s.autoRenew === (filter === 'AUTO')));
  const order = state.data.settings.sort;
  return items.sort((a: Subscription, b: Subscription) => {
    if (order === 'NAME') {
      return a.name.toLowerCase().localeCompare(b.name.toLowerCase()) || a.id - b.id;
    }
    if (order === 'AMOUNT') {
      return monthly(b, state) - monthly(a, state) || a.id - b.id;
    }
    return a.nextBillingDay - b.nextBillingDay || a.id - b.id;
  });
}

export function orderedByDate(state: Ledger): Subscription[] {
  return state.data.subscriptions.filter((s: Subscription) => s.active)
    .sort((a: Subscription, b: Subscription) => a.nextBillingDay - b.nextBillingDay || a.id - b.id);
}

export function history(state: Ledger, id: number = 0): Payment[] {
  return state.data.payments.filter((p: Payment) => id === 0 || p.subscriptionId === id)
    .sort((a: Payment, b: Payment) => b.billingDay - a.billingDay || b.recordedAt - a.recordedAt || b.id - a.id);
}

function dropUnused(state: Ledger, oldKey: string): void {
  if (!oldKey || !state.data.icons[oldKey]) {
    return;
  }
  if (!state.data.subscriptions.some((s: Subscription) => s.iconType === 'CUSTOM' && s.iconValue === oldKey)) {
    const remaining: Record<string, string> = {};
    for (const key of Object.keys(state.data.icons)) {
      if (key !== oldKey) {
        remaining[key] = state.data.icons[key];
      }
    }
    state.data.icons = remaining;
  }
}

export function saveSub(state: Ledger, form: Subscription, expectedDay: number = 0, custom: string = ''): number {
  const copy = JSON.parse(JSON.stringify(form)) as Subscription;
  const creating = form.id === 0;
  if (creating && state.data.subscriptions.length >= MAX_SUBS) {
    throw new Error('订阅数量已达上限');
  }
  copy.id = creating ? state.nextSubscription : form.id;
  const original = creating ? undefined : findSub(state, form.id);
  if (original && original.nextBillingDay !== expectedDay) {
    throw new Error('账单日已更新，请返回后重新编辑');
  }
  if (original) {
    copy.remindedForDay = original.remindedForDay;
    copy.overdueNotifiedDay = original.overdueNotifiedDay;
    if (original.nextBillingDay !== copy.nextBillingDay || original.cycleUnit !== copy.cycleUnit) {
      copy.anchorDay = utc(copy.nextBillingDay).getUTCDate();
      copy.overdueNotifiedDay = null;
    } else {
      copy.anchorDay = original.anchorDay;
    }
  }
  const s = validSub(copy);
  if (s.iconType === 'CUSTOM' && custom.length > 0) {
    if (!validPng(custom)) {
      throw new Error('自定义图标无效');
    }
    state.data.icons[s.iconValue] = custom;
  }
  if (!original) {
    state.nextSubscription++;
    state.data.subscriptions.push(s);
  } else {
    const index = state.data.subscriptions.indexOf(original);
    state.data.subscriptions[index] = s;
    if (original.iconType === 'CUSTOM') {
      dropUnused(state, original.iconValue);
    }
  }
  return s.id;
}

export function removeSub(state: Ledger, id: number): void {
  const sub = findSub(state, id);
  state.data.subscriptions = state.data.subscriptions.filter((s: Subscription) => s.id !== id);
  state.data.payments = state.data.payments.filter((p: Payment) => p.subscriptionId !== id);
  if (sub.iconType === 'CUSTOM') {
    dropUnused(state, sub.iconValue);
  }
}

export function removePayment(state: Ledger, id: number): void {
  state.data.payments = state.data.payments.filter((p: Payment) => p.id !== id);
}

function record(state: Ledger, sub: Subscription, auto: boolean, now: number): void {
  if (state.data.payments.length >= MAX_PAYMENTS) {
    throw new Error('付款记录达到上限，请先导出备份');
  }
  const p = new Payment();
  p.id = state.nextPayment++;
  p.subscriptionId = sub.id;
  p.billingDay = sub.nextBillingDay;
  p.amount = sub.amount;
  p.currency = sub.currency;
  p.auto = auto;
  p.recordedAt = now;
  state.data.payments.push(p);
}

function nextChecked(s: Subscription): number {
  const next = advance(s);
  if (next <= s.nextBillingDay || next > MAX_DAY) {
    throw new Error('下一期超出支持的日期范围');
  }
  return next;
}

// Bind a tap to one specific billing day. A delayed double tap, old notification or
// racing background worker must never silently confirm the following cycle.
export function settle(state: Ledger, id: number, expectedDay: number, paid: boolean, now: number = Date.now()): void {
  const s = findSub(state, id);
  if (!s.active || s.nextBillingDay !== expectedDay) {
    throw new Error('本期已处理或已停用');
  }
  const next = nextChecked(s);
  if (paid && !state.data.payments.some((p: Payment) => p.subscriptionId === id && p.billingDay === expectedDay)) {
    record(state, s, false, now);
  }
  s.nextBillingDay = next;
  s.overdueNotifiedDay = null;
}

// Only dates strictly before today are auto-paid. An imported or edited ledger may
// already contain a payment at that date, so guard both the cursor and the record.
export function roll(state: Ledger, today: number, now: number = Date.now()): number {
  const active = state.data.subscriptions.filter((s: Subscription) => s.active && s.autoRenew && s.nextBillingDay < today);
  if (active.length === 0) {
    return 0;
  }
  const paid = new Set<string>();
  for (const p of state.data.payments) {
    paid.add(p.subscriptionId + '_' + p.billingDay);
  }
  let advanced = 0;
  for (const s of active) {
    while (s.nextBillingDay < today) {
      const next = nextChecked(s);
      if (!paid.has(s.id + '_' + s.nextBillingDay)) {
        record(state, s, true, now);
      }
      s.nextBillingDay = next;
      s.overdueNotifiedDay = null;
      advanced++;
    }
  }
  return advanced;
}
