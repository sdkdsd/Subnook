// File-format field names deliberately match the Android 1.1.0 Kotlin serializers.
export class Choice {
  code: string;
  label: string;
  constructor(code: string, label: string) {
    this.code = code;
    this.label = label;
  }
}

export class Currency extends Choice {
  symbol: string;
  rate: number;
  constructor(code: string, label: string, symbol: string, rate: number) {
    super(code, label);
    this.symbol = symbol;
    this.rate = rate;
  }
}

export class Preset {
  key: string;
  name: string;
  category: string;
  color: number;
  price: number;
  currency: string;
  cycleCount: number;
  cycleUnit: string;
  payMethod: string;
  material: string;
  path: string;
  constructor(key: string, name: string, category: string, color: number, price: number, currency: string,
    cycleCount: number, cycleUnit: string, payMethod: string, material: string, path: string) {
    this.key = key;
    this.name = name;
    this.category = category;
    this.color = color;
    this.price = price;
    this.currency = currency;
    this.cycleCount = cycleCount;
    this.cycleUnit = cycleUnit;
    this.payMethod = payMethod;
    this.material = material;
    this.path = path;
  }
}

export class Settings {
  displayCurrency: string = 'CNY';
  notifyHour: number = 9;
  notifyMinute: number = 0;
  period: string = 'MONTH';
  sort: string = 'NEXT_DATE';
  theme: string = 'SYSTEM';
}

export class Subscription {
  id: number = 0;
  name: string = '';
  iconType: string = 'TEXT';
  iconValue: string = '';
  color: number = -11516187;
  amount: number = 0;
  currency: string = 'CNY';
  cycleCount: number = 1;
  cycleUnit: string = 'MONTH';
  nextBillingDay: number = 0;
  anchorDay: number = 1;
  payMethod: string = 'ALIPAY';
  autoRenew: boolean = true;
  category: string = 'OTHER';
  remindEnabled: boolean = true;
  remindDaysBefore: number = 3;
  active: boolean = true;
  note: string = '';
  presetKey: string | null = null;
  remindedForDay: number | null = null;
  overdueNotifiedDay: number | null = null;
  createdAt: number = Date.now();
}

export class Payment {
  id: number = 0;
  subscriptionId: number = 0;
  billingDay: number = 0;
  amount: number = 0;
  currency: string = 'CNY';
  auto: boolean = false;
  recordedAt: number = Date.now();
}

export class Backup {
  app: string = 'Subnook';
  version: number = 1;
  exportedAt: number = Date.now();
  settings: Settings = new Settings();
  subscriptions: Subscription[] = [];
  payments: Payment[] = [];
  icons: Record<string, string> = {};
}

export class Exchange {
  rates: Record<string, number> = {};
  updatedAt: number = 0;
}

// Local-only preferences never change the portable Android backup schema.
export class Ledger {
  data: Backup = new Backup();
  exchange: Exchange = new Exchange();
  online: boolean = false;
  notifications: boolean = false;
  revision: number = 0;
  nextSubscription: number = 1;
  nextPayment: number = 1;
}

export const PERIODS: Choice[] = [
  new Choice('WEEK', '周'), new Choice('MONTH', '月'), new Choice('YEAR', '年')
];
export const SORTS: Choice[] = [
  new Choice('NEXT_DATE', '下次付款日期'), new Choice('AMOUNT', '月均金额'), new Choice('NAME', '名称')
];
export const THEMES: Choice[] = [
  new Choice('SYSTEM', '跟随系统'), new Choice('LIGHT', '浅色'), new Choice('DARK', '深色')
];

export function label(options: Choice[], code: string): string {
  const choice = options.find((item: Choice) => item.code === code);
  return choice ? choice.label : code;
}

export function has(options: Choice[], code: string): boolean {
  return options.some((item: Choice) => item.code === code);
}
