import { errorText } from '../model/Errors';
import { updateCards } from '../services/Widgets';
import { iconTone } from '../ui/Shared';
import { CardsPage } from '../ui/CardsPage';
import { SettingsPage, AboutPage } from '../ui/SettingsPage';
import { StatsPage } from '../ui/StatsPage';
import { CalendarPage } from '../ui/CalendarPage';
import { common } from '@kit.AbilityKit';
import { Backup, Ledger, Payment, Preset, Subscription } from '../model/Types';
import { iso, localDay } from '../model/Dates';
import { draft, findSub, removePayment, removeSub, saveSub, settle } from '../model/Billing';
import { restore } from '../model/Backup';
import { resolveTarget } from '../model/Links';
import { formatMoney, RATE_TTL } from '../model/Money';
import { Storage } from '../services/Storage';
import { fetchRates } from '../services/Rates';
import { ensureJob, checkBills, cancelNotification, enableNotifications, granted } from '../services/Notifications';
import { addCalendarEvent, loadDocument, saveDocument } from '../services/Transfer';
import { Commands, Skin, Empty, PURPLE, confirmDialog } from '../ui/Shared';
import { Home } from '../ui/Home';
import { CatalogPage } from '../ui/CatalogPage';
import { EditorPage } from '../ui/EditorPage';
import { HistoryPage } from '../ui/Payments';

@Entry
@Component
struct Index {
  @Provide book: Ledger = new Ledger();
  @Provide skin: Skin = new Skin();
  @Provide ops: Commands = new Commands();
  @Provide today: number = localDay();
  @Provide selectedDay: number = localDay();
  @Provide showingDay: boolean = false;
  @Provide permitted: boolean = false;
  @Provide scheduled: boolean = false;
  @Provide fetching: boolean = false;
  @StorageLink('night') @Watch('themeChanged') night: boolean = false;
  @StorageLink('foreground') @Watch('visibilityChanged') foreground: boolean = true;
  @StorageLink('launchSerial') @Watch('launchChanged') launchSerial: number = 0;
  @State tab: string = 'home';
  @State page: string = 'main';
  @State current: Subscription = new Subscription();
  @State ready: boolean = false;
  @State problem: string = '';
  @State recoverable: boolean = false;
  @State busy: boolean = false;
  private trail: string[] = [];
  private timer: number = -1;
  private store?: Storage;
  private directory: string = '';
  private refreshing: boolean = false;
  private lastLaunch: number = 0;
  private lastFetch: number = 0;
  private alive: boolean = false;

