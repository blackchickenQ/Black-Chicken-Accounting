import dataPreferences from '@ohos.data.preferences';
import { BillItem } from '../pages/Index';
import { BalanceRow, applyBalance, pendingTotals, SplitRecord, splitDebts } from './CampusFlows';
import { TXN_REIMBURSE, TXN_INCOME, TXN_LEND, TXN_BORROW, TXN_REPAY } from './TxnType';

export const EXPECTED_KEY = 'expected_incomes';
export const REIMBURSE_KEY = 'reimburse_items';
export const SPLIT_KEY = 'split_records';

export interface LedgerRef {
  id: number;
  name: string;
}

export interface ExpectedIncome {
  id: number;
  name: string;
  amount: number;
  source: string;
  expectedDate: number;
  note: string;
  createdAt: number;
  ledgerId?: number;
}

export interface ReimburseItem {
  id: number;
  name: string;
  amount: number;
  date: number;
  status: string;
  doneAmount: number;
  doneAt: number;
  source: string;
  ledgerId?: number;
}

export interface StoreChange {
  key: string;
  value: string;
}

export function currentLedger(prefs: dataPreferences.Preferences, requested?: number): LedgerRef {
  const ledgers = JSON.parse(prefs.getSync('ledgers_key', '[]') as string) as LedgerRef[];
  const id = requested ?? (Number(prefs.getSync('current_ledger_id', '1')) || 1);
  const found = ledgers.find((item: LedgerRef) => item.id === id);
  if (found) return found;
  const fallback = ledgers.find((item: LedgerRef) => item.id === 1);
  return fallback ?? { id: 1, name: '默认账本' };
}

// 在同一轮更新中提交对应台账、余额和账单。失败时恢复尚未被其他操作改写的键。
export async function commitStrings(prefs: dataPreferences.Preferences, changes: StoreChange[]): Promise<void> {
  const previous: string[] = [];
  const existed: boolean[] = [];
  try {
    for (const change of changes) {
      existed.push(prefs.hasSync(change.key));
      previous.push(prefs.getSync(change.key, '') as string);
      prefs.putSync(change.key, change.value);
    }
    await prefs.flush();
  } catch (error) {
    for (let i = previous.length - 1; i >= 0; i--) {
      const item = changes[i];
      if (prefs.getSync(item.key, '') !== item.value) continue;
      if (existed[i]) prefs.putSync(item.key, previous[i]);
      else prefs.deleteSync(item.key);
    }
    throw new Error('保存未完成');
  }
}

function freshId(bills: BillItem[]): number {
  let id = Date.now();
  for (const bill of bills) id = Math.max(id, bill.id);
  return id + 1;
}

async function post(prefs: dataPreferences.Preferences, bills: BillItem[], additions: BillItem[],
  related: StoreChange[]): Promise<void> {
  const assets = JSON.parse(prefs.getSync('asset_categories', '[]') as string) as BalanceRow[];
  for (const bill of additions) {
    if (!Number.isFinite(bill.amount) || bill.amount <= 0) throw new Error('金额无效');
    applyBalance(assets, bill, 1);
  }
  related.push({ key: 'bills_key', value: JSON.stringify(additions.concat(bills)) });
  if (additions.some((bill: BillItem) => !bill.noBalanceEffect)) {
    related.push({ key: 'asset_categories', value: JSON.stringify(assets) });
  }
  await commitStrings(prefs, related);
  AppStorage.setOrCreate('shouldRefreshBills', Date.now());
}

