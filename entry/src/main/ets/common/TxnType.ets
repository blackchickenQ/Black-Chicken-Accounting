// 交易类型：统一账务口径。
// 历史上账单只有「收入 / 支出」两个方向，这里在其之上增加业务类型，
// 让转账、借还、报销、退款、手续费等不再被错误地算进消费统计。

export const TXN_EXPENSE: string = 'expense';       // 普通消费支出
export const TXN_INCOME: string = 'income';         // 普通收入
export const TXN_TRANSFER: string = 'transfer';     // 账户间转账（不影响收支，仅调余额）
export const TXN_LEND: string = 'lend';             // 借出（应收，不计消费）
export const TXN_BORROW: string = 'borrow';         // 借入（应付，不计收入）
export const TXN_REPAY: string = 'repay';           // 还款（偿还借入 / 收回借出）
export const TXN_REIMBURSE: string = 'reimburse';   // 报销到账（计入收入）
export const TXN_REFUND: string = 'refund';         // 退款（冲减支出）
export const TXN_FEE: string = 'fee';               // 手续费（计入支出）

// 记账页可选业务类型（顺序即展示顺序）
export const TXN_PICKER_KEYS: string[] = [TXN_EXPENSE, TXN_INCOME, TXN_TRANSFER, TXN_LEND, TXN_BORROW];
export const TXN_PICKER_LABELS: Record<string, string> = {
  'expense': '支出',
  'income': '收入',
  'transfer': '转账',
  'lend': '借出',
  'borrow': '借入'
};

// 归一化：没有 txnType 的旧账单按方向推导
export function normalizeTxn(billType: string, txnType?: string): string {
  if (txnType !== undefined && txnType.length > 0) {
    return txnType;
  }
  return billType === '收入' ? TXN_INCOME : TXN_EXPENSE;
}

// 是否计入「支出」统计
export function countsAsExpense(billType: string, txnType?: string): boolean {
  const t: string = normalizeTxn(billType, txnType);
  return t === TXN_EXPENSE || t === TXN_FEE;
}

// 是否计入「收入」统计
export function countsAsIncome(billType: string, txnType?: string): boolean {
  const t: string = normalizeTxn(billType, txnType);
  return t === TXN_INCOME || t === TXN_REIMBURSE;
}

// 是否属于「资金流转」类：不计入收支，只改变账户余额
export function isFundFlow(billType: string, txnType?: string): boolean {
  const t: string = normalizeTxn(billType, txnType);
  return t === TXN_TRANSFER || t === TXN_LEND || t === TXN_BORROW || t === TXN_REPAY || t === TXN_REFUND;
}

// 是否为转账（需要转出 / 转入两个账户）
export function isTransfer(billType: string, txnType?: string): boolean {
  return normalizeTxn(billType, txnType) === TXN_TRANSFER;
}

// 该交易对「来源账户」余额的增减方向：1 增加，-1 减少，0 无影响
export function sourceAccountDelta(billType: string, txnType?: string, amount: number = 0): number {
  const t: string = normalizeTxn(billType, txnType);
  if (t === TXN_INCOME || t === TXN_REIMBURSE) return amount;
  if (t === TXN_BORROW) return amount;       // 借入：钱到账
  if (t === TXN_REPAY) return billType === '收入' ? amount : -amount;  // 收入=收回借出，支出=偿还借入
  if (t === TXN_REFUND) return amount;       // 退款：钱回来
  return -amount;                            // 支出 / 手续费 / 借出 / 转账(转出)
}

// 展示用的符号：转账显示 ⇄，其余沿用 +/-
export function txnSign(billType: string, txnType?: string): string {
  const t: string = normalizeTxn(billType, txnType);
  if (t === TXN_TRANSFER) return '⇄';
  if (t === TXN_EXPENSE || t === TXN_FEE || t === TXN_LEND) return '-';
  if (t === TXN_REPAY) return billType === '收入' ? '+' : '-';
  if (t === TXN_INCOME || t === TXN_REIMBURSE || t === TXN_BORROW) return '+';
  return txnSignFromDirection(billType);
}

function txnSignFromDirection(billType: string): string {
  return billType === '收入' ? '+' : '-';
}

// 展示用的类型标签
export function txnLabel(billType: string, txnType?: string): string {
  const t: string = normalizeTxn(billType, txnType);
  if (t === TXN_TRANSFER) return '转账';
  if (t === TXN_LEND) return '借出';
  if (t === TXN_BORROW) return '借入';
  if (t === TXN_REPAY) return '还款';
  if (t === TXN_REIMBURSE) return '报销';
  if (t === TXN_REFUND) return '退款';
  if (t === TXN_FEE) return '手续费';
  return t === TXN_INCOME ? '收入' : '支出';
}
