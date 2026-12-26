import { Ledger } from '../model/Types';
import { widgetData, WidgetData } from '../model/Widget';
import { openCardManager } from '../services/Widgets';
import { Commands, Skin, Header, Heading, PURPLE } from './Shared';

// The in-app preview and the desktop extension consume the same bounded data.
@Component
export struct CardsPage {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Consume @Watch('update') book: Ledger;
  @Consume @Watch('update') today: number;
  @State large: boolean = false;
  @State card: WidgetData = new WidgetData();
  @State manual: boolean = false;

  private update(): void {
    this.card = widgetData(this.book, this.today, this.large);
  }

  aboutToAppear(): void {
    this.update();
  }

  private choose(large: boolean): void {
    this.large = large;
    this.update();
  }

  @Builder
  sizeButton(large: boolean, caption: string) {
    Button(caption).height(42).layoutWeight(1).fontSize(15)
      .backgroundColor(this.large === large ? PURPLE : this.skin.card)
      .fontColor(this.large === large ? Color.White : this.skin.ink)
      .id(large ? 'largeCard' : 'smallCard').onClick(() => this.choose(large))
  }

  @Builder
  sample() {
    Column({ space: 7 }) {
      Row() {
        Text('Subnook').fontColor(Color.White).fontSize(16).fontWeight(FontWeight.Bold)
        Blank()
        Text(this.card.caption).fontColor('#EFEBFF').fontSize(12).maxLines(1)
      }.width('100%')
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('每月平均支出').fontColor('#E2DCFF').fontSize(12)
          Text(this.card.monthly).fontColor(Color.White).fontSize(20).fontWeight(FontWeight.Bold)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Column({ space: 2 }) {
          Text('未来 30 天').fontColor('#E2DCFF').fontSize(12)
          Text(this.card.next30).fontColor(Color.White).fontSize(18).fontWeight(FontWeight.Bold)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').margin({ bottom: 3 })
      if (this.card.names.length === 0) {
        Text(this.card.emptyText + '  ›').fontColor(Color.White).fontSize(15).width('100%').height(42)
          .textAlign(TextAlign.Center).backgroundColor('#32FFFFFF').borderRadius(12)
      } else {
        ForEach(this.card.names, (name: string, i: number) => {
          Row({ space: 7 }) {
            if (this.card.images[i]) {
              Image($rawfile(this.card.images[i])).width(27).height(27).borderRadius(8).draggable(false)
            } else {
              Text(this.card.letters[i]).width(27).height(27).borderRadius(8).fontColor(Color.White).fontSize(14)
                .backgroundColor(this.card.colors[i]).textAlign(TextAlign.Center)
            }
            Column({ space: 1 }) {
              Text(name).fontColor(Color.White).fontSize(13).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.card.dates[i]).fontSize(10).fontColor(this.card.dueColors[i])
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Text(this.card.amounts[i]).fontSize(12).fontColor(Color.White).maxLines(1)
              .constraintSize({ maxWidth: '35%' }).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.card.paymentRoutes[i]) {
              Text('已付').fontSize(12).fontColor('#4C38C4').width(42).height(26)
                .textAlign(TextAlign.Center).backgroundColor(Color.White).borderRadius(10)
            }
          }.width('100%').height(40).borderRadius(11).backgroundColor('#30FFFFFF').padding({ left: 8, right: 8 })
        }, (name: string, i: number) => this.card.routes[i] + '_' + this.book.revision + '_' + this.today)
      }
    }.width('100%').padding(15).borderRadius(23).constraintSize({ minHeight: this.large ? 332 : 155 })
      .justifyContent(FlexAlign.Center).linearGradient({ angle: 133, colors: [['#4333C0', 0], ['#8137DF', 1]] })
  }

  build() {
    Column() {
      Header({ title: '桌面卡片' })
      Scroll() {
        Column({ space: 14 }) {
          Row({ space: 10 }) {
            this.sizeButton(false, '小卡片  2 × 4')
            this.sizeButton(true, '大卡片  4 × 4')
          }.width('100%')
          Heading({ title: '卡片预览', hint: this.large ? '最多 5 项' : '最近 1 项' })
          this.sample()
          Text('卡片会显示订阅名称、到期日和金额。点击「已付」会打开应用，请核对账单后再确认。')
            .fontSize(14).lineHeight(21).fontColor(this.skin.muted).width('100%')
          Button('打开系统卡片管理').height(47).width('100%').fontSize(16).fontColor(Color.White)
            .backgroundColor(PURPLE).id('manageCards')
            .onClick(() => this.manual = !openCardManager(this.large))
          if (this.manual) {
            Text('系统未打开卡片管理，可以从桌面手动添加。').fontSize(14).fontColor(this.skin.warn).width('100%')
          }
          Text('也可长按桌面的 Subnook 图标，查看服务卡片，选择尺寸后添加。可用入口以手机系统为准。')
            .fontSize(14).lineHeight(21).fontColor(this.skin.muted).width('100%')
        }.width('100%').padding({ left: 16, right: 16, top: 6, bottom: 20 })
      }.width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Off)
    }.width('100%').height('100%')
  }
}
