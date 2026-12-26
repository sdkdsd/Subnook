import { Choice, Ledger, Payment, Preset, Subscription } from '../model/Types';
import { DESIGNS, PRESETS } from '../model/Catalog';
import { iso, localDay, pad2 } from '../model/Dates';
import { formatMoney } from '../model/Money';

export class Skin {
  dark: boolean;
  page: string;
  card: string;
  muted: string;
  ink: string;
  accent: string;
  accentSoft: string;
  field: string;
  line: string;
  warn: string;
  danger: string;
  ok: string;
  constructor(dark: boolean = false) {
    this.dark = dark;
    this.page = dark ? '#12121D' : '#F2F4FA';
    this.card = dark ? '#202032' : '#FFFFFF';
    this.ink = dark ? '#F5F4FF' : '#15192F';
    this.muted = dark ? '#B7B6CE' : '#646C85';
    this.accent = dark ? '#B9AAFF' : '#5740D9';
    this.accentSoft = dark ? '#372E5B' : '#F0EDFF';
    this.field = dark ? '#2A2B40' : '#F1F3F9';
    this.line = dark ? '#33354A' : '#E8EBF4';
    this.warn = dark ? '#FFC36F' : '#A95B00';
    this.danger = dark ? '#FF8E98' : '#C33447';
    this.ok = dark ? '#59DAD1' : '#007969';
  }
}

export class Commands {
  open: (screen: string) => void = () => {};
  back: () => void = () => {};
  edit: (s: Subscription) => void = () => {};
  create: (p?: Preset) => void = () => {};
  save: (s: Subscription, prev: number, icon: string) => void = () => {};
  remove: (s: Subscription) => void = () => {};
  removeRecord: (p: Payment) => void = () => {};
  pay: (s: Subscription, paid: boolean) => void = () => {};
  change: (f: (b: Ledger) => void) => void = () => {};
  toast: (message: string) => void = () => {};
  service: (name: string) => void = () => {};
  addEvent: (s: Subscription) => void = () => {};
  dirty: boolean = false;
}

export const PURPLE = '#6545E9';
export const SWATCHES: number[] = [
  0xFF604ADA | 0, 0xFF315FBD | 0, 0xFF0F8B91 | 0, 0xFF248757 | 0,
  0xFFC57823 | 0, 0xFFE05B45 | 0, 0xFFE14C89 | 0, 0xFF39425A | 0
];

export function designAsset(key: string): string {
  const safeKey = DESIGNS.indexOf(key) >= 0 ? key : 'Apps';
  return 'design/' + safeKey + '.svg';
}

export function tint(color: number): string {
  return '#' + ('000000' + (color & 0xFFFFFF).toString(16)).slice(-6);
}

export function contrast(color: number): string {
  const n = (color >> 16 & 255) * 299 + (color >> 8 & 255) * 587 + (color & 255) * 114;
  return n > 156000 ? '#18192A' : '#FFFFFF';
}

export function price(book: Ledger, amount: number): string {
  return formatMoney(amount, book.data.settings.displayCurrency, false);
}

export function rateStatus(book: Ledger): string {
  if (book.exchange.updatedAt === 0) {
    return '内置参考汇率';
  }
  const d = new Date(book.exchange.updatedAt);
  return '汇率更新于 ' + iso(localDay(d)) + ' ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes());
}

export function confirmDialog(ctx: UIContext, title: string, text: string, ok: string, action: () => void,
  dangerous: boolean = false): void {
  ctx.showAlertDialog({
    title: title, message: text,
    primaryButton: { value: '取消', action: () => {} },
    secondaryButton: { value: ok, fontColor: dangerous ? '#D43E50' : PURPLE, action: action }
  });
}

@Component
export struct Arrow {
  @Consume skin: Skin;
  @Prop color: string = '';
  build() {
    Image($r('app.media.ic_more')).width(16).height(16).colorFilter(iconTone(this.color || this.skin.muted))
      .draggable(false).accessibilityLevel('no')
  }
}

