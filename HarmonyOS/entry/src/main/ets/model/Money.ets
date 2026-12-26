import { Currency, Exchange, Ledger, Subscription } from './Types';
import { CURRENCIES } from './Catalog';

export const YEAR_DAYS = 365.2425;
export const MAX_AMOUNT = 99999999999.99;
export const RATE_TTL = 24 * 60 * 60 * 1000;

export function currency(code: string): Currency {
  const c = CURRENCIES.find((item: Currency) => item.code === code);
  if (!c) {
    throw new Error('不支持的币种 ' + code);
  }
  return c;
}

export function parseAmount(value: string): number {
  const text = value.trim();
  if (!/^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{1,6})?$/.test(text)) {
    throw new Error('请输入非负金额，最多保留六位小数');
  }
  const n = Number(text.replace(/,/g, ''));
  if (!Number.isFinite(n) || n > MAX_AMOUNT) {
    throw new Error('金额超出范围');
  }
  return n;
}

export function formatMoney(amount: number, code: string, regional: boolean = true): string {
  if (!Number.isFinite(amount)) {
    return '—';
  }
  let prefix = currency(code).symbol;
  if (regional && (code === 'CNY' || code === 'USD')) {
    prefix = code === 'CNY' ? 'CN¥' : 'US$';
  }
  if (/[a-zA-Z]$/.test(prefix)) {
    prefix += ' ';
  }
  const noFractions = ['JPY', 'KRW', 'VND', 'IDR'].indexOf(code) >= 0;
  const scale = noFractions ? 1 : 100;
  const raw = Math.abs(amount) * scale;
  // Compensate for 1.005 and other decimal ties just below the integer boundary.
  const minor = Math.round(raw + Math.min(0.000001, raw * Number.EPSILON));
  const fraction = Math.round(minor % scale);
  const whole = Math.floor(minor / scale).toString();
  let result = '';
  for (let i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 === 0) {
      result += ',';
    }
    result += whole.charAt(i);
  }
  if (fraction !== 0) {
    result += (fraction < 10 ? '.0' : '.') + fraction;
  }
  return (amount < 0 ? '-' : '') + prefix + result;
}

export function rate(code: string, table: Exchange): number {
  const r = table.rates[code];
  return r > 0 && Number.isFinite(r) ? r : currency(code).rate;
}

export function convert(amount: number, from: string, to: string, table: Exchange): number {
  return from === to ? amount : amount / rate(from, table) * rate(to, table);
}

export function converted(amount: number, from: string, state: Ledger): number {
  return convert(amount, from, state.data.settings.displayCurrency, state.exchange);
}

export function periodCost(sub: Subscription, period: string): number {
  let year = sub.amount / sub.cycleCount;
  if (sub.cycleUnit === 'MONTH') {
    year *= 12;
  } else if (sub.cycleUnit !== 'YEAR') {
    year *= YEAR_DAYS / (sub.cycleUnit === 'DAY' ? 1 : 7);
  }
  return period === 'MONTH' ? year / 12 : period === 'WEEK' ? year * 7 / YEAR_DAYS : year;
}

export function monthly(sub: Subscription, state: Ledger): number {
  return converted(periodCost(sub, 'MONTH'), sub.currency, state);
}

export function total(state: Ledger, period: string): number {
  let sum = 0;
  for (const sub of state.data.subscriptions) {
    if (sub.active) {
      sum += converted(periodCost(sub, period), sub.currency, state);
    }
  }
  return sum;
}

export class RateResponse {
  result: string = '';
  base_code: string = '';
  rates: Record<string, number> = {};
}

export function parseRates(text: string, now: number = Date.now()): Exchange {
  const response = JSON.parse(text) as RateResponse;
  if (!response || response.result !== 'success' || response.base_code !== 'USD' ||
    !response.rates || response.rates['USD'] !== 1) {
    throw new Error('汇率来源或基准币种错误');
  }
  const exchange = new Exchange();
  for (const item of CURRENCIES) {
    const value = response.rates[item.code];
    if (!Number.isFinite(value) || value < 0.000001 || value > 1000000000) {
      throw new Error('汇率数据不完整');
    }
    exchange.rates[item.code] = value;
  }
  exchange.updatedAt = now;
  return exchange;
}
