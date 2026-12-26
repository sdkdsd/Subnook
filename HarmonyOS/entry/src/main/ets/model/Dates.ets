import { Subscription } from './Types';

const DAY_MS = 86400000;
export const MIN_DAY = -25567; // 1900-01-01, ArkUI DatePicker default lower boundary.
export const MAX_DAY = 2932896; // 9999-12-31
export const WEEKDAYS: string[] = ['一', '二', '三', '四', '五', '六', '日'];

export function dayOf(year: number, month: number, date: number): number {
  return Math.floor(Date.UTC(year, month - 1, date) / DAY_MS);
}

// Convert wall-clock dates to Kotlin LocalDate.toEpochDay. Never divide local midnight
// by 86400000. A DST transition can shorten or lengthen a civil day.
export function localDay(date: Date = new Date()): number {
  return dayOf(date.getFullYear(), date.getMonth() + 1, date.getDate());
}

export function utc(day: number): Date {
  return new Date(day * DAY_MS);
}

export function pickerDate(day: number): Date {
  const d = utc(day);
  return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), 12);
}

export function pad2(n: number): string {
  return n < 10 ? '0' + n.toString() : n.toString();
}

export function iso(day: number): string {
  const d = utc(day);
  return d.getUTCFullYear() + '-' + pad2(d.getUTCMonth() + 1) + '-' + pad2(d.getUTCDate());
}

export function shortDay(day: number): string {
  const d = utc(day);
  return (d.getUTCMonth() + 1) + '月' + d.getUTCDate() + '日';
}

export function monthTitle(day: number): string {
  const d = utc(day);
  return d.getUTCFullYear() + '年' + (d.getUTCMonth() + 1) + '月';
}

export function weekday(day: number): number {
  return (utc(day).getUTCDay() + 6) % 7;
}

export function monthStart(day: number, offset: number = 0): number {
  const d = utc(day);
  return dayOf(d.getUTCFullYear(), d.getUTCMonth() + 1 + offset, 1);
}

export function shift(day: number, count: number, unit: string, anchor: number, steps: number = 1): number {
  const span = count * steps;
  if (unit === 'DAY') {
    return day + span;
  }
  if (unit === 'WEEK') {
    return day + 7 * span;
  }
  const first = monthStart(day, unit === 'MONTH' ? span : span * 12);
  const last = monthStart(first, 1) - 1;
  return Math.min(first + anchor - 1, last);
}

export function advance(sub: Subscription, steps: number = 1): number {
  return shift(sub.nextBillingDay, sub.cycleCount, sub.cycleUnit, sub.anchorDay, steps);
}

// Jump directly to the first candidate instead of walking from a distant start date.
export function occurrences(sub: Subscription, from: number, to: number, onlyUpcoming: boolean = true): number[] {
  const dates: number[] = [];
  const first = onlyUpcoming ? Math.max(from, sub.nextBillingDay) : from;
  if (first > to) {
    return dates;
  }
  const unit = sub.cycleUnit;
  let index = 0;
  if (unit === 'DAY' || unit === 'WEEK') {
    index = Math.ceil((first - sub.nextBillingDay) / (sub.cycleCount * (unit === 'DAY' ? 1 : 7)));
  } else {
    const start = utc(first);
    const base = utc(sub.nextBillingDay);
    const months = 12 * (start.getUTCFullYear() - base.getUTCFullYear()) + start.getUTCMonth() - base.getUTCMonth();
    index = Math.floor(months / (sub.cycleCount * (unit === 'MONTH' ? 1 : 12)));
  }
  let current = index === 0 ? sub.nextBillingDay : advance(sub, index);
  while (current <= to) {
    if (current >= first) {
      dates.push(current);
    }
    index++;
    const next = index === 0 ? sub.nextBillingDay : advance(sub, index);
    if (next <= current) {
      throw new Error('周期必须大于 0');
    }
    current = next;
  }
  return dates;
}

export function dueText(days: number): string {
  if (days < 0) {
    return '逾期 ' + (-days) + ' 天';
  }
  return days === 0 ? '今天' : days === 1 ? '明天' : days === 2 ? '后天' : days + ' 天后';
}
