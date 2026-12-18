// 资金账户类型：让「现金 / 银行卡 / 微信 / 支付宝 / 校园卡 / 饭卡」等
// 在资产页有统一图标与归类，而不是把账户名当作唯一标识。

export const ACCOUNT_TYPE_CASH: string = 'cash';
export const ACCOUNT_TYPE_BANK: string = 'bank';
export const ACCOUNT_TYPE_WECHAT: string = 'wechat';
export const ACCOUNT_TYPE_ALIPAY: string = 'alipay';
export const ACCOUNT_TYPE_CAMPUS: string = 'campus';
export const ACCOUNT_TYPE_MEAL: string = 'meal';
export const ACCOUNT_TYPE_SAVING: string = 'saving';
export const ACCOUNT_TYPE_OTHER: string = 'other';

export const ACCOUNT_TYPE_KEYS: string[] = [
  ACCOUNT_TYPE_CASH, ACCOUNT_TYPE_BANK, ACCOUNT_TYPE_WECHAT, ACCOUNT_TYPE_ALIPAY,
  ACCOUNT_TYPE_CAMPUS, ACCOUNT_TYPE_MEAL, ACCOUNT_TYPE_SAVING, ACCOUNT_TYPE_OTHER
];

export const ACCOUNT_TYPE_LABELS: Record<string, string> = {
  'cash': '现金',
  'bank': '银行卡',
  'wechat': '微信',
  'alipay': '支付宝',
  'campus': '校园卡',
  'meal': '饭卡',
  'saving': '储蓄',
  'other': '其他'
};

// 按账户名推断类型（老数据迁移用）
export function inferAccountType(name: string): string {
  if (name === '现金') return ACCOUNT_TYPE_CASH;
  if (name.indexOf('微信') !== -1) return ACCOUNT_TYPE_WECHAT;
  if (name.indexOf('支付宝') !== -1) return ACCOUNT_TYPE_ALIPAY;
  if (name.indexOf('校园') !== -1) return ACCOUNT_TYPE_CAMPUS;
  if (name.indexOf('饭卡') !== -1 || name.indexOf('食堂') !== -1) return ACCOUNT_TYPE_MEAL;
  if (name.indexOf('银行') !== -1 || name.indexOf('卡') !== -1) return ACCOUNT_TYPE_BANK;
  if (name.indexOf('储蓄') !== -1 || name.indexOf('存款') !== -1) return ACCOUNT_TYPE_SAVING;
  return ACCOUNT_TYPE_OTHER;
}

export function accountTypeLabel(type: string): string {
  const label: string = ACCOUNT_TYPE_LABELS[type];
  return label !== undefined ? label : ACCOUNT_TYPE_LABELS[ACCOUNT_TYPE_OTHER];
}

// 账户类型图标（sys.symbol，均已在 SDK sysResource.js 中验证）
export function accountTypeIcon(type: string): Resource {
  switch (type) {
    case ACCOUNT_TYPE_BANK:
      return $r('sys.symbol.bank_card');
    case ACCOUNT_TYPE_WECHAT:
      return $r('sys.symbol.message');
    case ACCOUNT_TYPE_ALIPAY:
      return $r('sys.symbol.card');
    case ACCOUNT_TYPE_CAMPUS:
      return $r('sys.symbol.graduationcap');
    case ACCOUNT_TYPE_MEAL:
      return $r('sys.symbol.fork_knife');
    case ACCOUNT_TYPE_SAVING:
      return $r('sys.symbol.archivebox');
    case ACCOUNT_TYPE_CASH:
      return $r('sys.symbol.coins');
    default:
      return $r('sys.symbol.wallet');
  }
}
