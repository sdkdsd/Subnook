import { Choice, Ledger, Payment, Subscription, label } from './Types';
import { CATEGORIES, METHODS, CURRENCIES } from './Catalog';
import { monthStart, occurrences, utc, weekday } from './Dates';
import { converted, monthly, periodCost, total, formatMoney } from './Money';
import { orderedByDate, payable } from './Billing';

export const CHART_COLORS: string[] = ['#6154E7', '#0DAA9E', '#F89B46', '#EC6598', '#4998F5', '#9970D7',
  '#58B86B', '#D65D5D', '#5280A5', '#2DA2CC', '#AC67A5', '#839744', '#CF8755', '#687486'];

export class BillEvent {
  sub: Subscription;
  day: number;
  amount: number;
  currency: string;
  kind: string;
  constructor(sub: Subscription, day: number, amount: number, currency: string, kind: string) {
    this.sub = sub;
    this.day = day;
    this.amount = amount;
    this.currency = currency;
    this.kind = kind;
  }
}

export class DayCell {
  day: number;
  inside: boolean;
  events: BillEvent[] = [];
  constructor(day: number, inside: boolean) {
    this.day = day;
    this.inside = inside;
  }
}

export class MonthGrid {
  cells: DayCell[] = [];
  events: BillEvent[] = [];
  total: number = 0;
  paid: number = 0;
  upcoming: number = 0;
}

function paymentKeys(payments: Payment[], from: number, to: number): Set<string> {
  const keys = new Set<string>();
  for (const p of payments) {
    if (p.billingDay >= from && p.billingDay <= to) {
      keys.add(p.subscriptionId + '_' + p.billingDay);
    }
  }
  return keys;
}

export function calendar(state: Ledger, focus: number, today: number): MonthGrid {
  const result = new MonthGrid();
  const start = monthStart(focus);
  const end = monthStart(start, 1) - 1;
  const offset = weekday(start);
  const count = 7 * Math.ceil((offset + end - start + 1) / 7);
  for (let i = 0; i < count; i++) {
    const day = start + i - offset;
    result.cells.push(new DayCell(day, day >= start && day <= end));
  }
  const paid = paymentKeys(state.data.payments, start, end);
  const byId = new Map<number, Subscription>();
  for (const s of state.data.subscriptions) {
    byId.set(s.id, s);
    if (!s.active) {
      continue;
    }
    const due = s.nextBillingDay;
    if (due < today && due >= start && due <= end && !s.autoRenew && !paid.has(s.id + '_' + due)) {
      result.events.push(new BillEvent(s, due, s.amount, s.currency, 'OVERDUE'));
    }
    for (const day of occurrences(s, Math.max(start, today), end)) {
      if (!paid.has(s.id + '_' + day)) {
        result.events.push(new BillEvent(s, day, s.amount, s.currency, 'UPCOMING'));
      }
    }
  }
  for (const p of state.data.payments) {
    if (p.billingDay >= start && p.billingDay <= end) {
      const sub = byId.get(p.subscriptionId);
      if (sub) {
        result.events.push(new BillEvent(sub, p.billingDay, p.amount, p.currency, 'PAID'));
      }
    }
  }
  result.events.sort((a: BillEvent, b: BillEvent) => a.day - b.day || a.sub.id - b.sub.id);
  for (const event of result.events) {
    result.cells[event.day - start + offset].events.push(event);
    const value = converted(event.amount, event.currency, state);
    if (event.kind === 'PAID') {
      result.paid += value;
    } else {
      result.upcoming += value;
    }
  }
  result.total = result.paid + result.upcoming;
  return result;
}

export class Slice {
  key: string;
  name: string;
  count: number = 0;
  value: number = 0;
  original: number = 0;
  color: string = '';
  constructor(key: string, name: string) {
    this.key = key;
    this.name = name;
  }
}

export class MonthValue {
  first: number;
  value: number = 0;
  count: number = 0;
  constructor(first: number) {
    this.first = first;
  }
}

