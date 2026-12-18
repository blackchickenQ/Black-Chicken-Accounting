import { TXN_LEND, TXN_BORROW, TXN_REPAY, TXN_TRANSFER, sourceAccountDelta } from './TxnType';

// 金额只在显示及读写持久化时使用元，分摊、结算及账户增减以分计算。
export function amountInCents(input: string): number {
  if (!/^\d{1,12}(\.\d{0,2})?$/.test(input.trim())) return -1;
  return Math.round(Number(input) * 100);
}

export interface SplitMember {
  name: string;
  share: number;
  paid: number;
}

export interface SplitRecord {
  id: number;
  title: string;
  total: number;
  payer: string;
  members: SplitMember[];
  date: number;
  settled: boolean;
  self?: string;
  posted?: boolean;
  ledgerId?: number;
}

export interface ShareDebt {
  name: string;
  amount: number;
  lending: boolean;
}

export function splitShares(names: string[], payer: string, total: number, custom: string[]): SplitMember[] {
  if (total <= 0 || !names.length || !names.includes(payer)) return [];
  const result: SplitMember[] = [];
  const base = Math.floor(total / names.length);
  const extra = total % names.length;
  for (let i = 0; i < names.length; i++) {
    const value = custom.length ? amountInCents(custom[i] || '0') : base + (i < extra ? 1 : 0);
    if (value < 0) return [];
    result.push({ name: names[i], share: value / 100, paid: names[i] === payer ? total / 100 : 0 });
  }
  return result;
}

// 我垫付时只收其他人的份额。同学垫付时只登记我欠付款人的那一份。
export function splitDebts(record: SplitRecord, self: string): ShareDebt[] {
  if (!record.members.some((m: SplitMember) => m.name === self)) return [];
  const result: ShareDebt[] = [];
  for (const m of record.members) {
    if (m.name === record.payer || (self !== record.payer && m.name !== self)) continue;
    const amount = (Math.round(m.share * 100) - Math.round(m.paid * 100)) / 100;
    if (amount > 0) {
      result.push({ name: self === record.payer ? m.name : record.payer, amount, lending: self === record.payer });
    }
  }
  return result;
}

export interface FlowBill {
  id: number;
  name: string;
  date: number;
  amount: number;
  type: '收入' | '支出';
  source: string;
  ledgerId?: number;
  txnType?: string;
  transferTo?: string;
  counterparty?: string;
  noBalanceEffect?: boolean;
  splitId?: number;
}

// 旧版分账只登记借出，未扣账户。仅关联日期、标题、对象和金额都吻合的原始记录，不改变方向。
export function linkLegacySplits(bills: FlowBill[], splits: SplitRecord[]): boolean {
  const records = new Map<string, SplitRecord>();
  for (const split of splits) {
    if (split.self || !Array.isArray(split.members)) continue;
    records.set(split.date + ':AA·' + split.title, split);
  }
  if (!records.size) return false;
  let changed = false;
  for (const bill of bills) {
    if (bill.splitId !== undefined || bill.txnType !== TXN_LEND || bill.source !== '现金' ||
      (bill.ledgerId ?? 1) !== 1 || bill.type !== '支出') continue;
    const split = records.get(bill.date + ':' + bill.name);
    if (!split) continue;
    const match = split.members.some((member: SplitMember) =>
      member.name !== split.payer && member.name === bill.counterparty &&
      Math.round((member.share - member.paid) * 100) === Math.round(bill.amount * 100));
    if (!match) continue;
    bill.splitId = split.id;
    bill.noBalanceEffect = true;
    split.posted = true;
    changed = true;
  }
  return changed;
}

export interface BalanceRow {
  name: string;
  amount: number;
  initial?: number;
}

export function totalBalance(rows: BalanceRow[]): number {
  let cents = 0;
  for (const row of rows) cents += Math.round(row.amount * 100);
  return cents / 100;
}

