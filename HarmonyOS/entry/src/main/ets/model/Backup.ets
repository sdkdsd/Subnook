import { Backup, Ledger, Payment, Settings, Subscription, PERIODS, SORTS, THEMES, has } from './Types';
import { CATEGORIES, CURRENCIES, CYCLES, METHODS } from './Catalog';
import { MIN_DAY, MAX_DAY, utc } from './Dates';
import { MAX_AMOUNT } from './Money';

export const MAX_IMPORT_BYTES = 16 * 1024 * 1024;
export const MAX_SUBS = 5000;
export const MAX_PAYMENTS = 80000;
const MAX_ID = 9007199254740000;
const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function verify(condition: boolean, field: string): void {
  if (!condition) {
    throw new Error('数据不合法 · ' + field);
  }
}

function integer(value: number, low: number, high: number, field: string): number {
  verify(Number.isSafeInteger(value) && value >= low && value <= high, field);
  return value;
}

function stringField(value: string, limit: number, field: string): string {
  verify(typeof value === 'string' && value.length <= limit, field);
  return value;
}

function flag(value: boolean, fallback: boolean): boolean {
  if (value === undefined) {
    return fallback;
  }
  verify(typeof value === 'boolean', '开关');
  return value;
}

function nullableDay(value: number | null): number | null {
  return value === null || value === undefined ? null : integer(value, MIN_DAY, MAX_DAY, '提醒日期');
}

function safeAmount(value: number): number {
  verify(Number.isFinite(value) && value >= 0 && value <= MAX_AMOUNT, '金额');
  return value;
}

function currencyCode(value: string): string {
  verify(has(CURRENCIES, value), '币种');
  return value;
}

function validSettings(input: Settings): Settings {
  verify(input !== null && typeof input === 'object' && !Array.isArray(input), '设置');
  const s = new Settings();
  s.displayCurrency = currencyCode(input.displayCurrency === undefined ? 'CNY' : input.displayCurrency);
  s.notifyHour = integer(input.notifyHour === undefined ? 9 : input.notifyHour, 0, 23, '小时');
  s.notifyMinute = integer(input.notifyMinute === undefined ? 0 : input.notifyMinute, 0, 59, '分钟');
  s.period = input.period === undefined ? 'MONTH' : input.period;
  s.sort = input.sort === undefined ? 'NEXT_DATE' : input.sort;
  s.theme = input.theme === undefined ? 'SYSTEM' : input.theme;
  verify(has(PERIODS, s.period) && has(SORTS, s.sort) && has(THEMES, s.theme), '设置选项');
  return s;
}

function iconName(key: string): boolean {
  // Backups never supply paths. Only PNG identifiers may be used as map keys.
  return /^[A-Za-z0-9_-]{1,124}\.png$/i.test(key);
}

function pngByte(data: string, pos: number): number {
  const i = Math.floor(pos / 3) * 4;
  const a = ALPHABET.indexOf(data.charAt(i));
  const b = ALPHABET.indexOf(data.charAt(i + 1));
  const c = ALPHABET.indexOf(data.charAt(i + 2));
  const d = ALPHABET.indexOf(data.charAt(i + 3));
  return pos % 3 === 0 ? (a << 2) | (b >> 4) : pos % 3 === 1 ? ((b & 15) << 4) | (c >> 2) :
    ((c & 3) << 6) | d;
}

function pngInt(data: string, offset: number): number {
  return ((pngByte(data, offset) * 256 + pngByte(data, offset + 1)) * 256 +
    pngByte(data, offset + 2)) * 256 + pngByte(data, offset + 3);
}

export function validPng(data: string): boolean {
  if (typeof data !== 'string' || data.length < 64 || data.length > 1024 * 1024 ||
    data.length % 4 !== 0 || !data.startsWith('iVBORw0KGgoAAAANSUhEUg') ||
    !/^[A-Za-z0-9+/]+={0,2}$/.test(data)) {
    return false;
  }
  const bytes = data.length / 4 * 3 - (data.endsWith('==') ? 2 : data.endsWith('=') ? 1 : 0);
  const width = pngInt(data, 16);
  const height = pngInt(data, 20);
  return width > 0 && width <= 1024 && height > 0 && height <= 1024 &&
    pngInt(data, bytes - 12) === 0 && pngInt(data, bytes - 8) === 0x49454e44 &&
    pngInt(data, bytes - 4) === 0xae426082;
}

