import { iconTone } from './Shared';
import { Choice, Ledger, Subscription, PERIODS, SORTS, label } from '../model/Types';
import { CURRENCIES, METHODS } from '../model/Catalog';
import { cycleText, orderedByDate, sorted, payable } from '../model/Billing';
import { formatMoney, monthly, total } from '../model/Money';
import { WEEKDAYS, shortDay, dueText, weekday } from '../model/Dates';
import { forecast } from '../model/Reports';
import { Commands, Skin, Avatar, Arrow, Heading, Pick, Empty, PURPLE, tint, price, rateStatus } from './Shared';

const FILTERS: Choice[] = [new Choice('ALL', '全部'), new Choice('AUTO', '自动'), new Choice('MANUAL', '手动')];

class Share {
  name: string;
  ratio: number;
  color: string;
  constructor(name: string, ratio: number, color: string) {
    this.name = name;
    this.ratio = ratio;
    this.color = color;
  }
}

class Overview {
  active: Subscription[] = [];
  inactive: Subscription[] = [];
  pending: Subscription[] = [];
  shares: Share[] = [];
  average: number = 0;
  annual: number = 0;
  next30: number = 0;
  constructor(b?: Ledger, today: number = 0) {
    if (!b) {
      return;
    }
    this.active = sorted(b);
    this.inactive = b.data.subscriptions.filter((s: Subscription) => !s.active);
    this.pending = orderedByDate(b).filter((s: Subscription) => payable(s, today));
    this.average = total(b, b.data.settings.period);
    this.annual = total(b, 'YEAR');
    this.next30 = forecast(b, today, today + 29).value;
    if (this.annual > 0) {
      const ranked = this.active.slice().sort((a: Subscription, c: Subscription) => monthly(c, b) - monthly(a, b));
      let sum = 0;
      for (const s of ranked.slice(0, 9)) {
        const ratio = monthly(s, b) * 12 / this.annual;
        if (ratio > 0) {
          this.shares.push(new Share(s.name, ratio, tint(s.color)));
          sum += ratio;
        }
      }
      if (sum < 0.99999) {
        this.shares.push(new Share('其他', 1 - sum, '#C6BEEA'));
      }
    }
  }
}

@Component
export struct Home {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Consume @Watch('refresh') book: Ledger;
  @Consume @Watch('refresh') today: number;
  @State summary: Overview = new Overview();
  @State filtering: string = 'ALL';
  @State reveal: boolean = false;
  @State sortOpen: boolean = false;
  @State listed: number = 30;
  @State pendingLimit: number = 8;
  @State inactiveLimit: number = 15;
  private refresh(): void {
    this.summary = new Overview(this.book, this.today);
  }

  aboutToAppear(): void {
    this.refresh();
  }

  private filtered(): Subscription[] {
    if (this.filtering === 'ALL') {
      return this.summary.active;
    }
    return this.summary.active.filter((s: Subscription) => s.autoRenew === (this.filtering === 'AUTO'));
  }

