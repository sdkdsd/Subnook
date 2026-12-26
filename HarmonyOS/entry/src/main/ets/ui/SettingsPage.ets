import { Ledger, PERIODS, SORTS, THEMES } from '../model/Types';
import { CURRENCIES } from '../model/Catalog';
import { pad2 } from '../model/Dates';
import { Skin, Commands, Header, Heading, Pick, SwitchLine, LinkLine, rateStatus, confirmDialog } from './Shared';

@Component
export struct SettingsPage {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Consume book: Ledger;
  @Consume permitted: boolean;
  @Consume scheduled: boolean;
  @Consume fetching: boolean;

  private setTime(): void {
    const selected = new Date();
    selected.setHours(this.book.data.settings.notifyHour, this.book.data.settings.notifyMinute, 0, 0);
    this.getUIContext().showTimePickerDialog({
      selected: selected, useMilitaryTime: true,
      onAccept: (time: TimePickerResult) => {
        this.ops.change((b: Ledger) => {
          b.data.settings.notifyHour = time.hour;
          b.data.settings.notifyMinute = time.minute;
        });
      }
    });
  }

  private refreshRates(): void {
    if (this.fetching) {
      return;
    }
    if (!this.book.online) {
      confirmDialog(this.getUIContext(), '联网刷新一次？',
        '仅向 open.er-api.com 请求美元基准汇率，不发送账单。自动更新仍保持关闭。', '刷新',
        () => this.ops.service('refresh'));
    } else {
      this.ops.service('refresh');
    }
  }

  @Builder
  hint(text: string) {
    Text(text).fontSize(12).fontColor(this.skin.muted).lineHeight(19).width('100%')
  }

  @Builder
  preferences() {
    Heading({ title: '显示' })
    Column({ space: 10 }) {
      Row() {
        Text('显示币种').fontSize(16).fontColor(this.skin.ink)
        Blank()
        Pick({ selected: this.book.data.settings.displayCurrency, list: CURRENCIES, compact: true, name: '显示币种',
          choose: (code: string) => this.ops.change((b: Ledger) => b.data.settings.displayCurrency = code) })
      }.width('100%')
      Row() {
        Text('首页均摊周期').fontSize(16).fontColor(this.skin.ink)
        Blank()
        Pick({ selected: this.book.data.settings.period, list: PERIODS, name: '首页均摊周期',
          choose: (code: string) => this.ops.change((b: Ledger) => b.data.settings.period = code) })
      }.width('100%')
      Row() {
        Text('订阅排序').fontSize(16).fontColor(this.skin.ink)
        Blank()
        Pick({ selected: this.book.data.settings.sort, list: SORTS, name: '订阅排序',
          choose: (code: string) => this.ops.change((b: Ledger) => b.data.settings.sort = code) })
      }.width('100%')
      Row() {
        Text('主题').fontSize(16).fontColor(this.skin.ink)
        Blank()
        Pick({ selected: this.book.data.settings.theme, list: THEMES, name: '应用主题',
          choose: (code: string) => this.ops.change((b: Ledger) => b.data.settings.theme = code) })
      }.width('100%')
    }.padding(16).width('100%').backgroundColor(this.skin.card).borderRadius(21)
  }

  @Builder
  notifications() {
    Heading({ title: '续费提醒' })
    Column({ space: 5 }) {
      LinkLine({ name: '系统通知',
        message: this.permitted ? '已开启 · 关闭' : this.book.notifications ? '重新授权' : '点击开启',
        tap: () => this.ops.service(this.permitted ? 'silent' : 'notify') })
      Divider().color(this.skin.line)
      LinkLine({ name: '提醒时间', message: pad2(this.book.data.settings.notifyHour) + ':' +
        pad2(this.book.data.settings.notifyMinute), tap: () => this.setTime() })
      if (this.book.notifications && !this.permitted) {
        this.hint('系统通知权限未开放。请在系统设置中允许 Subnook 发送通知。')
        LinkLine({ name: '关闭账单提醒', tap: () => this.ops.service('silent') })
      } else if (this.permitted && !this.scheduled) {
        this.hint('后台任务未注册成功。打开应用时仍会检查账单，可尝试重新开启通知。')
      }
      this.hint('到达设定时间后检查当日提醒。后台调度可能延后，打开应用也会补查。重要账单可在编辑页单独添加到系统日历。')
    }.padding({ left: 16, right: 16, top: 6, bottom: 15 }).width('100%')
      .backgroundColor(this.skin.card).borderRadius(21)
  }

