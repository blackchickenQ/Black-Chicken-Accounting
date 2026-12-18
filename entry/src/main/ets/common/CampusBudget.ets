import { daysToGoal } from './LivingPlan';
import { countsAsExpense, sourceAccountDelta, TXN_TRANSFER } from './TxnType';

export const CAMPUS_PLAN_KEY: string = 'campus_budget_v1';

export interface PlanAccount {
  name: string;
  amount: number;
}

export interface PlanCredit {
  name: string;
  debt: number;
  dueDate: number;
}

export interface PlanBill {
  ledgerId?: number;
  type: string;
  date: number;
  category: string;
  amount: number;
  txnType?: string;
  noBalanceEffect?: boolean;
}

export interface WeeklyLimit {
  ledgerId: number;
  category: string;
  amount: number;
}

export interface CashCycle {
  payday: number;
  // 指定的账户使用当前余额。空数组代表手动输入，使用设置当天的账单净额作为校准基准。
  accounts: string[];
  balance: number;
  since: number;
  baseline: number;
  rent: number;
  fees: number;
  savings: number;
  other: number;
  includeDebt: boolean;
  dailyNeed: number;
}

export interface CampusBudget {
  cycle: CashCycle;
  weekly: WeeklyLimit[];
}

export interface WeekRow {
  category: string;
  limit: number;
  spent: number;
  ratio: number;
}

export interface PlanActivity {
  start: number;
  end: number;
  sinceNet: number;
  todayNet: number;
  weekSpent: number;
  rows: WeekRow[];
}

export interface CashSummary {
  days: number;
  balance: number;
  reserved: number;
  debt: number;
  available: number;
  daily: number;
  missing: boolean;
}

export function emptyBudget(): CampusBudget {
  return {
    cycle: { payday: 0, accounts: [], balance: 0, since: 0, baseline: 0,
      rent: 0, fees: 0, savings: 0, other: 0, includeDebt: true, dailyNeed: 0 },
    weekly: []
  };
}

export function localDay(time: number, shift: number = 0): number {
  const d = new Date(time);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + shift).getTime();
}

export function shortDay(time: number): string {
  const d = new Date(time);
  return (d.getMonth() + 1) + '月' + d.getDate() + '日';
}

export function nextPayday(today: number, day: number): number {
  const date = new Date(today);
  const month = date.getMonth() + (date.getDate() >= day ? 1 : 0);
  const max = new Date(date.getFullYear(), month + 1, 0).getDate();
  const result = new Date(date.getFullYear(), month, Math.min(max, day)).getTime();
  return result > today ? result : new Date(date.getFullYear(), month + 1, day).getTime();
}

function cents(amount: number): number {
  return Math.round(amount * 100);
}

export function moneyInput(value: string): number {
  if (value === '') return 0;
  if (!/^\d{1,10}(\.\d{0,2})?$/.test(value)) return -1;
  return cents(Number(value)) / 100;
}

// 一次遍历。手动余额按全部账本累计，本周分类只看当前账本；不提前扣未来的账单。
export function planActivity(bills: PlanBill[], plan: CampusBudget, ledgerId: number,
  defaultId: number, date: number): PlanActivity {
  const today = localDay(date);
  const tomorrow = localDay(today, 1);
  const start = localDay(today, -((new Date(today).getDay() + 6) % 7));
  const since = plan.cycle.since || today;
  const amounts = new Map<string, number>();
  const limits = new Map<string, number>();
  let sinceNet = 0;
  let todayNet = 0;
  let weekSpent = 0;
  for (const item of plan.weekly) {
    if (item.ledgerId !== ledgerId) continue;
    amounts.set(item.category, 0);
    limits.set(item.category, cents(item.amount));
  }
  for (const bill of bills) {
    if (bill.date >= tomorrow || (bill.date < start && bill.date < since)) continue;
    const amount = cents(bill.amount);
    // 手头现金跟随实际收付变化；内部转账与仅登记往来的 AA 项目不改变合计。
    const net = bill.noBalanceEffect || bill.txnType === TXN_TRANSFER ? 0 :
      Math.round(sourceAccountDelta(bill.type, bill.txnType, bill.amount) * 100);
    if (bill.date >= since) sinceNet += net;
    if (bill.date >= today) todayNet += net;
    if (bill.date < start || (bill.ledgerId ?? defaultId) !== ledgerId || !countsAsExpense(bill.type, bill.txnType)) continue;
    weekSpent += amount;
    const category = bill.category || '其他';
    amounts.set(category, (amounts.get(category) || 0) + amount);
  }
  const rows: WeekRow[] = [];
  amounts.forEach((spent: number, category: string) => {
    const limit = limits.get(category) || 0;
    rows.push({ category, spent: spent / 100, limit: limit / 100, ratio: limit ? spent / limit : 0 });
  });
  rows.sort((a: WeekRow, b: WeekRow) => Number(b.limit > 0) - Number(a.limit > 0) ||
    b.ratio - a.ratio || b.spent - a.spent);
  return { start, end: today, sinceNet: sinceNet / 100, todayNet: todayNet / 100, weekSpent: weekSpent / 100, rows };
}