@Component
export struct Header {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Prop title: string;
  @Prop button: string = '';
  onButton: () => void = () => {};
  build() {
    Row({ space: 10 }) {
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_back')).width(21).height(21).colorFilter(iconTone(this.skin.ink)).draggable(false)
      }.width(42).height(42).backgroundColor(this.skin.card).accessibilityText('返回').id('goBack')
      .onClick(() => this.ops.back())
      Text(this.title).layoutWeight(1).maxLines(1).fontSize(22).fontWeight(FontWeight.Bold)
        .fontColor(this.skin.ink).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.button.length > 0) {
        Button(this.button).height(40).fontSize(15).fontWeight(FontWeight.Medium).fontColor(Color.White)
          .backgroundColor(PURPLE).onClick(() => this.onButton()).id('headerAction')
      }
    }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 }).backgroundColor(this.skin.page)
  }
}

@Component
export struct Heading {
  @Consume skin: Skin;
  @Prop title: string;
  @Prop count: number = -1;
  @Prop hint: string = '';
  build() {
    Row({ space: 8 }) {
      Text(this.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
      if (this.count >= 0) {
        Text(this.count.toString()).fontSize(12).fontColor(this.skin.muted)
          .padding({ left: 7, right: 7, top: 2, bottom: 2 }).backgroundColor(this.skin.line).borderRadius(12)
      }
      Blank()
      if (this.hint) {
        Text(this.hint).fontSize(12).fontColor(this.skin.muted)
      }
    }.width('100%').padding({ left: 3, right: 3, top: 9, bottom: 3 })
  }
}

@Component
export struct Empty {
  @Consume skin: Skin;
  @Prop title: string;
  @Prop detail: string = '';
  @Prop action: string = '';
  onAction: () => void = () => {};
  build() {
    Column({ space: 10 }) {
      Stack() {
        Image($r('app.media.ic_box')).width(28).height(28).colorFilter(iconTone(this.skin.accent)).draggable(false)
      }.width(54).height(54).backgroundColor(this.skin.accentSoft).borderRadius(20)
      Text(this.title).fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
      if (this.detail) {
        Text(this.detail).fontSize(14).fontColor(this.skin.muted).textAlign(TextAlign.Center).lineHeight(21)
      }
      if (this.action) {
        Button(this.action).height(43).fontSize(15).fontColor(Color.White).backgroundColor(PURPLE)
          .onClick(() => this.onAction()).id('emptyAction').margin({ top: 4 })
      }
    }.padding(24).width('100%').borderRadius(22).backgroundColor(this.skin.card)
  }
}

@Component
export struct Avatar {
  @Consume book: Ledger;
  @Prop sub: Subscription;
  @Prop edge: number = 44;
  @Prop custom: string = '';

  private asset(): string {
    if (this.sub.iconType !== 'PRESET') {
      return '';
    }
    const item = PRESETS.find((item: Preset) => item.key === this.sub.iconValue || item.key === this.sub.presetKey);
    return item ? item.path : '';
  }

  private picture(): string {
    return this.custom || this.book.data.icons[this.sub.iconValue] || '';
  }

  private initials(): string {
    const value = (this.sub.iconType === 'TEXT' && this.sub.iconValue.trim() || this.sub.name).trim();
    if (value.length === 0) {
      return 'S';
    }
    return Array.from(value).slice(0, value.charCodeAt(0) > 0x2E80 ? 1 : 2).join('').toUpperCase();
  }