  @Builder
  top() {
    Row({ space: 10 }) {
      Column({ space: 4 }) {
        Text(shortDay(this.today) + '  星期' + WEEKDAYS[weekday(this.today)]).fontSize(14)
          .fontWeight(FontWeight.Medium).fontColor(this.skin.muted)
        Text('我的订阅').fontSize(27).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_sort')).width(20).height(20).colorFilter(iconTone(this.skin.ink)).draggable(false)
      }.width(42).height(42).backgroundColor(this.skin.card).accessibilityText('排序方式').id('sortButton')
      .onClick(() => this.sortOpen = !this.sortOpen)
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_add')).width(22).height(22).colorFilter(iconTone('#FFFFFF')).draggable(false)
      }.width(42).height(42).backgroundColor(PURPLE).accessibilityText('添加订阅').id('newSub')
      .shadow({ radius: 11, color: '#306345E9', offsetY: 4 }).onClick(() => this.ops.open('presets'))
    }.width('100%').padding({ left: 4, top: 15, bottom: 4 })
    if (this.sortOpen) {
      Column() {
        ForEach(SORTS, (item: Choice) => {
          Row() {
            Text(item.label).fontSize(15).fontColor(this.skin.ink)
            Blank()
            if (this.book.data.settings.sort === item.code) {
              Image($r('app.media.ic_check')).colorFilter(iconTone(this.skin.accent)).width(21).height(21)
            }
          }.width('100%').height(44).onClick(() => {
            this.ops.change((b: Ledger) => b.data.settings.sort = item.code);
            this.sortOpen = false;
          })
        }, (item: Choice) => item.code)
      }.width('100%').padding({ left: 16, right: 16, top: 4, bottom: 4 })
      .backgroundColor(this.skin.card).borderRadius(20)
    }
  }

  @Builder
  metric(name: string, value: string) {
    Column({ space: 4 }) {
      Text(name).fontSize(12).fontColor('#D8D4FF').maxLines(1)
      Text(value).maxLines(1).maxFontSize(15).minFontSize(10).fontWeight(FontWeight.Bold).fontColor(Color.White)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
  }

  @Builder
  hero() {
    Column({ space: 12 }) {
      Row() {
        Text('每' + label(PERIODS, this.book.data.settings.period) + '平均支出').fontColor('#EEEAFF')
          .fontSize(14).fontWeight(FontWeight.Medium).layoutWeight(1)
        Pick({ selected: this.book.data.settings.displayCurrency, list: CURRENCIES, hero: true, compact: true,
          name: '显示币种', choose: (code: string) => this.ops.change((b: Ledger) => b.data.settings.displayCurrency = code) })
      }.width('100%')
      Text(price(this.book, this.summary.average)).fontWeight(FontWeight.Bold).fontColor(Color.White)
        .width('100%').height(50).maxLines(1).maxFontSize(43).minFontSize(16)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.summary.shares.length > 0) {
        Column({ space: 8 }) {
          Row() {
            ForEach(this.summary.shares, (part: Share) => {
              Row().layoutWeight(part.ratio * 100000).height(8).backgroundColor(part.color)
            }, (part: Share, i: number) => i + '_' + this.book.revision + '_' + part.ratio)
          }.width('100%').height(8).clip(true).borderRadius(6).backgroundColor('#40FFFFFF')
          Row({ space: 8 }) {
            ForEach(this.summary.shares.slice(0, 3), (part: Share) => {
              Row({ space: 4 }) {
                Row().width(7).height(7).borderRadius(4).backgroundColor(part.color)
                Text(part.name).fontSize(11).fontColor('#F4F0FF').maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '60%' })
                Text(Math.round(part.ratio * 100) + '%').fontSize(11).fontColor('#F4F0FF')
              }.layoutWeight(1)
            }, (part: Share, i: number) => i + '_' + this.book.revision + '_' + part.name)
          }.width('100%')
        }
      }
      Row({ space: 10 }) {
        this.metric('未来 30 天', price(this.book, this.summary.next30))
        this.metric('全年预计', price(this.book, this.summary.annual))
        this.metric('订阅数', this.summary.active.length.toString())
      }.width('100%').margin({ top: 3, bottom: 3 })
      Row() {
        ForEach(PERIODS, (period: Choice) => {
          Text('按' + period.label).fontSize(14).height(36).layoutWeight(1).textAlign(TextAlign.Center)
            .fontWeight(FontWeight.Medium).borderRadius(22)
            .backgroundColor(this.book.data.settings.period === period.code ? Color.White : Color.Transparent)
            .fontColor(this.book.data.settings.period === period.code ? '#5031C2' : '#FFFFFF')
            .onClick(() => this.ops.change((b: Ledger) => b.data.settings.period = period.code))
            .id('period' + period.code)
        }, (period: Choice) => period.code)
      }.padding(4).backgroundColor('#390C073D').borderRadius(24).width('100%')
      Row({ space: 2 }) {
        Text(rateStatus(this.book)).fontSize(11).fontColor('#E1DDFB').layoutWeight(1).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('详细统计').fontSize(12).fontColor(Color.White)
        Arrow({ color: '#FFFFFF' })
      }.width('100%')
    }.width('100%').padding(20).borderRadius(27).alignItems(HorizontalAlign.Start)
      .linearGradient({ angle: 145, colors: [['#4234C9', 0], ['#7142DF', 0.52], ['#8E32E9', 1]] })
      .shadow({ radius: 16, color: '#225A3BC9', offsetY: 7 })
      .onClick(() => this.ops.open('stats')).id('statsSummary').accessibilityText('查看支出统计')
  }

  @Builder
  item(s: Subscription, pending: boolean) {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Avatar({ sub: s })
        Column({ space: 5 }) {
          Text(s.name).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.skin.ink).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Row({ space: 6 }) {
            if (s.active) {
              Text(dueText(s.nextBillingDay - this.today)).fontSize(12)
                .fontColor(s.nextBillingDay < this.today ? this.skin.danger :
                  s.nextBillingDay === this.today ? this.skin.warn : this.skin.accent)
                .backgroundColor(s.nextBillingDay < this.today ? '#1AF47777' :
                  s.nextBillingDay === this.today ? '#24FFAE34' : this.skin.accentSoft)
                .borderRadius(9).padding({ left: 7, right: 7, top: 2, bottom: 2 }).maxLines(1)
            }
            Text(s.active ? (s.autoRenew ? '自动' : '手动') : '已停用').fontSize(12).fontColor(this.skin.muted)
          }.width('100%')
          if (!pending) {
            Text((s.active ? shortDay(s.nextBillingDay) + ' · ' : '') + label(METHODS, s.payMethod))
              .fontSize(12).fontColor(this.skin.muted).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Column({ space: 4 }) {
          Text(formatMoney(s.amount, s.currency)).maxFontSize(16).minFontSize(11)
            .fontWeight(FontWeight.Bold).fontColor(this.skin.ink).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (!pending) {
            Text(cycleText(s.cycleCount, s.cycleUnit)).fontSize(12).fontColor(this.skin.muted)
          }
        }.alignItems(HorizontalAlign.End).constraintSize({ maxWidth: '37%' })
      }.width('100%').onClick(() => this.ops.edit(s)).accessibilityGroup(true)
        .id((pending ? 'pendingSub' : 'listedSub') + s.id)
      if (pending) {
        Row({ space: 10 }) {
          Button('跳过本期').height(42).fontSize(14).backgroundColor(this.skin.field).fontColor(this.skin.muted)
            .borderRadius(14).layoutWeight(4).onClick(() => this.ops.pay(s, false)).id('skip' + s.id)
          Button('✓  我已付款').height(42).fontSize(14).fontColor(Color.White).backgroundColor(PURPLE)
            .borderRadius(14).layoutWeight(6).onClick(() => this.ops.pay(s, true)).id('paid' + s.id)
        }.width('100%')
      }
    }.width('100%').padding(15).backgroundColor(this.skin.card).borderRadius(21)
  }

  @Builder
  more(what: string, action: () => void) {
    Button('查看更多' + what).width('100%').height(44).backgroundColor(this.skin.card)
      .fontColor(this.skin.accent).fontSize(14).onClick(() => action())
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        this.top()
        this.hero()
        if (this.summary.pending.length > 0) {
          Heading({ title: '待付款', count: this.summary.pending.length, hint: '含未来 3 天' })
          ForEach(this.summary.pending.slice(0, this.pendingLimit), (s: Subscription) => {
            this.item(s, true)
          }, (s: Subscription) => 'due' + s.id + '_' + this.book.revision + '_' + this.today)
          if (this.pendingLimit < this.summary.pending.length) {
            this.more('待付款', () => this.pendingLimit += 12)
          }
        }
        if (this.summary.active.length > 0) {
          Heading({ title: '全部订阅', count: this.summary.active.length, hint: label(SORTS, this.book.data.settings.sort) + '排序' })
          Row({ space: 8 }) {
            ForEach(FILTERS, (option: Choice) => {
              Button(option.label).height(36).fontSize(14)
                .backgroundColor(this.filtering === option.code ? PURPLE : this.skin.card)
                .fontColor(this.filtering === option.code ? Color.White : this.skin.muted)
                .id('filter' + option.code).onClick(() => {
                  this.filtering = option.code;
                  this.listed = 30;
                })
            }, (option: Choice) => option.code)
          }.width('100%')
          ForEach(this.filtered().slice(0, this.listed), (s: Subscription) => {
            this.item(s, false)
          }, (s: Subscription) => 'sub' + s.id + '_' + this.book.revision + '_' + this.today)
          if (this.filtered().length === 0) {
            Empty({ title: '没有符合条件的订阅' })
          } else if (this.filtered().length > this.listed) {
            this.more('订阅', () => this.listed += 30)
          }
        } else {
          Empty({ title: this.summary.inactive.length ? '没有启用中的订阅' : '还没有订阅',
            detail: '从常用服务中选择，或自定义一项订阅。\n数据只保存在本机。', action: '添加订阅',
            onAction: () => this.ops.open('presets') })
          if (this.summary.inactive.length === 0) {
            Button('从 Android 备份导入').fontSize(14).fontColor(this.skin.accent)
              .backgroundColor(Color.Transparent).onClick(() => this.ops.service('import'))
          }
        }
        if (this.summary.inactive.length > 0) {
          Row() {
            Text('已停用  ' + this.summary.inactive.length).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.skin.muted)
            Blank()
            Image($r('app.media.ic_down')).width(18).height(18).colorFilter(iconTone(this.skin.muted))
              .rotate({ angle: this.reveal ? 180 : 0 })
          }.width('100%').height(46).onClick(() => this.reveal = !this.reveal).id('inactiveList')
          if (this.reveal) {
            ForEach(this.summary.inactive.slice(0, this.inactiveLimit), (s: Subscription) => {
              this.item(s, false)
            }, (s: Subscription) => 'off' + s.id + '_' + this.book.revision)
            if (this.summary.inactive.length > this.inactiveLimit) {
              this.more('已停用订阅', () => this.inactiveLimit += 20)
            }
          }
        }
      }.padding({ left: 16, right: 16, bottom: 22 }).width('100%')
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
  }
}
