import { iconTone } from './Shared';
import { Ledger, Payment, Subscription } from '../model/Types';
import { findSub, history } from '../model/Billing';
import { formatMoney } from '../model/Money';
import { iso, localDay } from '../model/Dates';
import { Skin, Commands, Avatar, Header, Empty, Heading } from './Shared';

@Component
export struct PaymentRows {
  @Consume @Watch('refresh') book: Ledger;
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Prop subId: number = 0;
  @State records: Payment[] = [];
  @State limit: number = 6;

  private refresh(): void {
    this.records = history(this.book, this.subId);
  }

  aboutToAppear(): void {
    this.limit = this.subId > 0 ? 6 : 24;
    this.refresh();
  }

  @Builder
  row(p: Payment, sub: Subscription) {
    Row({ space: 9 }) {
      if (this.subId === 0) {
        Avatar({ sub: sub, edge: 34 })
      }
      Column({ space: 4 }) {
        if (this.subId === 0) {
          Text(sub.name).fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(iso(p.billingDay) + (p.auto ? ' · 自动' : ' · 手动')).fontSize(13).fontColor(this.skin.ink)
        Text(iso(localDay(new Date(p.recordedAt))) + ' 记账').fontSize(11).fontColor(this.skin.muted)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text(formatMoney(p.amount, p.currency)).fontWeight(FontWeight.Medium).maxLines(1).maxFontSize(15)
        .minFontSize(10).fontColor(this.skin.ink).constraintSize({ maxWidth: '35%' })
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_delete')).width(17).height(17).colorFilter(iconTone(this.skin.muted))
      }.backgroundColor(this.skin.field).width(37).height(37)
        .accessibilityText('删除 ' + sub.name + ' ' + iso(p.billingDay) + ' 的付款记录').onClick(() => this.ops.removeRecord(p))
    }.padding({ left: 12, right: 12, top: 13, bottom: 13 }).backgroundColor(this.skin.card)
      .width('100%').borderRadius(17)
  }

  build() {
    Column({ space: 9 }) {
      Heading({ title: '付款记录', count: this.records.length, hint: '按账单日倒序' })
      if (this.records.length === 0) {
        Empty({ title: '暂无付款记录', detail: '确认付款或自动续费记账后会显示在这里。' })
      }
      ForEach(this.records.slice(0, this.limit), (p: Payment) => {
        this.row(p, findSub(this.book, p.subscriptionId))
      }, (p: Payment) => p.id + '_' + this.book.revision)
      if (this.records.length > this.limit) {
        Button('查看更多记录').width('100%').backgroundColor(this.skin.card).fontColor(this.skin.accent)
          .onClick(() => this.limit += 30)
      }
    }.width('100%')
  }
}

@Component
export struct HistoryPage {
  build() {
    Column() {
      Header({ title: '历史明细' })
      Scroll() {
        Column() {
          PaymentRows()
        }.width('100%').padding({ left: 16, right: 16, bottom: 24 })
      }.width('100%').layoutWeight(1).scrollBar(BarState.Off).align(Alignment.Top)
    }.height('100%').width('100%')
  }
}
