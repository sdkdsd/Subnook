import { errorText } from '../model/Errors';
import { iconTone } from './Shared';
import { Ledger, Choice, Subscription, Preset, PERIODS } from '../model/Types';
import { CATEGORIES, CURRENCIES, CYCLES, METHODS, PRESETS, DESIGNS } from '../model/Catalog';
import { WEEKDAYS, iso, pickerDate, localDay, weekday } from '../model/Dates';
import { converted, formatMoney, periodCost } from '../model/Money';
import { defaultAuto, payable } from '../model/Billing';
import { editCopy, prepareForm } from '../model/Editor';
import { selectPhoto } from '../services/Transfer';
import { Skin, Commands, Header, Heading, Pick, Arrow, Avatar, SwitchLine, LinkLine, PURPLE, SWATCHES,
  tint, designAsset, contrast, confirmDialog } from './Shared';
import { PaymentRows } from './Payments';

@Component
export struct EditorPage {
  @Consume skin: Skin;
  @Consume ops: Commands;
  @Consume today: number;
  @Consume book: Ledger;
  @Prop @Watch('loadDraft') initial: Subscription;
  @State @Watch('mark') form: Subscription = new Subscription();
  @State @Watch('mark') amountText: string = '';
  @State @Watch('mark') countText: string = '1';
  @State custom: string = '';
  @State iconOpen: boolean = false;
  @State designsOpen: boolean = false;
  @State readingPhoto: boolean = false;
  @State warning: string = '';
  private loaded: boolean = false;
  private mounted: boolean = false;

  aboutToAppear(): void {
    this.mounted = true;
    this.loadDraft();
  }

  private loadDraft(): void {
    this.loaded = false;
    this.warning = '';
    this.custom = '';
    this.iconOpen = false;
    this.designsOpen = false;
    this.form = editCopy(this.initial);
    this.amountText = this.form.id || this.form.presetKey ? this.form.amount.toString() : '';
    this.countText = this.form.cycleCount.toString();
    this.ops.dirty = false;
    this.loaded = true;
  }

  aboutToDisappear(): void {
    this.mounted = false;
  }

  private mark(): void {
    if (this.loaded) {
      this.ops.dirty = true;
      this.warning = '';
    }
  }

  private costText(period: string): string {
    try {
      const draft = prepareForm(this.form, this.amountText, this.countText, this.initial);
      const value = converted(periodCost(draft, period), draft.currency, this.book);
      return formatMoney(value, this.book.data.settings.displayCurrency, false);
    } catch {
      return '—';
    }
  }

  private settleFromEditor(paid: boolean): void {
    if (this.ops.dirty || this.readingPhoto) {
      this.ops.toast('请先保存修改，再处理本期账单');
      return;
    }
    this.ops.pay(this.initial, paid);
  }

  private chooseDay(): void {
    this.getUIContext().showDatePickerDialog({
      start: new Date(1900, 0, 1, 12), end: new Date(2100, 11, 31, 12),
      selected: pickerDate(this.form.nextBillingDay),
      onDateAccept: (date: Date) => this.form.nextBillingDay = localDay(date)
    });
  }

  private saveForm(): void {
    if (this.readingPhoto) {
      this.ops.toast('请等待图标处理完成');
      return;
    }
    try {
      const value = prepareForm(this.form, this.amountText, this.countText, this.initial);
      if (value.active && value.autoRenew && value.nextBillingDay < this.today) {
        confirmDialog(this.getUIContext(), '补记过往账单？',
          '将从 ' + iso(value.nextBillingDay) + ' 起按当前金额自动补记已过期的账单。今天的账单不会提前记账。',
          '保存并补记', () => this.ops.save(value, this.initial.nextBillingDay, this.custom));
      } else {
        this.ops.save(value, this.initial.nextBillingDay, this.custom);
      }
    } catch (e) {
      this.warning = errorText(e as Error, '输入内容不完整');
      this.ops.toast(this.warning);
    }
  }

  private async photo(): Promise<void> {
    if (this.readingPhoto) {
      return;
    }
    this.readingPhoto = true;
    try {
      const img = await selectPhoto();
      if (this.mounted && img) {
        this.setIcon('CUSTOM', 'custom_' + Date.now() + '.png');
        this.custom = img;
      }
    } catch (e) {
      this.ops.toast(errorText(e as Error, '未能读取所选图片'));
    } finally {
      if (this.mounted) {
        this.readingPhoto = false;
      }
    }
  }