export class Report {
  weekly: number = 0;
  monthly: number = 0;
  annual: number = 0;
  paidYear: number = 0;
  paidAll: number = 0;
  future: number = 0;
  peak: number = 0;
  months: MonthValue[] = [];
  categories: Slice[] = [];
  methods: Slice[] = [];
  renewals: Slice[] = [];
  currencies: Slice[] = [];
  ranking: Subscription[] = [];
}

function segment(items: Slice[], list: Choice[], key: string, value: number, orig: number): void {
  let item = items.find((s: Slice) => s.key === key);
  if (!item) {
    item = new Slice(key, label(list, key));
    items.push(item);
  }
  item.count++;
  item.value += value;
  item.original += orig;
}

function colorize(items: Slice[], offset: number): void {
  items.sort((a: Slice, b: Slice) => b.value - a.value);
  for (let i = 0; i < items.length; i++) {
    items[i].color = CHART_COLORS[(i + offset) % CHART_COLORS.length];
  }
}

export function forecast(state: Ledger, first: number, last: number): MonthValue {
  const paid = paymentKeys(state.data.payments, first, last);
  const item = new MonthValue(monthStart(first));
  for (const s of state.data.subscriptions) {
    if (!s.active) {
      continue;
    }
    let count = 0;
    for (const day of occurrences(s, first, last)) {
      if (!paid.has(s.id + '_' + day)) {
        count++;
      }
    }
    item.count += count;
    item.value += converted(s.amount * count, s.currency, state);
  }
  return item;
}

export function report(state: Ledger, today: number): Report {
  const r = new Report();
  const types: Choice[] = [new Choice('AUTO', '自动续费'), new Choice('MANUAL', '手动付款')];
  r.weekly = total(state, 'WEEK');
  r.monthly = total(state, 'MONTH');
  r.annual = total(state, 'YEAR');
  for (const s of state.data.subscriptions) {
    if (s.active) {
      const original = periodCost(s, 'MONTH');
      const value = converted(original, s.currency, state);
      segment(r.categories, CATEGORIES, s.category, value, original);
      segment(r.methods, METHODS, s.payMethod, value, original);
      segment(r.renewals, types, s.autoRenew ? 'AUTO' : 'MANUAL', value, original);
      segment(r.currencies, CURRENCIES, s.currency, value, original);
      r.ranking.push(s);
    }
  }
  colorize(r.categories, 0);
  colorize(r.methods, 3);
  colorize(r.renewals, 1);
  colorize(r.currencies, 4);
  r.ranking.sort((a: Subscription, b: Subscription) => monthly(b, state) - monthly(a, state));
  r.ranking = r.ranking.slice(0, 10);
  for (let i = 0; i < 12; i++) {
    const first = monthStart(today, i);
    const item = forecast(state, Math.max(first, today), monthStart(first, 1) - 1);
    r.months.push(item);
    r.future += item.value;
    r.peak = Math.max(r.peak, item.value);
  }
  const year = utc(today).getUTCFullYear();
  for (const p of state.data.payments) {
    const amount = converted(p.amount, p.currency, state);
    if (utc(p.billingDay).getUTCFullYear() === year) {
      r.paidYear += amount;
    }
    r.paidAll += amount;
  }
  return r;
}

export class CardSummary {
  monthly: string = '';
  next30: string = '';
  activeCount: number = 0;
  pending: number = 0;
  items: Subscription[] = [];
}

export function cardSummary(state: Ledger, today: number): CardSummary {
  const card = new CardSummary();
  const active = orderedByDate(state);
  const code = state.data.settings.displayCurrency;
  card.activeCount = active.length;
  card.pending = active.filter((s: Subscription) => payable(s, today)).length;
  card.monthly = formatMoney(total(state, 'MONTH'), code);
  card.next30 = formatMoney(forecast(state, today, today + 29).value, code);
  card.items = active.slice(0, 8);
  return card;
}
