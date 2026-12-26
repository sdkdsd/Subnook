import { Ledger, Subscription } from '../model/Types';
import { formatMoney, monthly, YEAR_DAYS } from '../model/Money';
import { monthTitle, utc } from '../model/Dates';
import { Report, Slice, MonthValue, report } from '../model/Reports';
import { Commands, Skin, Header, Avatar, Empty, Heading, LinkLine, PURPLE, price } from './Shared';

@Component
export struct StatsPage {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Consume @Watch('refresh') book: Ledger;
  @Consume @Watch('refresh') today: number;
  @State info: Report = new Report();
  @State inspect: number = 0;

  aboutToAppear(): void {
    this.refresh();
  }

  private refresh(): void {
    this.info = report(this.book, this.today);
    this.inspect = Math.max(0, this.info.months.findIndex((m: MonthValue) => m.value === this.info.peak));
  }

  private percent(amount: number): string {
    return this.info.monthly > 0 ? Math.round(amount * 100 / this.info.monthly) + '%' : '0%';
  }

  private portions(): number[] {
    const list = this.info.categories;
    const first = list.slice(0, 8).map((r: Slice) => r.value * 100 / this.info.monthly);
    if (list.length > 8) {
      first.push(Math.max(0, 100 - first.reduce((sum: number, next: number) => sum + next, 0)));
    }
    return first;
  }

  private colors(): string[] {
    const colors = this.info.categories.slice(0, 8).map((r: Slice) => r.color);
    if (this.info.categories.length > 8) {
      colors.push('#9A9FBA');
    }
    return colors;
  }