export function validSub(raw: Subscription): Subscription {
  verify(raw !== null && typeof raw === 'object' && !Array.isArray(raw), '订阅');
  const s = new Subscription();
  s.id = integer(raw.id, 1, MAX_ID, '订阅编号');
  s.name = stringField(raw.name, 256, '名称').trim();
  verify(s.name.length > 0, '空名称');
  s.amount = safeAmount(raw.amount);
  s.currency = currencyCode(raw.currency);
  s.cycleCount = integer(raw.cycleCount === undefined ? 1 : raw.cycleCount, 1, 999, '周期');
  s.cycleUnit = raw.cycleUnit === undefined ? 'MONTH' : raw.cycleUnit;
  s.nextBillingDay = integer(raw.nextBillingDay, MIN_DAY, MAX_DAY, '下次付款日期');
  s.anchorDay = integer(raw.anchorDay === undefined ? utc(s.nextBillingDay).getUTCDate() : raw.anchorDay, 1, 31, '锚点');
  s.category = raw.category === undefined ? 'OTHER' : raw.category;
  s.payMethod = raw.payMethod === undefined ? 'OTHER' : raw.payMethod;
  verify(has(CYCLES, s.cycleUnit) && has(CATEGORIES, s.category) && has(METHODS, s.payMethod), '分类、周期或付款方式');
  s.iconType = raw.iconType === undefined ? 'TEXT' : raw.iconType;
  verify(['PRESET', 'CUSTOM', 'TEXT', 'MATERIAL'].indexOf(s.iconType) >= 0, '图标类型');
  s.iconValue = stringField(raw.iconValue === undefined ? '' : raw.iconValue, 256, '图标');
  if (s.iconType === 'CUSTOM') {
    verify(iconName(s.iconValue), '图标文件名');
  }
  s.color = integer(raw.color === undefined ? -16742021 : raw.color, -2147483648, 2147483647, '颜色');
  s.presetKey = raw.presetKey === undefined || raw.presetKey === null ? null : stringField(raw.presetKey, 128, '预设');
  s.autoRenew = flag(raw.autoRenew, true);
  s.active = flag(raw.active, true);
  s.remindEnabled = flag(raw.remindEnabled, true);
  s.remindDaysBefore = integer(raw.remindDaysBefore === undefined ? 3 : raw.remindDaysBefore, 0, 30, '提前天数');
  s.note = stringField(raw.note === undefined ? '' : raw.note, 16384, '备注');
  s.createdAt = integer(raw.createdAt === undefined ? Date.now() : raw.createdAt, 0, MAX_ID, '创建时间');
  s.remindedForDay = nullableDay(raw.remindedForDay);
  s.overdueNotifiedDay = nullableDay(raw.overdueNotifiedDay);
  return s;
}

function validPayment(raw: Payment, ids: Set<number>): Payment {
  verify(raw !== null && typeof raw === 'object', '记录');
  const p = new Payment();
  p.id = integer(raw.id, 1, MAX_ID, '记录编号');
  p.subscriptionId = integer(raw.subscriptionId, 1, MAX_ID, '记录所属订阅');
  verify(ids.has(p.subscriptionId), '记录找不到所属订阅');
  p.billingDay = integer(raw.billingDay, MIN_DAY, MAX_DAY, '付款账单日');
  p.amount = safeAmount(raw.amount);
  p.currency = currencyCode(raw.currency);
  verify(typeof raw.auto === 'boolean', '记账方式');
  p.auto = raw.auto;
  p.recordedAt = integer(raw.recordedAt === undefined ? Date.now() : raw.recordedAt, 0, MAX_ID, '记账时间');
  return p;
}

export function normalize(raw: Backup): Backup {
  if (!raw || (raw.app !== 'Subnook' && raw.app !== 'SubKeeper') || raw.version !== 1) {
    throw new Error('仅支持 Subnook 或 SubKeeper 的 v1 JSON 备份');
  }
  const result = new Backup();
  result.exportedAt = integer(raw.exportedAt === undefined ? Date.now() : raw.exportedAt, 0, MAX_ID, '导出时间');
  result.settings = validSettings(raw.settings);
  verify(Array.isArray(raw.subscriptions) && raw.subscriptions.length <= MAX_SUBS, '订阅列表');
  verify(Array.isArray(raw.payments) && raw.payments.length <= MAX_PAYMENTS, '付款记录列表');
  const ids = new Set<number>();
  const paymentIds = new Set<number>();
  for (const rawSub of raw.subscriptions) {
    const sub = validSub(rawSub);
    verify(!ids.has(sub.id), '订阅编号重复');
    ids.add(sub.id);
    result.subscriptions.push(sub);
  }
  for (const rawPayment of raw.payments) {
    const payment = validPayment(rawPayment, ids);
    verify(!paymentIds.has(payment.id), '付款编号重复');
    paymentIds.add(payment.id);
    result.payments.push(payment);
  }
  if (raw.icons !== undefined) {
    verify(raw.icons !== null && typeof raw.icons === 'object' && !Array.isArray(raw.icons), '自定义图标');
    const keys = Object.keys(raw.icons);
    verify(keys.length <= MAX_SUBS, '图标数量');
    for (const key of keys) {
      verify(iconName(key) && validPng(raw.icons[key]), '自定义 PNG');
      result.icons[key] = raw.icons[key];
    }
  }
  return result;
}

export function decodeBackup(text: string): Backup {
  if (text.length > MAX_IMPORT_BYTES) {
    throw new Error('备份超过 16 MiB');
  }
  let raw: Backup;
  try {
    raw = JSON.parse(text.trim()) as Backup;
  } catch {
    throw new Error('无法解析备份文件，请选择完整的 JSON');
  }
  return normalize(raw);
}

export function exportBackup(data: Backup, now: number = Date.now()): string {
  const output = new Backup();
  output.exportedAt = now;
  output.settings = data.settings;
  output.subscriptions = data.subscriptions;
  output.payments = data.payments;
  for (const sub of data.subscriptions) {
    if (sub.iconType === 'CUSTOM' && data.icons[sub.iconValue]) {
      output.icons[sub.iconValue] = data.icons[sub.iconValue];
    }
  }
  return JSON.stringify(output);
}

export function restore(state: Ledger, data: Backup): void {
  let subId = state.nextSubscription;
  let payId = state.nextPayment;
  for (const sub of data.subscriptions) {
    subId = Math.max(subId, sub.id + 1);
  }
  for (const p of data.payments) {
    payId = Math.max(payId, p.id + 1);
  }
  state.data = data;
  state.nextSubscription = subId;
  state.nextPayment = payId;
}