  build() {
    Stack() {
      if (this.asset()) {
        Image($rawfile(this.asset())).width('100%').height('100%').objectFit(ImageFit.Cover).draggable(false)
      } else if (this.sub.iconType === 'CUSTOM' && this.picture()) {
        Image('data:image/png;base64,' + this.picture()).width('100%').height('100%')
          .objectFit(ImageFit.Cover).draggable(false)
      } else if (this.sub.iconType === 'MATERIAL') {
        Image($rawfile(designAsset(this.sub.iconValue))).width('64%').height('64%')
          .colorFilter(iconTone(contrast(this.sub.color))).draggable(false)
      } else {
        Text(this.initials())
          .fontSize(this.edge * (this.sub.iconType === 'TEXT' && this.initials().length > 1 ? 0.36 : 0.49)).fontWeight(FontWeight.Bold).fontColor(contrast(this.sub.color))
          .maxLines(1).maxFontScale(1)
      }
    }.width(this.edge).height(this.edge).borderRadius(this.edge * 0.29).clip(true)
      .backgroundColor(tint(this.sub.color)).accessibilityLevel('no')
  }
}

@Component
export struct Pick {
  @Consume skin: Skin;
  @Prop selected: string;
  @Prop list: Choice[];
  @Prop compact: boolean = false;
  @Prop hero: boolean = false;
  @Prop name: string = '';
  choose: (key: string) => void = () => {};

  private options(): SelectOption[] {
    return this.list.map((item: Choice): SelectOption => {
      return { value: this.compact ? item.code + ' · ' + item.label : item.label };
    });
  }

  private currentIndex(): number {
    return Math.max(0, this.list.findIndex((item: Choice) => item.code === this.selected));
  }

  build() {
    Select(this.options()).selected(this.currentIndex())
      .value(this.compact && !this.hero ? this.selected : this.compact ? this.selected + ' · ' +
        this.list[this.currentIndex()].label : this.list[this.currentIndex()].label)
      .font({ size: this.hero ? 13 : 14, weight: FontWeight.Medium }).fontColor(this.hero ? '#FFFFFF' : this.skin.ink)
      .backgroundColor(this.hero ? '#30FFFFFF' : this.skin.field).borderRadius(19).height(this.hero ? 34 : 40)
      .optionFont({ size: 15 }).selectedOptionFontColor(this.skin.accent).accessibilityText(this.name)
      .id('pick' + this.name)
      .onSelect((index: number) => {
        if (index >= 0 && index < this.list.length) {
          this.choose(this.list[index].code);
        }
      })
  }
}

@Component
export struct SwitchLine {
  @Consume skin: Skin;
  @Prop name: string;
  @Prop note: string = '';
  @Prop value: boolean;
  change: (next: boolean) => void = () => {};
  build() {
    Row({ space: 12 }) {
      Column({ space: 3 }) {
        Text(this.name).fontSize(16).fontColor(this.skin.ink)
        if (this.note) {
          Text(this.note).fontSize(12).fontColor(this.skin.muted).lineHeight(18)
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.value }).selectedColor(PURPLE).accessibilityText(this.name)
        .id('switch' + this.name)
        .onChange((next: boolean) => this.change(next))
    }.width('100%').constraintSize({ minHeight: 44 })
  }
}

@Component
export struct LinkLine {
  @Consume skin: Skin;
  @Prop name: string;
  @Prop message: string = '';
  @Prop danger: boolean = false;
  tap: () => void = () => {};
  build() {
    Row({ space: 6 }) {
      Text(this.name).fontSize(16).fontColor(this.danger ? this.skin.danger : this.skin.ink)
      Blank()
      if (this.message) {
        Text(this.message).fontSize(14).fontColor(this.skin.muted).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '55%' })
      }
      Arrow()
    }.width('100%').constraintSize({ minHeight: 46 }).onClick(() => this.tap())
      .accessibilityGroup(true)
  }
}

// Preserve the open contours of line icons. Recolour only rendered pixels.
export function iconTone(hex: string): ColorFilter {
  const n = parseInt(hex.slice(-6), 16);
  return new ColorFilter([
    0, 0, 0, ((n >> 16) & 255) / 255, 0,
    0, 0, 0, ((n >> 8) & 255) / 255, 0,
    0, 0, 0, (n & 255) / 255, 0,
    0, 0, 0, 1, 0
  ]);
}