  @Builder
  amount(name: string, value: number, hero: boolean = false) {
    Column({ space: 5 }) {
      Text(name).fontSize(12).fontColor(hero ? '#DFDBFF' : this.skin.muted)
      Text(price(this.book, value)).fontWeight(FontWeight.Bold).fontColor(hero ? Color.White : this.skin.ink)
        .maxLines(1).maxFontSize(hero ? 15 : 18).minFontSize(11).textOverflow({ overflow: TextOverflow.Ellipsis })
    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
  }

  @Builder
  summary() {
    Column({ space: 7 }) {
      Text('每月平均支出').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#E3DFFF')
      Text(formatMoney(this.info.monthly, this.book.data.settings.displayCurrency))
        .fontWeight(FontWeight.Bold).fontColor(Color.White).maxFontSize(30).minFontSize(16)
        .maxLines(1).height(39).textOverflow({ overflow: TextOverflow.Ellipsis })
      Row({ space: 7 }) {
        this.amount('每周', this.info.weekly, true)
        this.amount('每年', this.info.annual, true)
        this.amount('每天', this.info.annual / YEAR_DAYS, true)
      }.width('100%').margin({ top: 8 })
    }.width('100%').alignItems(HorizontalAlign.Start).padding(18).borderRadius(22)
      .linearGradient({ angle: 130, colors: [['#4737CE', 0], ['#9236EA', 1]] })
  }

  @Builder
  ring() {
    Row({ space: 18 }) {
      Stack() {
        DataPanel({ values: this.portions(), max: 100, type: DataPanelType.Circle })
          .width(119).height(119).strokeWidth(16).valueColors(this.colors()).closeEffect(true)
          .trackBackgroundColor(this.skin.field)
        Column({ space: 2 }) {
          Text(this.info.categories.length.toString()).fontSize(24).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
          Text('个分类').fontSize(12).fontColor(this.skin.muted)
        }
      }
      Column({ space: 5 }) {
        Text('花费最多').fontSize(12).fontColor(this.skin.muted)
        Text(this.info.categories[0].name).fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
        Text('每月 ' + price(this.book, this.info.categories[0].value)).fontSize(13).fontColor(this.skin.muted)
        Text('占 ' + this.percent(this.info.categories[0].value)).fontSize(21).fontWeight(FontWeight.Bold)
          .fontColor(this.skin.accent)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
    }.width('100%').padding({ bottom: 8 })
    if (this.info.categories.length > 8) {
      Text('环图中的灰色部分合并显示第 9 个及以后的分类。').fontSize(12).fontColor(this.skin.muted)
    }
  }

  @Builder
  breakdown(title: string, slices: Slice[], kind: string) {
    Heading({ title: title, hint: '按月均支出' })
    Column({ space: 13 }) {
      if (kind === 'categories' && this.info.monthly > 0 && this.info.categories.length > 0) {
        this.ring()
      }
      ForEach(slices, (part: Slice) => {
        Row({ space: 8 }) {
          Row().width(10).height(10).borderRadius(5).backgroundColor(part.color)
          Column({ space: 3 }) {
            Text((kind === 'currency' ? part.key : part.name) + ' · ' + part.count + ' 项')
              .fontSize(14).fontColor(this.skin.ink).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (kind === 'currency') {
              Text('原币 ' + formatMoney(part.original, part.key)).fontSize(12).fontColor(this.skin.muted)
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text(this.percent(part.value)).fontSize(12).fontColor(this.skin.muted)
          Text(price(this.book, part.value)).maxFontSize(14).minFontSize(10).maxLines(1).width('34%')
            .textAlign(TextAlign.End).fontWeight(FontWeight.Medium).fontColor(this.skin.ink)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%')
      }, (part: Slice) => kind + part.key + '_' + this.book.revision + '_' + this.today)
    }.padding(16).width('100%').borderRadius(21).backgroundColor(this.skin.card)
  }

  @Builder
  forecast() {
    Heading({ title: '未来 12 个月实际待付' })
    Column({ space: 10 }) {
      Text(price(this.book, this.info.future)).fontSize(23).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
      if (this.info.months.length > this.inspect) {
        Text(monthTitle(this.info.months[this.inspect].first) + '  ·  ' + this.info.months[this.inspect].count +
          ' 笔  ·  ' + price(this.book, this.info.months[this.inspect].value))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.skin.accent)
      }
      Row({ space: 4 }) {
        ForEach(this.info.months, (m: MonthValue, index: number) => {
          Column({ space: 6 }) {
            Blank()
            Row().width('83%').height(this.info.peak > 0 ? Math.max(3, 105 * m.value / this.info.peak) : 3)
              .backgroundColor(this.inspect === index ? PURPLE : this.skin.dark ? '#6559A4' : '#C9C1FF')
              .borderRadius(5)
            Text((utc(m.first).getUTCMonth() + 1).toString()).fontSize(11)
              .fontColor(this.inspect === index ? this.skin.accent : this.skin.muted)
          }.height(134).layoutWeight(1).onClick(() => this.inspect = index)
            .accessibilityText(monthTitle(m.first) + '待付' + price(this.book, m.value))
        }, (m: MonthValue) => m.first + '_' + this.book.revision + '_' + this.today)
      }.width('100%').height(134).alignItems(VerticalAlign.Bottom)
      Text('本月从今天起算，按各项账单的实际日期统计。点选柱子查看当月金额。')
        .fontSize(12).lineHeight(18).fontColor(this.skin.muted)
    }.padding(16).width('100%').backgroundColor(this.skin.card).borderRadius(21)
      .alignItems(HorizontalAlign.Start)
  }

  @Builder
  ranking() {
    Heading({ title: '月均支出排行', hint: '前 10 项' })
    Column({ space: 12 }) {
      ForEach(this.info.ranking, (s: Subscription, i: number) => {
        Row({ space: 9 }) {
          Text((i + 1).toString()).fontSize(13).fontColor(this.skin.muted).width(17)
          Avatar({ sub: s, edge: 33 })
          Text(s.name).fontSize(14).fontColor(this.skin.ink).maxLines(1).layoutWeight(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(price(this.book, monthly(s, this.book))).maxFontSize(15).minFontSize(11)
            .maxLines(1).fontWeight(FontWeight.Medium).fontColor(this.skin.ink)
            .constraintSize({ maxWidth: '40%' }).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.width('100%').onClick(() => this.ops.edit(s)).accessibilityGroup(true)
      }, (s: Subscription, i: number) => s.id + '_' + i + '_' + this.book.revision)
    }.width('100%').backgroundColor(this.skin.card).padding(16).borderRadius(21)
  }

  build() {
    Column() {
      Header({ title: '支出统计' })
      Scroll() {
        Column({ space: 12 }) {
          this.summary()
          if (this.info.ranking.length > 0) {
            this.breakdown('按分类', this.info.categories, 'categories')
            this.forecast()
            this.ranking()
            this.breakdown('按付款方式', this.info.methods, 'methods')
            this.breakdown('按续费方式', this.info.renewals, 'renewals')
            this.breakdown('按币种', this.info.currencies, 'currency')
          } else {
            Empty({ title: '暂无启用中的订阅', detail: '启用订阅后即可查看支出分布和未来 12 个月的账单。' })
          }
          Heading({ title: '实付支出', hint: '按历史账单日统计' })
          Column({ space: 12 }) {
            Row({ space: 12 }) {
              this.amount('今年实付', this.info.paidYear)
              this.amount('累计实付', this.info.paidAll)
            }.width('100%')
            Divider().color(this.skin.line)
            LinkLine({ name: '查看付款记录', message: this.book.data.payments.length + ' 笔',
              tap: () => this.ops.open('history') })
          }.padding(16).width('100%').backgroundColor(this.skin.card).borderRadius(21)
          Text('跨币种金额按当前参考汇率折算。实际扣款以支付渠道为准。').fontColor(this.skin.muted)
            .fontSize(12).lineHeight(18).width('100%').padding({ left: 4, right: 4 })
        }.padding({ left: 16, right: 16, bottom: 23 }).width('100%')
      }.layoutWeight(1).width('100%').scrollBar(BarState.Off).align(Alignment.Top)
    }.height('100%').width('100%')
  }
}