export async function receiveFunds(prefs: dataPreferences.Preferences, id: number, reimbursement: boolean,
  ledgerId: number): Promise<boolean> {
  const changes: StoreChange[] = [];
  const now = Date.now();
  let name = '';
  let source = '';
  let amount = 0;
  if (reimbursement) {
    const list = JSON.parse(prefs.getSync(REIMBURSE_KEY, '[]') as string) as ReimburseItem[];
    const item = list.find((r: ReimburseItem) => r.id === id);
    if (!item || item.status !== 'pending') return false;
    name = item.name;
    source = item.source;
    amount = item.amount;
    item.status = 'done';
    item.doneAmount = amount;
    item.doneAt = now;
    item.ledgerId = ledgerId;
    changes.push({ key: REIMBURSE_KEY, value: JSON.stringify(list) });
  } else {
    const list = JSON.parse(prefs.getSync(EXPECTED_KEY, '[]') as string) as ExpectedIncome[];
    const index = list.findIndex((r: ExpectedIncome) => r.id === id);
    if (index < 0) return false;
    const item = list.splice(index, 1)[0];
    name = item.name;
    source = item.source;
    amount = item.amount;
    changes.push({ key: EXPECTED_KEY, value: JSON.stringify(list) });
  }
  const bills = JSON.parse(prefs.getSync('bills_key', '[]') as string) as BillItem[];
  const bill: BillItem = {
    id: freshId(bills), name: reimbursement ? '报销到账·' + name : name, amount, type: '收入',
    date: now, category: '其他', source, tags: [], ledgerId, txnType: reimbursement ? TXN_REIMBURSE : TXN_INCOME,
    counterparty: reimbursement ? name : undefined
  };
  await post(prefs, bills, [bill], changes);
  return true;
}

export async function postSplit(prefs: dataPreferences.Preferences, id: number, self: string): Promise<number> {
  const list = JSON.parse(prefs.getSync(SPLIT_KEY, '[]') as string) as SplitRecord[];
  const record = list.find((r: SplitRecord) => r.id === id);
  if (!record || record.posted || record.settled) return 0;
  const bills = JSON.parse(prefs.getSync('bills_key', '[]') as string) as BillItem[];
  // 旧版生成的 AA 记录没有关联 id，按原始创建时间与项目名识别，避免升级后重复生成。
  if (bills.some((b: BillItem) => b.splitId === id || (b.date === record.date &&
    b.name === 'AA·' + record.title && b.txnType === TXN_LEND))) return 0;
  const additions: BillItem[] = [];
  const ledger = currentLedger(prefs, record.ledgerId);
  let next = freshId(bills);
  for (const debt of splitDebts(record, self)) {
    additions.push({
      id: next++, name: 'AA·' + record.title, date: record.date, amount: debt.amount, ledgerId: ledger.id,
      type: debt.lending ? '支出' : '收入', category: debt.lending ? '借出' : '借入',
      source: 'AA 分账', txnType: debt.lending ? TXN_LEND : TXN_BORROW, counterparty: debt.name,
      noBalanceEffect: true, splitId: id, tags: []
    });
  }
  if (!additions.length) return -1;
  record.self = self;
  record.posted = true;
  record.ledgerId = ledger.id;
  await post(prefs, bills, additions, [{ key: SPLIT_KEY, value: JSON.stringify(list) }]);
  return additions.length;
}

export interface Payment {
  person: string;
  ledgerId: number;
  collecting: boolean;
  source: string;
  cents: number;
  expectedCents: number;
}

export async function settle(prefs: dataPreferences.Preferences, payment: Payment): Promise<boolean> {
  const bills = JSON.parse(prefs.getSync('bills_key', '[]') as string) as BillItem[];
  const person = pendingTotals(bills, true).people.find(p =>
    p.ledgerId === payment.ledgerId && p.name === payment.person);
  if (!person) return false;
  const balance = Math.round((payment.collecting ? person.receivable : person.payable) * 100);
  if (balance !== payment.expectedCents || payment.cents <= 0 || payment.cents > balance ||
    !Number.isInteger(payment.cents) || !payment.source) return false;
  const bill: BillItem = {
    id: freshId(bills), name: (payment.collecting ? '收回·' : '归还·') + (person.name || '未填写对象'),
    type: payment.collecting ? '收入' : '支出', txnType: TXN_REPAY, category: payment.collecting ? '收回' : '还款',
    ledgerId: person.ledgerId, counterparty: person.name, source: payment.source, amount: payment.cents / 100,
    date: Date.now(), tags: []
  };
  await post(prefs, bills, [bill], []);
  return true;
}