export function accountNetCents(bills: FlowBill[]): Map<string, number> {
  const net = new Map<string, number>();
  for (const bill of bills) {
    if (bill.noBalanceEffect) continue;
    const source = bill.source || '现金';
    const delta = Math.round(sourceAccountDelta(bill.type, bill.txnType, bill.amount) * 100);
    if (bill.txnType === TXN_TRANSFER) {
      if (!bill.transferTo || source === bill.transferTo) continue;
      net.set(bill.transferTo, (net.get(bill.transferTo) ?? 0) - delta);
    }
    net.set(source, (net.get(source) ?? 0) + delta);
  }
  return net;
}

function changeAccount(rows: BalanceRow[], name: string, delta: number): void {
  let row = rows.find((a: BalanceRow) => a.name === name);
  if (!row) {
    row = { name, amount: 0, initial: 0 };
    rows.push(row);
  }
  row.amount = (Math.round(row.amount * 100) + delta) / 100;
}

// 所有入账、撤销、编辑和回收站恢复共用。不能对单侧截零，否则会凭空产生转账差额。
export function applyBalance(rows: BalanceRow[], bill: FlowBill, direction: number): void {
  if (bill.noBalanceEffect) return;
  const source = bill.source || '现金';
  if (bill.txnType === TXN_TRANSFER) {
    if (!bill.transferTo || source === bill.transferTo) return;
    const delta = direction * Math.round(bill.amount * 100);
    changeAccount(rows, source, -delta);
    changeAccount(rows, bill.transferTo, delta);
    return;
  }
  const change = Math.round(sourceAccountDelta(bill.type, bill.txnType, bill.amount) * 100);
  changeAccount(rows, source, direction * change);
}

export interface PendingEntry {
  id: number;
  date: number;
  label: string;
  amount: number;
  kind: string;
}

export interface PersonPending {
  name: string;
  ledgerId: number;
  receivable: number;
  payable: number;
  entries: PendingEntry[];
}

export interface PendingTotals {
  receivable: number;
  payable: number;
  people: PersonPending[];
}

export function pendingTotals(bills: FlowBill[], detail: boolean): PendingTotals {
  const people = new Map<string, PersonPending>();
  for (const bill of bills) {
    const type = bill.txnType;
    if (type !== TXN_BORROW && type !== TXN_LEND && type !== TXN_REPAY) continue;
    const name = (bill.counterparty || '').trim();
    const ledgerId = bill.ledgerId ?? 1;
    const key = ledgerId + ':' + name;
    let person = people.get(key);
    if (!person) {
      person = { name, ledgerId, receivable: 0, payable: 0, entries: [] };
      people.set(key, person);
    }
    const value = Math.round(bill.amount * 100);
    const collect = type === TXN_REPAY && bill.type === '收入';
    const owedToMe = type === TXN_LEND || collect;
    const delta = type === TXN_REPAY ? -value : value;
    if (owedToMe) person.receivable += delta;
    else person.payable += delta;
    if (detail) {
      const kind = type === TXN_LEND ? '借出' : type === TXN_BORROW ? '借入' : collect ? '已收回' : '已归还';
      person.entries.push({ id: bill.id, date: bill.date, label: bill.name, amount: value / 100, kind });
    }
  }
  const list: PersonPending[] = [];
  let receivable = 0;
  let payable = 0;
  people.forEach((person: PersonPending) => {
    receivable += Math.max(0, person.receivable);
    payable += Math.max(0, person.payable);
    if (!detail) return;
    person.receivable = Math.max(0, person.receivable) / 100;
    person.payable = Math.max(0, person.payable) / 100;
    person.entries.sort((a: PendingEntry, b: PendingEntry) => b.date - a.date || b.id - a.id);
    list.push(person);
  });
  list.sort((a: PersonPending, b: PersonPending) => b.receivable + b.payable - a.receivable - a.payable);
  return { receivable: receivable / 100, payable: payable / 100, people: list };
}