export function isDue(credit: PlanCredit, payday: number): boolean {
  return credit.debt > 0 && credit.dueDate > 0 && localDay(credit.dueDate) <= payday;
}

export function cashSummary(cycle: CashCycle, accounts: PlanAccount[], credits: PlanCredit[],
  date: number, net: number): CashSummary {
  let balance = cents(cycle.balance) + cents(net) - cents(cycle.baseline);
  let missing = false;
  if (cycle.accounts.length > 0) {
    balance = 0;
    for (const name of cycle.accounts) {
      const account = accounts.find((item: PlanAccount) => item.name === name);
      if (account) balance += cents(account.amount);
      else missing = true;
    }
  }
  const days = cycle.payday > 0 ? Math.max(0, daysToGoal(new Date(date), new Date(cycle.payday))) : 0;
  let debt = 0;
  if (cycle.includeDebt) {
    for (const credit of credits) {
      if (isDue(credit, cycle.payday)) debt += cents(credit.debt);
    }
  }
  const reserved = cents(cycle.rent) + cents(cycle.fees) + cents(cycle.savings) + cents(cycle.other) + debt;
  const available = balance - reserved;
  return { days, balance: balance / 100, reserved: reserved / 100, debt: debt / 100, available: available / 100,
    daily: days > 0 && !missing ? Math.max(0, Math.floor(available / days)) / 100 : 0, missing };
}

export function coverageText(available: number, days: number, dailyNeed: number, purchase: number = 0): string {
  if (days <= 0) return '请更新到账日';
  const left = cents(available) - cents(purchase) - days * cents(dailyNeed);
  if (left < 0) return '还差 ¥' + (-left / 100).toFixed(2);
  if (left === 0) return '刚好够用';
  return '预计剩 ¥' + (left / 100).toFixed(2);
}

export function weeklyText(row: WeekRow): string {
  if (!row.limit) return '未设上限';
  const left = cents(row.limit) - cents(row.spent);
  if (left === 0) return '已用完';
  return (left < 0 ? '超出 ¥' : '剩余 ¥') + (Math.abs(left) / 100).toFixed(2);
}

export function readBudget(raw: string): CampusBudget {
  if (!raw) return emptyBudget();
  const plan = JSON.parse(raw) as CampusBudget;
  const c = plan.cycle;
  if (c && c.dailyNeed === undefined) c.dailyNeed = 0;
  if (!c || !Array.isArray(c.accounts) || !Array.isArray(plan.weekly) ||
    ![c.payday, c.balance, c.since, c.baseline, c.rent, c.fees, c.savings, c.other, c.dailyNeed].every((v: number) => Number.isFinite(v)) ||
    c.payday < 0 || !Number.isFinite(new Date(c.payday).getTime()) ||
    c.since < 0 || !Number.isFinite(new Date(c.since).getTime()) || c.dailyNeed < 0 ||
    c.rent < 0 || c.fees < 0 || c.savings < 0 || c.other < 0 || typeof c.includeDebt !== 'boolean' ||
    !c.accounts.every((name: string) => typeof name === 'string' && name.length > 0) ||
    new Set<string>(c.accounts).size !== c.accounts.length ||
    !plan.weekly.every((limit: WeeklyLimit) => typeof limit.category === 'string' &&
      Number.isFinite(limit.ledgerId) && Number.isFinite(limit.amount) && limit.amount > 0)) {
    throw new Error('生活费计划格式不正确');
  }
  return plan;
}