  private setIcon(kind: string, key: string): void {
    this.custom = '';
    this.form.iconType = kind;
    this.form.iconValue = key;
    this.iconOpen = false;
    this.designsOpen = false;
  }

  private originalIcon(): void {
    const original = PRESETS.find((p: Preset) => p.key === this.form.presetKey);
    if (original) {
      this.form.color = original.color;
      this.setIcon(original.path ? 'PRESET' : 'MATERIAL', original.path ? original.key : original.material);
    }
  }

  @Builder
  iconAction(caption: string, handler: () => void) {
    Button(caption).height(38).fontSize(14).fontColor(this.skin.accent)
      .backgroundColor(this.skin.accentSoft).layoutWeight(1).onClick(() => handler())
  }

  @Builder
  icons() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Avatar({ sub: this.form, edge: 82, custom: this.custom })
      Stack() {
        Image($r('app.media.ic_edit')).width(16).height(16).colorFilter(iconTone('#FFFFFF'))
      }.width(29).height(29).borderRadius(16).backgroundColor(PURPLE).border({ width: 2, color: this.skin.page })
    }.margin({ top: 4, bottom: 3 }).onClick(() => this.iconOpen = !this.iconOpen)
      .accessibilityText('更换图标和颜色').id('iconChoice')
    if (this.iconOpen) {
      Column({ space: 12 }) {
        Row({ space: 6 }) {
          this.iconAction('文字', () => this.setIcon('TEXT', ''))
          this.iconAction('图案', () => this.designsOpen = !this.designsOpen)
          this.iconAction('相册', () => this.photo())
          if (this.form.presetKey) {
            this.iconAction('原图', () => this.originalIcon())
          }
        }.width('100%')
        if (this.designsOpen) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(DESIGNS, (key: string) => {
              Stack() {
                Image($rawfile(designAsset(key))).width(24).height(24)
                  .colorFilter(iconTone(this.skin.ink)).draggable(false)
              }.width('16.66%').height(42).accessibilityText(key).id('design' + key)
                .onClick(() => this.setIcon('MATERIAL', key))
            }, (key: string) => key)
          }.width('100%')
        }
        Row() {
          ForEach(SWATCHES, (swatch: number) => {
            Text(this.form.color === swatch ? '✓' : '').width(28).height(28).textAlign(TextAlign.Center)
              .fontColor(contrast(swatch)).backgroundColor(tint(swatch)).borderRadius(14)
              .accessibilityText('选用颜色 ' + tint(swatch)).onClick(() => this.form.color = swatch)
          }, (swatch: number) => swatch.toString())
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
        Text('颜色用于文字和图案。相册图片会居中裁剪为正方形。').fontSize(12).fontColor(this.skin.muted)
      }.width('100%').padding(14).backgroundColor(this.skin.card).borderRadius(18)
    }
  }

  @Builder
  billing() {
    Heading({ title: '金额与周期' })
    Column({ space: 12 }) {
      Row({ space: 10 }) {
        TextInput({ text: this.amountText, placeholder: '付款金额' }).layoutWeight(1).height(52)
          .type(InputType.NUMBER_DECIMAL).maxLength(24).fontSize(19).fontWeight(FontWeight.Medium)
          .fontColor(this.skin.ink).placeholderColor(this.skin.muted).backgroundColor(this.skin.field)
          .borderRadius(15).onChange((text: string) => this.amountText = text).accessibilityText('付款金额')
          .id('editAmount')
        Pick({ selected: this.form.currency, list: CURRENCIES, compact: true,
          name: '付款币种', choose: (code: string) => this.form.currency = code })
      }.width('100%')
      Row({ space: 9 }) {
        Text('每').fontSize(15).fontColor(this.skin.ink)
        TextInput({ text: this.countText }).width(57).height(44).type(InputType.Number).maxLength(3)
          .textAlign(TextAlign.Center).fontSize(16).fontColor(this.skin.ink).backgroundColor(this.skin.field)
          .borderRadius(13).padding(5).onChange((text: string) => this.countText = text)
          .accessibilityText('每隔几个周期').id('editInterval')
        Row() {
          ForEach(CYCLES, (unit: Choice) => {
            Text(unit.label).layoutWeight(1).height(36).fontSize(15).borderRadius(10).textAlign(TextAlign.Center)
              .backgroundColor(this.form.cycleUnit === unit.code ? this.skin.card : Color.Transparent)
              .fontColor(this.form.cycleUnit === unit.code ? this.skin.accent : this.skin.muted)
              .onClick(() => this.form.cycleUnit = unit.code).id('cycle' + unit.code)
          }, (unit: Choice) => unit.code)
        }.padding(4).layoutWeight(1).borderRadius(13).backgroundColor(this.skin.field)
      }.width('100%')
      Row({ space: 12 }) {
        Image($r('app.media.ic_calendar')).width(23).height(23).colorFilter(iconTone(this.skin.accent))
        Column({ space: 3 }) {
          Text('下次付款日期').fontSize(12).fontColor(this.skin.muted)
          Text(iso(this.form.nextBillingDay) + '  周' + WEEKDAYS[weekday(this.form.nextBillingDay)])
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.skin.ink)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Arrow()
      }.width('100%').padding(12).backgroundColor(this.skin.field).borderRadius(15).id('editDate')
        .onClick(() => this.chooseDay()).accessibilityGroup(true)
    }.padding(15).width('100%').backgroundColor(this.skin.card).borderRadius(21)
  }

  @Builder
  paymentMethod() {
    Heading({ title: '付款方式' })
    Column({ space: 9 }) {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(METHODS, (method: Choice) => {
          Button(method.label).fontSize(14).height(37).borderRadius(13)
            .padding({ left: 14, right: 14 }).margin({ right: 7, bottom: 8 })
            .fontColor(this.form.payMethod === method.code ? '#FFFFFF' : this.skin.ink)
            .backgroundColor(this.form.payMethod === method.code ? PURPLE : this.skin.field)
            .onClick(() => {
              if (this.form.payMethod !== method.code) {
                this.form.payMethod = method.code;
                this.form.autoRenew = defaultAuto(method.code);
              }
            }).id('method' + method.code)
        }, (method: Choice) => method.code)
      }.width('100%')
      SwitchLine({ name: '自动续费', value: this.form.autoRenew, change: (next: boolean) => this.form.autoRenew = next,
        note: this.form.autoRenew ? '账单日过后自动记账，不会发起真实扣款。' : '到期后等待你确认付款或跳过。' })
      Divider().color(this.skin.line)
      Row() {
        Text('分类').fontSize(16).fontColor(this.skin.ink)
        Blank()
        Pick({ selected: this.form.category, list: CATEGORIES, name: '订阅分类',
          choose: (key: string) => this.form.category = key })
      }.width('100%')
    }.width('100%').padding(15).backgroundColor(this.skin.card).borderRadius(21)
  }

  @Builder
  equivalents() {
    Heading({ title: '折合支出', hint: this.book.data.settings.displayCurrency + ' · ' + '按周期均摊' })
    Row({ space: 8 }) {
      ForEach(PERIODS, (period: Choice) => {
        Column({ space: 6 }) {
          Text('每' + period.label).fontSize(13).fontColor(this.skin.muted)
          Text(this.costText(period.code)).fontWeight(FontWeight.Bold).fontColor(this.skin.ink)
            .maxFontSize(17).minFontSize(11).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .id('equivalent' + period.code)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }, (period: Choice) => period.code)
    }.width('100%').padding(16).backgroundColor(this.skin.card).borderRadius(21)
    if (this.initial.active && (!this.initial.autoRenew || payable(this.initial, this.today))) {
      Row({ space: 10 }) {
        Button('跳过本期').height(46).fontSize(15).fontColor(this.skin.accent).backgroundColor(this.skin.card)
          .layoutWeight(4).onClick(() => this.settleFromEditor(false)).id('editorSkip')
        Button('本期已付款').height(46).fontSize(15).fontColor(Color.White).backgroundColor(PURPLE)
          .layoutWeight(6).onClick(() => this.settleFromEditor(true)).id('editorPaid')
      }.width('100%')
    }
  }

  @Builder
  reminder() {
    Heading({ title: '续费提醒' })
    Column({ space: 10 }) {
      SwitchLine({ name: '提醒我', value: this.form.remindEnabled,
        note: this.book.notifications ? '按设置中的提醒时间检查账单。' : '系统通知尚未开启，可在设置中授权。',
        change: (next: boolean) => this.form.remindEnabled = next })
      if (this.form.remindEnabled) {
        Row({ space: 8 }) {
          Text('提前天数').fontSize(15).fontColor(this.skin.ink).layoutWeight(1)
          Button('−').fontSize(20).fontColor(this.skin.accent).backgroundColor(this.skin.field)
            .width(40).height(40).enabled(this.form.remindDaysBefore > 0)
            .onClick(() => this.form.remindDaysBefore--).accessibilityText('减少一天')
          Text(this.form.remindDaysBefore ? this.form.remindDaysBefore + ' 天' : '当天').fontSize(16)
            .width(53).textAlign(TextAlign.Center).fontColor(this.skin.ink)
          Button('+').fontSize(20).fontColor(this.skin.accent).backgroundColor(this.skin.field)
            .width(40).height(40).enabled(this.form.remindDaysBefore < 30)
            .onClick(() => this.form.remindDaysBefore++).accessibilityText('增加一天')
        }.width('100%')
        Row({ space: 6 }) {
          ForEach([0, 1, 3, 7, 14, 30], (n: number) => {
            Text(n ? n + '天' : '当天').height(36).layoutWeight(1).textAlign(TextAlign.Center).fontSize(13)
              .backgroundColor(this.form.remindDaysBefore === n ? this.skin.accentSoft : this.skin.field)
              .fontColor(this.form.remindDaysBefore === n ? this.skin.accent : this.skin.muted)
              .borderRadius(12).onClick(() => this.form.remindDaysBefore = n)
          }, (n: number) => n.toString())
        }.width('100%')
        Text(this.form.remindDaysBefore === 0 ? '在账单日提醒。手动账单逾期后会继续提醒。' :
          '从账单日前 ' + this.form.remindDaysBefore + ' 天开始每天提醒一次，直到账单日。手动账单逾期后会继续提醒。')
          .fontSize(12).fontColor(this.skin.muted).lineHeight(18).width('100%')
      }
    }.padding(15).width('100%').backgroundColor(this.skin.card).borderRadius(21)
  }

  build() {
    Column() {
      Header({ title: this.initial.id ? '编辑订阅' : '新建订阅' })
      Scroll() {
        Column({ space: 10 }) {
          this.icons()
          TextInput({ text: this.form.name, placeholder: '订阅名称' }).width('100%').height(52)
            .maxLength(256).fontSize(17).fontColor(this.skin.ink).placeholderColor(this.skin.muted)
            .backgroundColor(this.skin.card).borderRadius(16).id('editName').accessibilityText('订阅名称')
            .onChange((value: string) => this.form.name = value)
          this.billing()
          this.paymentMethod()
          this.reminder()
          Heading({ title: '其他' })
          Column({ space: 10 }) {
            SwitchLine({ name: '启用订阅', value: this.form.active,
              note: '停用后保留付款记录，暂停提醒和自动记账。', change: (next: boolean) => this.form.active = next })
            TextArea({ text: this.form.note, placeholder: '备注（可选）' }).width('100%').maxLength(16384)
              .constraintSize({ minHeight: 88, maxHeight: 180 }).fontSize(15).fontColor(this.skin.ink)
              .placeholderColor(this.skin.muted).backgroundColor(this.skin.field).borderRadius(14)
              .onChange((value: string) => this.form.note = value).id('editNote')
            if (this.initial.id && this.initial.active) {
              LinkLine({ name: '添加到系统日历', message: iso(this.initial.nextBillingDay),
                tap: () => this.ops.addEvent(this.initial) })
            }
          }.width('100%').padding(15).backgroundColor(this.skin.card).borderRadius(21)
          if (this.initial.id > 0) {
            this.equivalents()
            PaymentRows({ subId: this.initial.id })
            Button('删除订阅').height(48).fontColor(this.skin.danger).fontSize(16).backgroundColor(this.skin.card)
              .width('100%').borderRadius(16).onClick(() => this.ops.remove(this.initial)).id('deleteSub')
          }
        }.width('100%').padding({ left: 16, right: 16, bottom: 20 })
      }.width('100%').layoutWeight(1).scrollBar(BarState.Off).align(Alignment.Top)
      Column({ space: 6 }) {
        if (this.warning) {
          Text(this.warning).fontSize(13).fontColor(this.skin.danger)
        }
        Button(this.initial.id > 0 ? '保存修改' : '保存订阅').width('100%').height(50).fontSize(17)
          .fontWeight(FontWeight.Bold).fontColor(Color.White).borderRadius(18)
          .linearGradient({ angle: 110, colors: [['#4F42E7', 0], ['#8139EB', 1]] })
          .onClick(() => this.saveForm()).id('saveForm')
      }.width('100%').padding({ left: 16, right: 16, top: 9, bottom: 10 }).backgroundColor(this.skin.page)
    }.width('100%').height('100%')
  }
}
