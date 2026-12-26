const cardStorage = new LocalStorage();

@Entry(cardStorage)
@Component
struct BillingCard {
  @LocalStorageProp('monthly') monthly: string = '—';
  @LocalStorageProp('next30') next30: string = '—';
  @LocalStorageProp('caption') caption: string = '订阅账单';
  @LocalStorageProp('names') names: string[] = [];
  @LocalStorageProp('amounts') amounts: string[] = [];
  @LocalStorageProp('dates') dates: string[] = [];
  @LocalStorageProp('routes') routes: string[] = [];
  @LocalStorageProp('paymentRoutes') paymentRoutes: string[] = [];
  @LocalStorageProp('images') images: string[] = [];
  @LocalStorageProp('letters') letters: string[] = [];
  @LocalStorageProp('colors') colors: string[] = [];
  @LocalStorageProp('dueColors') dueColors: string[] = [];
  @LocalStorageProp('wide') wide: boolean = false;
  @LocalStorageProp('emptyText') emptyText: string = '打开 Subnook';
  @LocalStorageProp('emptyRoute') emptyRoute: string = 'home';

  build() {
    Column({ space: 5 }) {
      Row() {
        Text('Subnook').fontSize(15).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
        Blank()
        Text(this.caption).fontSize(12).fontColor('#F1EEFF').maxLines(1)
      }.width('100%').onClick(() => {
        postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { subnookRoute: 'home' } });
      })
      Row({ space: 12 }) {
        Column({ space: 1 }) {
          Text('每月平均支出').fontSize(11).fontColor('#E2DCFF')
          Text(this.monthly).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          .onClick(() => {
            postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { subnookRoute: 'stats' } });
          })
        Column({ space: 1 }) {
          Text('未来 30 天').fontSize(11).fontColor('#E2DCFF')
          Text(this.next30).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          .onClick(() => {
            postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { subnookRoute: 'calendar' } });
          })
      }.width('100%').margin({ top: this.wide ? 4 : 1, bottom: this.wide ? 4 : 2 })
      if (this.names.length === 0) {
        Text(this.emptyText + '  ›').fontColor('#FFFFFF').fontSize(14).textAlign(TextAlign.Center)
          .width('100%').height(35).backgroundColor('#32FFFFFF').borderRadius(12)
          .onClick(() => {
            postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { subnookRoute: this.emptyRoute } });
          })
      } else {
        ForEach(this.names, (name: string, i: number) => {
          Row({ space: 6 }) {
            Row({ space: 8 }) {
              if (this.images[i]) {
                Image($rawfile(this.images[i])).width(27).height(27).borderRadius(8).objectFit(ImageFit.Cover)
              } else {
                Text(this.letters[i]).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                  .width(27).height(27).backgroundColor(this.colors[i]).borderRadius(8).textAlign(TextAlign.Center)
              }
              Column({ space: 1 }) {
                Text(name).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.dates[i]).fontSize(10).fontColor(this.dueColors[i]).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text(this.amounts[i]).fontSize(12).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).constraintSize({ maxWidth: '36%' })
            }.layoutWeight(1).height('100%').onClick(() => {
              postCardAction(this, { action: 'router', abilityName: 'EntryAbility',
                params: { subnookRoute: this.routes[i] } });
            })
            if (this.paymentRoutes[i]) {
              Text('已付').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#4C38C4')
                .textAlign(TextAlign.Center).width(44).height(26).backgroundColor('#FFFFFF').borderRadius(10)
                .onClick(() => {
                  postCardAction(this, { action: 'router', abilityName: 'EntryAbility',
                    params: { subnookRoute: this.paymentRoutes[i] } });
                })
            }
          }.width('100%').height(39).borderRadius(11).backgroundColor('#30FFFFFF')
            .padding({ left: 8, right: 8 })
        }, (name: string, i: number) => name + '_' + i + '_' + this.routes[i])
      }
    }.width('100%').height('100%').padding({ top: 10, bottom: 10, left: 15, right: 15 })
      .justifyContent(FlexAlign.Center).linearGradient({ angle: 133, colors: [['#4333C0', 0], ['#8137DF', 1]] })
  }
}
