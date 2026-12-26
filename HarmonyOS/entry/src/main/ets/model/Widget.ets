import { Ledger, Preset } from './Types';
import { PRESETS } from './Catalog';
import { payable } from './Billing';
import { dueText, shortDay, utc } from './Dates';
import { formatMoney } from './Money';
import { cardSummary } from './Reports';
import { routeOf } from './Links';

// Bounded data for FormKit. Do not put notes, custom PNGs or history on the desktop.
export class WidgetData {
  monthly: string = '—';
  next30: string = '—';
  caption: string = '打开 Subnook';
  names: string[] = [];
  amounts: string[] = [];
  dates: string[] = [];
  routes: string[] = [];
  emptyText: string = '添加第一项订阅';
  emptyRoute: string = 'add';
  wide: boolean = false;
  paymentRoutes: string[] = [];
  images: string[] = [];
  letters: string[] = [];
  colors: string[] = [];
  dueColors: string[] = [];
}

export function widgetData(book: Ledger, day: number, large: boolean): WidgetData {
  const w = new WidgetData();
  w.wide = large;
  const summary = cardSummary(book, day);
  w.monthly = summary.monthly;
  w.next30 = summary.next30;
  w.caption = summary.activeCount + ' 项订阅' + (summary.pending > 0 ? ' · ' + summary.pending + ' 项待付' : '');
  for (const s of summary.items.slice(0, large ? 5 : 1)) {
    w.names.push(s.name.slice(0, 30));
    w.amounts.push(formatMoney(s.amount, s.currency));
    const year = utc(s.nextBillingDay).getUTCFullYear();
    const yearLabel = utc(day).getUTCFullYear() === year ? '' : year + '年';
    w.dates.push(dueText(s.nextBillingDay - day) + ' · ' + yearLabel + shortDay(s.nextBillingDay));
    w.dueColors.push(s.nextBillingDay < day ? '#FFD5DE' : s.nextBillingDay === day ? '#FFE287' : '#F1EDFF');
    w.paymentRoutes.push(payable(s, day) ? routeOf(s, 'pay') : '');
    const original = s.iconType === 'PRESET' ? PRESETS.find((p: Preset) => p.key === s.iconValue) : undefined;
    w.images.push(original ? original.path : '');
    w.letters.push(Array.from(s.name)[0].toUpperCase());
    w.colors.push('#' + ('000000' + (s.color & 0xFFFFFF).toString(16)).slice(-6));
    w.routes.push(routeOf(s, 'view'));
  }
  return w;
}

export function widgetError(): WidgetData {
  const data = new WidgetData();
  data.emptyText = '请打开应用检查账本';
  data.emptyRoute = 'home';
  return data;
}
