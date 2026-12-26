import { iconTone } from './Shared';
import { Ledger, label } from '../model/Types';
import { METHODS } from '../model/Catalog';
import { iso, shortDay, monthStart, monthTitle, utc, weekday, WEEKDAYS, MIN_DAY, MAX_DAY } from '../model/Dates';
import { formatMoney } from '../model/Money';
import { calendar, BillEvent, DayCell, MonthGrid } from '../model/Reports';
import { Avatar, Skin, Commands, Empty, PURPLE, price } from './Shared';

@Component
export struct CalendarPage {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Consume @Watch('refresh') book: Ledger;
  @Consume @Watch('refresh') today: number;
  @Consume selectedDay: number;
  @Consume showingDay: boolean;
  @State month: MonthGrid = new MonthGrid();
  @State limit: number = 24;

  aboutToAppear(): void {
    this.refresh();
  }

  private refresh(): void {
    this.month = calendar(this.book, this.selectedDay, this.today);
    this.limit = 24;
  }

  private choose(day: number, focused: boolean = true): void {
    if (day < MIN_DAY || day > MAX_DAY) {
      return;
    }
    const update = monthStart(day) !== monthStart(this.selectedDay);
    this.selectedDay = day;
    this.showingDay = focused;
    this.limit = 24;
    if (update) {
      this.refresh();
    }
  }

  private moveMonth(offset: number): void {
    this.choose(monthStart(this.selectedDay, offset), false);
  }

  private entries(): BillEvent[] {
    if (this.showingDay) {
      return this.month.events.filter((event: BillEvent) => event.day === this.selectedDay);
    }
    return this.month.events;
  }

  private status(event: BillEvent): string {
    return event.kind === 'PAID' ? '已付款' : event.kind === 'OVERDUE' ? '逾期未确认' :
      event.sub.autoRenew ? '自动扣款' : '手动付款';
  }

  private highlighted(day: number): boolean {
    return this.showingDay && this.selectedDay === day;
  }

  @Builder
  day(cell: DayCell) {
    Column({ space: 3 }) {
      Text(utc(cell.day).getUTCDate().toString()).fontSize(14)
        .fontColor(this.highlighted(cell.day) ? Color.White : !cell.inside ? this.skin.line :
          cell.day === this.today ? this.skin.accent : cell.day < this.today ? this.skin.muted : this.skin.ink)
        .fontWeight(this.highlighted(cell.day) || cell.day === this.today ? FontWeight.Bold : FontWeight.Normal)
      if (cell.events.length > 0) {
        Row({ space: 1 }) {
          Avatar({ sub: cell.events[0].sub, edge: 17 })
          if (cell.events.length > 1) {
            Text(cell.events.length > 9 ? '9+' : '+' + (cell.events.length - 1)).fontSize(10)
              .fontColor(this.highlighted(cell.day) ? Color.White : this.skin.muted).maxFontScale(1)
          }
        }
      }
    }.layoutWeight(1).height(51).padding({ top: 5 })
      .backgroundColor(this.highlighted(cell.day) ? PURPLE : cell.events.length ? this.skin.field : Color.Transparent)
      .border({ width: cell.day === this.today ? 1.5 : 0, color: this.skin.accent, radius: 13 })
      .accessibilityText(iso(cell.day) + '，' + cell.events.length + ' 笔账单')
      .onClick(() => this.choose(cell.day, !this.highlighted(cell.day)))
  }

  @Builder
  monthAction(icon: Resource, desc: string, direction: number) {
    Button({ type: ButtonType.Circle }) {
      Image(icon).width(16).height(16).colorFilter(iconTone(this.skin.ink)).draggable(false)
    }.width(37).height(37).backgroundColor(this.skin.field).accessibilityText(desc)
      .onClick(() => this.moveMonth(direction))
  }