  @Builder
  exchange() {
    Heading({ title: '汇率', hint: rateStatus(this.book) })
    Column({ space: 6 }) {
      SwitchLine({ name: '联网自动更新', value: this.book.online, note: '约每 24 小时检查一次汇率。',
        change: (next: boolean) => this.ops.service(next ? 'online' : 'offline') })
      Divider().color(this.skin.line)
      LinkLine({ name: this.fetching ? '更新中…' : '立即刷新汇率', message: '30 种币种', tap: () => this.refreshRates() })
      this.hint('汇率由 ExchangeRate-API 提供。仅请求 open.er-api.com 的公开美元基准汇率，不上传订阅。离线时使用缓存或内置参考值。')
    }.padding(16).width('100%').backgroundColor(this.skin.card).borderRadius(21)
  }

  @Builder
  dataTools() {
    Heading({ title: '本机数据' })
    Column({ space: 4 }) {
      LinkLine({ name: '导出 JSON 备份', message: this.book.data.subscriptions.length + ' 项订阅',
        tap: () => this.ops.service('export') })
      Divider().color(this.skin.line)
      LinkLine({ name: '导入备份', message: '兼容 Android v1', tap: () => this.ops.service('import') })
      this.hint('备份含订阅、设置、付款和自定义图标，采用明文 JSON。请妥善保存。导入会覆盖当前账本，建议先导出。')
      Divider().color(this.skin.line).margin({ top: 7 })
      LinkLine({ name: '付款记录', message: this.book.data.payments.length + ' 笔', tap: () => this.ops.open('history') })
    }.padding({ left: 16, right: 16, top: 6, bottom: 7 }).width('100%')
      .backgroundColor(this.skin.card).borderRadius(21)
    Column() {
      LinkLine({ name: '桌面卡片', message: '预览与添加', tap: () => this.ops.open('cards') })
      Divider().color(this.skin.line)
      LinkLine({ name: '关于 Subnook', message: '1.1.0 · 鸿蒙版', tap: () => this.ops.open('about') })
    }.padding({ left: 16, right: 16, top: 6, bottom: 6 }).width('100%')
      .backgroundColor(this.skin.card).borderRadius(21)
  }

  build() {
    Scroll() {
      Column({ space: 11 }) {
        Text('设置').fontWeight(FontWeight.Bold).fontSize(27).fontColor(this.skin.ink)
          .padding({ left: 4, top: 18 }).width('100%')
        this.preferences()
        this.notifications()
        this.exchange()
        this.dataTools()
      }.width('100%').padding({ left: 16, right: 16, bottom: 24 })
    }.width('100%').height('100%').scrollBar(BarState.Off).align(Alignment.Top)
  }
}

@Component
export struct AboutPage {
  @Consume skin: Skin;
  @Builder
  detail(body: string) {
    Text(body).fontSize(14).lineHeight(22).fontColor(this.skin.muted).width('100%').copyOption(CopyOptions.InApp)
  }

  build() {
    Column() {
      Header({ title: '关于 Subnook' })
      Scroll() {
        Column({ space: 12 }) {
          Image($r('app.media.app_icon')).width(80).height(80).borderRadius(22).draggable(false)
          Text('Subnook').fontSize(24).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
          Text('鸿蒙原生版 1.1.0').fontSize(14).fontColor(this.skin.muted)
          Column({ space: 12 }) {
            this.detail('原作 Subnook contributors · capllen\n移植基线 github.com/sdkdsd/Subnook\n提交 4e2255b8ed3f6addf7450823c299f425395a6e03')
            this.detail('账本保存在本机应用目录，无需登录。只有主动开启或点击汇率更新才会请求网络。添加日历事件和导出备份均由你选择并确认。')
            this.detail('该应用只记录账单，不购买、退订或扣款。参考价格与汇率可能与实际支付不同。桌面卡片和通知会显示订阅名称及金额。')
            this.detail('预设中的名称和图标归各自权利人所有，仅用于帮助识别订阅。本项目与相关服务商没有关联。')
            this.detail('内置设计图案采用 Google Material Icons Rounded，依 Apache License 2.0 分发。\nhttps://github.com/google/material-design-icons\nhttps://www.apache.org/licenses/LICENSE-2.0')
            this.detail('汇率数据由 ExchangeRate-API 提供。\nhttps://www.exchangerate-api.com/')
          }.padding(17).backgroundColor(this.skin.card).borderRadius(21)
          Heading({ title: '开源许可' })
          Text($r('app.string.mit_license')).fontSize(13).lineHeight(21).fontColor(this.skin.muted).width('100%')
            .copyOption(CopyOptions.InApp).padding(16).backgroundColor(this.skin.card).borderRadius(21)
        }.padding({ left: 16, right: 16, top: 8, bottom: 24 }).width('100%')
      }.layoutWeight(1).width('100%').scrollBar(BarState.Off).align(Alignment.Top)
    }.width('100%').height('100%')
  }
}
