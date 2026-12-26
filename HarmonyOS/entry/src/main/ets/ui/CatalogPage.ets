import { Choice, Ledger, Preset, label } from '../model/Types';
import { CATEGORIES } from '../model/Catalog';
import { draft, cycleText, presetSearch } from '../model/Billing';
import { formatMoney } from '../model/Money';
import { Skin, Commands, Avatar, Header, Empty, Arrow, PURPLE } from './Shared';

@Component
export struct CatalogPage {
  @Consume book: Ledger;
  @Consume ops: Commands;
  @Consume skin: Skin;
  @Consume today: number;
  @State query: string = '';
  @State category: string = '';
  @State limit: number = 24;
  private scroller: Scroller = new Scroller();
  private groups: Choice[] = [new Choice('', '全部')].concat(CATEGORIES);

  private resetList(): void {
    this.limit = 24;
    this.scroller.scrollEdge(Edge.Top);
  }

  private items(): Preset[] {
    return presetSearch(this.query, this.category);
  }

  @Builder
  preset(p: Preset) {
    Row({ space: 12 }) {
      Avatar({ sub: draft(this.today, this.book.data.settings.displayCurrency, p) })
      Column({ space: 5 }) {
        Text(p.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.skin.ink)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(label(CATEGORIES, p.category) + '  ·  ' + cycleText(p.cycleCount, p.cycleUnit))
          .fontSize(12).fontColor(this.skin.muted)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Text(formatMoney(p.price, p.currency)).fontSize(15).fontColor(this.skin.ink).fontWeight(FontWeight.Medium)
      Arrow()
    }.padding(13).backgroundColor(this.skin.card).borderRadius(18).width('100%').id('preset_' + p.key)
      .onClick(() => this.ops.create(p)).accessibilityGroup(true)
  }

  build() {
    Column({ space: 10 }) {
      Header({ title: '添加订阅', button: '自定义', onButton: () => this.ops.create() })
      Column({ space: 12 }) {
        Search({ value: this.query, placeholder: '搜索服务名称或分类' }).height(45)
          .fontColor(this.skin.ink).backgroundColor(this.skin.card).id('searchPresets')
          .onChange((value: string) => {
            this.query = value;
            this.resetList();
          })
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.groups, (group: Choice) => {
              Button(group.label).height(36).fontSize(14)
                .backgroundColor(this.category === group.code ? PURPLE : this.skin.card)
                .fontColor(this.category === group.code ? Color.White : this.skin.muted)
                .onClick(() => {
                  this.category = group.code;
                  this.resetList();
                })
            }, (group: Choice) => 'cat_' + group.code)
          }
        }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
        Row() {
          Text(this.items().length + ' 项服务').fontSize(13).fontColor(this.skin.muted)
          Blank()
          Text('价格仅供参考，可在下一步修改').fontSize(12).fontColor(this.skin.muted)
        }.width('100%').padding({ left: 3, right: 3 })
      }.padding({ left: 16, right: 16 }).width('100%')
      List({ space: 9, scroller: this.scroller }) {
        if (this.items().length === 0) {
          ListItem() {
            Empty({ title: '没有匹配的服务', detail: '可换个关键词，或直接填写名称和价格。', action: '自定义订阅',
              onAction: () => this.ops.create() })
          }
        }
        ForEach(this.items().slice(0, this.limit), (p: Preset) => {
          ListItem() {
            this.preset(p)
          }
        }, (p: Preset) => p.key)
        if (this.limit < this.items().length) {
          ListItem() {
            Button('加载更多').width('100%').fontSize(14).fontColor(this.skin.accent)
              .backgroundColor(this.skin.card).onClick(() => this.limit += 24)
          }
        }
      }.width('100%').layoutWeight(1).padding({ left: 16, right: 16 }).scrollBar(BarState.Off)
        .onReachEnd(() => {
          if (this.limit < this.items().length) {
            this.limit += 24;
          }
        })
    }.height('100%').width('100%')
  }
}