  private contextOf(): common.UIAbilityContext {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!ctx || !ctx.filesDir) {
      throw new Error('无法打开应用目录，请重试');
    }
    return ctx;
  }

  aboutToAppear(): void {
    this.alive = true;
    this.ops.open = (screen: string) => this.navigate(screen);
    this.ops.back = () => this.back();
    this.ops.edit = (s: Subscription) => this.editor(s);
    this.ops.create = (p?: Preset) => this.editor(draft(this.today, this.book.data.settings.displayCurrency, p));
    this.ops.save = (s: Subscription, prev: number, icon: string) => this.saveForm(s, prev, icon);
    this.ops.remove = (s: Subscription) => this.deleteForm(s);
    this.ops.removeRecord = (p: Payment) => this.eraseRecord(p);
    this.ops.pay = (s: Subscription, paid: boolean) => this.confirmBill(s, paid);
    this.ops.change = (fn: (b: Ledger) => void) => this.write(fn);
    this.ops.toast = (message: string) => this.show(message);
    this.ops.service = (name: string) => this.service(name);
    this.ops.addEvent = (s: Subscription) => this.calendarEvent(s);
    this.themeChanged();
    this.start();
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.clearTimer();
  }

  onBackPress(): boolean {
    if (this.page === 'main' && this.tab === 'home') {
      return false;
    }
    this.back();
    return true;
  }

  private themeChanged(): void {
    const theme = this.book.data.settings.theme;
    const dark = theme === 'DARK' || (theme === 'SYSTEM' && this.night);
    if (this.skin.dark !== dark) {
      this.skin = new Skin(dark);
    }
  }

  private clearTimer(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private visibilityChanged(): void {
    this.clearTimer();
    if (this.alive && this.foreground && this.store) {
      this.refresh();
      this.timer = setInterval(() => this.refresh(), 60000);
    }
  }

  private start(): void {
    this.problem = '';
    try {
      this.directory = this.contextOf().filesDir;
      this.store = new Storage(this.directory);
      this.visibilityChanged();
    } catch (e) {
      this.problem = errorText(e as Error, '本机文件不可用');
    }
  }

  private show(message: string): void {
    if (this.alive && this.foreground) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: message, duration: 2500 });
      } catch {
        // The host window can disappear while a system picker finishes.
      }
    }
  }

  private navigate(screen: string): void {
    if (this.page === screen || this.busy) {
      return;
    }
    this.trail.push(this.page);
    this.page = screen;
  }

  private editor(s: Subscription): void {
    if (this.page === 'edit' || this.busy) {
      return;
    }
    this.current = s;
    this.ops.dirty = false;
    this.navigate('edit');
  }

  private pop(saved: boolean = false): void {
    this.ops.dirty = false;
    let prev = this.trail.pop() || 'main';
    if (saved && prev === 'presets') {
      prev = this.trail.pop() || 'main';
    }
    this.page = prev;
  }

  private back(): void {
    if (this.busy) {
      return;
    }
    if (this.page === 'edit' && this.ops.dirty) {
      confirmDialog(this.getUIContext(), '放弃修改？', '尚未保存的更改会丢失。', '放弃', () => this.pop(), true);
    } else if (this.page === 'main') {
      this.tab = 'home';
    } else {
      this.pop();
    }
  }

  private launchChanged(): void {
    if (!this.ready || !this.alive || this.busy || !this.foreground || !this.launchSerial ||
      this.launchSerial === this.lastLaunch) {
      return;
    }
    this.lastLaunch = this.launchSerial;
    const key = AppStorage.get<string>('launchRoute') || '';
    AppStorage.set('launchRoute', '');
    if (!key) {
      return;
    }
    if (this.page === 'edit' && this.ops.dirty) {
      confirmDialog(this.getUIContext(), '打开其他账单？', '当前未保存的修改会丢失。', '继续', () => this.follow(key), true);
    } else {
      this.follow(key);
    }
  }

  private follow(key: string): void {
    const dest = resolveTarget(key, this.book, this.today);
    this.trail = [];
    this.ops.dirty = false;
    this.page = 'main';
    this.tab = dest.action === 'calendar' ? 'calendar' : 'home';
    if (dest.action === 'view' || dest.action === 'pay') {
      const sub = findSub(this.book, dest.id);
      if (dest.action === 'pay') {
        this.confirmBill(sub, true);
      } else {
        this.editor(sub);
      }
    } else if (dest.action === 'stats' || dest.action === 'add') {
      this.navigate(dest.action === 'stats' ? 'stats' : 'presets');
    }
  }

  private accept(next: Ledger, force: boolean = false): void {
    if (!this.alive || (!force && this.ready && next.revision < this.book.revision)) {
      return;
    }
    const changed = force || !this.ready || next.revision !== this.book.revision;
    const now = localDay();
    const newDay = this.today !== now;
    if (newDay) {
      if (this.selectedDay === this.today && !this.showingDay) {
        this.selectedDay = now;
      }
      this.today = now;
    }
    if (changed) {
      this.book = next;
      this.themeChanged();
    }
    if (changed || newDay) {
      updateCards(this.directory, next, now).catch(() => {});
    }
    this.ready = true;
    this.problem = '';
  }

  private async refresh(): Promise<void> {
    if (!this.store || this.refreshing || this.busy || !this.alive) {
      return;
    }
    this.refreshing = true;
    try {
      const next = await checkBills(this.store);
      const initial = !this.ready;
      this.accept(next);
      this.launchChanged();
      if (initial || next.notifications || next.online) {
        await this.checkServices();
      }
      if (this.book.online && Date.now() - this.book.exchange.updatedAt >= RATE_TTL &&
        Date.now() - this.lastFetch > 3600000) {
        this.updateRates(false);
      }
    } catch (e) {
      this.problem = errorText(e as Error, '无法读取或处理本机账单，原始数据已保留。');
      try {
        this.recoverable = this.store.hasPrevious();
      } catch {
        this.recoverable = false;
      }
    } finally {
      this.refreshing = false;
    }
  }

  private async checkServices(): Promise<void> {
    this.permitted = this.book.notifications && await granted();
    this.scheduled = await ensureJob(this.permitted || this.book.online);
  }

  private async write(change: (b: Ledger) => void, after?: () => void, cancelId: number = -1): Promise<void> {
    if (!this.store || this.busy || !this.ready) {
      return;
    }
    this.busy = true;
    try {
      const result = await this.store.update(change);
      this.accept(result);
      if (cancelId >= 0) {
        await cancelNotification(cancelId);
      }
      if (after) {
        after();
      }
    } catch (e) {
      this.show(errorText(e as Error, '保存失败，请检查本机可用空间后重试'));
    } finally {
      this.busy = false;
      this.launchChanged();
    }
    if (this.book.notifications) {
      this.refresh();
    }
  }

  private saveForm(value: Subscription, day: number, icon: string): void {
    this.write((b: Ledger) => saveSub(b, value, day, icon), () => {
      this.pop(true);
      this.show(value.id > 0 ? '修改已保存' : '已添加订阅');
    }, value.id || -1);
  }

  private deleteForm(s: Subscription): void {
    confirmDialog(this.getUIContext(), '删除订阅？', '“' + s.name + '”及其全部付款记录将一并删除。此操作不能取消实际的服务订购。',
      '删除', () => this.write((b: Ledger) => removeSub(b, s.id), () => {
        this.pop(true);
        this.show('已从账本删除');
      }, s.id), true);
  }

  private eraseRecord(p: Payment): void {
    confirmDialog(this.getUIContext(), '删除付款记录？', iso(p.billingDay) + ' 的 ' +
      formatMoney(p.amount, p.currency) + ' 将从实付统计移除。下次付款日期保持不变。', '删除',
      () => this.write((b: Ledger) => removePayment(b, p.id), () => this.show('已删除记录')), true);
  }

  private confirmBill(s: Subscription, paid: boolean): void {
    const day = s.nextBillingDay;
    const detail = s.name + '  ·  ' + iso(day) + '  ·  ' + formatMoney(s.amount, s.currency);
    confirmDialog(this.getUIContext(), paid ? '确认已付款？' : '跳过本期？',
      detail + (paid ? '\n仅记录这次付款并推进到下一期，不会实际扣款。' : '\n将推进到下一期，不计入实付。'),
      paid ? '确认已付' : '跳过', () => this.write((b: Ledger) => settle(b, s.id, day, paid),
        () => {
          if (this.page === 'edit' && this.current.id === s.id) {
            this.pop(true);
          }
          this.show(paid ? '已记录付款' : '已跳过本期');
        }, s.id), !paid);
  }

  private async recover(): Promise<void> {
    if (!this.store || this.busy) {
      return;
    }
    this.busy = true;
    try {
      const previous = await this.store.recover();
      this.accept(previous, true);
      this.show('已恢复上一次保存的副本');
    } catch (e) {
      this.show(errorText(e as Error, '上一次副本也无法读取'));
    } finally {
      this.busy = false;
    }
    this.refresh();
  }

  private async updateRates(manual: boolean): Promise<void> {
    if (this.fetching || (!manual && !this.book.online)) {
      return;
    }
    this.fetching = true;
    this.lastFetch = Date.now();
    try {
      const table = await fetchRates();
      if (this.alive && (manual || this.book.online) && this.store) {
        const next = await this.store.update((b: Ledger) => {
          if ((manual || b.online) && table.updatedAt > b.exchange.updatedAt) {
            b.exchange = table;
          }
        });
        this.accept(next);
        if (manual) {
          this.show('已更新 30 种币种的汇率');
        }
      }
    } catch {
      if (manual) {
        this.show('刷新失败，继续使用已有汇率');
      }
    } finally {
      this.fetching = false;
    }
  }

  private async allowNotices(): Promise<void> {
    try {
      const enabled = await enableNotifications(this.contextOf());
      if (!enabled) {
        this.show('未获得通知权限，请到系统设置允许 Subnook 通知');
      }
      await this.write((b: Ledger) => b.notifications = enabled, () => this.checkServices());
    } catch {
      this.show('暂时无法申请通知权限');
    }
  }

  private async importData(): Promise<void> {
    try {
      const data = await loadDocument(this.contextOf());
      if (!data) {
        return;
      }
      const summary = '备份含 ' + data.subscriptions.length + ' 项订阅和 ' + data.payments.length + ' 条付款记录。' +
        '将替换当前 ' + this.book.data.subscriptions.length + ' 项订阅、付款记录、图标和显示设置，并补记到期的自动续费。请先导出当前备份。';
      confirmDialog(this.getUIContext(), '覆盖本机账本？', summary, '确认导入', () => this.replaceData(data), true);
    } catch (e) {
      this.show(errorText(e as Error, '无法导入该文件，原始账本未更改'));
    }
  }

  private replaceData(data: Backup): void {
    this.write((b: Ledger) => restore(b, data), () => {
      this.trail = [];
      this.page = 'main';
      this.tab = 'home';
      this.selectedDay = this.today;
      this.showingDay = false;
      this.show('已导入 ' + data.subscriptions.length + ' 项订阅');
    }, 0);
  }

  private async exportData(): Promise<void> {
    try {
      if (this.store && await saveDocument(this.contextOf(), this.store.read().data)) {
        this.show('已导出 JSON 备份，请妥善保管');
      }
    } catch (e) {
      this.show(errorText(e as Error, '无法导出备份，请重试'));
    }
  }

  private calendarEvent(s: Subscription): void {
    if (this.ops.dirty) {
      this.show('请先保存修改后再添加日历事件');
      return;
    }
    confirmDialog(this.getUIContext(), '在系统日历中编辑？',
      '会将这期的名称、金额和日期交给日历编辑器，由你确认保存。以后修改账本不会同步更改这个事件。',
      '打开日历', () => {
        addCalendarEvent(this.contextOf(), s, this.book.data.settings).then((id: number) => {
          if (id > 0) {
            this.show('已添加日历事件');
          }
        }).catch(() => this.show('未添加日历事件'));
      });
  }

  private service(name: string): void {
    if (name === 'import') {
      this.importData();
    } else if (name === 'export') {
      this.exportData();
    } else if (name === 'refresh') {
      this.updateRates(true);
    } else if (name === 'notify') {
      this.allowNotices();
    } else if (name === 'silent') {
      this.write((b: Ledger) => b.notifications = false, () => this.checkServices(), 0);
    } else if (name === 'online' || name === 'offline') {
      const allow = name === 'online';
      this.write((b: Ledger) => b.online = allow, () => {
        this.checkServices();
        if (allow && Date.now() - this.book.exchange.updatedAt >= RATE_TTL) {
          this.updateRates(true);
        }
      });
    }
  }

  @Builder
  tabItem(key: string, caption: string, icon: Resource) {
    Row({ space: 6 }) {
      Image(icon).width(21).height(21).colorFilter(iconTone(this.tab === key ? '#FFFFFF' : this.skin.muted)).draggable(false)
      if (this.tab === key) {
        Text(caption).fontSize(14).fontWeight(FontWeight.Medium).fontColor(Color.White)
      }
    }.height(43).width(this.tab === key ? 92 : 55).justifyContent(FlexAlign.Center)
      .backgroundColor(this.tab === key ? PURPLE : Color.Transparent).borderRadius(24)
      .onClick(() => this.tab = key).id('tab_' + key).accessibilityText(caption)
  }

  @Builder
  mainTabs() {
    Column() {
      Column() {
        if (this.tab === 'home') {
          Home()
        } else if (this.tab === 'calendar') {
          CalendarPage()
        } else {
          SettingsPage()
        }
      }.width('100%').layoutWeight(1)
      Row({ space: 3 }) {
        this.tabItem('home', '订阅', $r('app.media.ic_layers'))
        this.tabItem('calendar', '日历', $r('app.media.ic_calendar'))
        this.tabItem('settings', '设置', $r('app.media.ic_settings'))
      }.padding(5).borderRadius(32).backgroundColor(this.skin.card)
        .shadow({ radius: 14, offsetY: -3, color: '#130F1240' }).margin({ top: 5, bottom: 9 })
    }.width('100%').height('100%')
  }

  build() {
    Column() {
      WithTheme({ colorMode: this.skin.dark ? ThemeColorMode.DARK : ThemeColorMode.LIGHT }) {
        Column() {
          if (this.problem) {
            Column({ space: 14 }) {
              Empty({ title: '无法打开账本', detail: this.problem, action: '重试', onAction: () => this.start() })
              Button('尝试导出当前有效账本').fontSize(15).backgroundColor(this.skin.card).fontColor(this.skin.accent)
                .onClick(() => this.exportData())
              if (this.recoverable) {
                Button('恢复上一次保存的副本').fontSize(15).backgroundColor(this.skin.card).fontColor(this.skin.accent)
                  .onClick(() => confirmDialog(this.getUIContext(), '恢复本机副本？', '将用上一次成功保存的副本替换当前账本。',
                    '恢复', () => this.recover(), true))
              }
            }.width('100%').padding(20)
          } else if (!this.ready) {
            LoadingProgress().width(42).height(42).color(PURPLE)
          } else if (this.page === 'presets') {
            CatalogPage()
          } else if (this.page === 'edit') {
            EditorPage({ initial: this.current })
          } else if (this.page === 'history') {
            HistoryPage()
          } else if (this.page === 'cards') {
            CardsPage()
          } else if (this.page === 'about') {
            AboutPage()
          } else if (this.page === 'stats') {
            StatsPage()
          } else {
            this.mainTabs()
          }
        }.width('100%').constraintSize({ maxWidth: 720 }).height('100%').justifyContent(FlexAlign.Center)
      }
    }.width('100%').height('100%').backgroundColor(this.skin.page)
  }
}