  @Builder
  panel() {
    Column({ space: 5 }) {
      Row({ space: 8 }) {
        Text(monthTitle(this.selectedDay)).layoutWeight(1).fontSize(21).fontWeight(FontWeight.Bold)
          .fontColor(this.skin.ink)
        this.monthAction($r('app.media.ic_left'), '上个月', -1)
        this.monthAction($r('app.media.ic_more'), '下个月', 1)
      }.width('100%').padding({ left: 4, right: 4 })
      Text('合计 ' + price(this.book, this.month.total) + '  ·  已付 ' + price(this.book, this.month.paid) +
        '  ·  待付 ' + price(this.book, this.month.upcoming)).fontSize(12).fontColor(this.skin.muted)
        .width('100%').padding({ left: 4, right: 4, bottom: 5 })
      Row({ space: 3 }) {
        ForEach(WEEKDAYS, (name: string, index: number) => {
          Text(name).layoutWeight(1).fontSize(13).fontColor(index < 5 ? this.skin.muted : this.skin.accent)
            .textAlign(TextAlign.Center)
        }, (name: string) => name)
      }.width('100%').height(23)
      ForEach([0, 1, 2, 3, 4, 5].slice(0, this.month.cells.length / 7), (row: number) => {
        Row({ space: 3 }) {
          ForEach(this.month.cells.slice(row * 7, row * 7 + 7), (cell: DayCell) => {
            this.day(cell)
          }, (cell: DayCell) => cell.day + '_' + this.book.revision + '_' + this.today)
        }.width('100%')
      }, (row: number) => row + '_' + monthStart(this.selectedDay) + '_' + this.book.revision + '_' + this.today)
    }.width('100%').padding(14).backgroundColor(this.skin.card).borderRadius(23)
      .gesture(PanGesture({ direction: PanDirection.Horizontal, distance: 16 })
        .onActionEnd((e: GestureEvent) => {
          if (Math.abs(e.offsetX) > 35) {
            this.moveMonth(e.offsetX < 0 ? 1 : -1);
          }
        }))
  }

  @Builder
  eventRow(event: BillEvent) {
    Row({ space: 11 }) {
      Avatar({ sub: event.sub, edge: 43 })
      Column({ space: 5 }) {
        Text(event.sub.name).fontSize(16).fontColor(this.skin.ink).fontWeight(FontWeight.Medium)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text((this.showingDay ? label(METHODS, event.sub.payMethod) : shortDay(event.day)) + ' · ' + this.status(event))
          .fontSize(12).fontColor(event.kind === 'PAID' ? this.skin.ok : event.kind === 'OVERDUE' ?
            this.skin.danger : this.skin.accent)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text(formatMoney(event.amount, event.currency)).maxFontSize(15).minFontSize(10).fontWeight(FontWeight.Bold)
        .fontColor(this.skin.ink).maxLines(1).constraintSize({ maxWidth: '37%' })
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }.width('100%').padding(14).backgroundColor(this.skin.card).borderRadius(19)
      .onClick(() => this.ops.edit(event.sub)).accessibilityGroup(true)
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Column({ space: 4 }) {
            Text(this.month.events.length + ' 笔账单').fontSize(14).fontColor(this.skin.muted)
            Text('账单日历').fontSize(27).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
          }.alignItems(HorizontalAlign.Start)
          Blank()
          Button('今天').height(40).fontSize(14).fontColor(this.skin.accent).backgroundColor(this.skin.card)
            .onClick(() => this.choose(this.today)).id('goToday')
        }.width('100%').padding({ left: 4, top: 15, bottom: 4 })
        this.panel()
        Row() {
          Text(this.showingDay ? shortDay(this.selectedDay) + '  星期' + WEEKDAYS[weekday(this.selectedDay)] :
            '当月账单').fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
          Blank()
          if (this.showingDay) {
            Button('查看整月').height(36).fontSize(14).fontColor(this.skin.accent).backgroundColor(this.skin.card)
              .onClick(() => this.choose(this.selectedDay, false))
          }
        }.width('100%').padding({ left: 4, top: 4 })
        ForEach(this.entries().slice(0, this.limit), (event: BillEvent) => {
          this.eventRow(event)
        }, (event: BillEvent, i: number) => i + '_' + event.sub.id + '_' + event.day + '_' +
          this.book.revision + '_' + this.showingDay + '_' + this.today)
        if (!this.entries().length) {
          Empty({ title: this.showingDay ? '当天没有账单' : '这个月没有账单' })
        } else if (this.limit < this.entries().length) {
          Button('查看更多账单').width('100%').backgroundColor(this.skin.card).fontColor(this.skin.accent)
            .onClick(() => this.limit += 24)
        }
      }.width('100%').padding({ left: 16, right: 16, bottom: 18 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
  }
}
