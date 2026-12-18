// 只读的生活费试算。预算仍以账本、月份为单位，金额运算统一到分。
export interface LivingPlan {
  current: boolean;
  daysLeft: number;
  remaining: number;
  todayLeft: number;
  used: number;
}

export function livingPlan(year: number, month: number, day: Date, budget: number,
  expense: number, todayExpense: number): LivingPlan {
  const current = year === day.getFullYear() && month === day.getMonth() + 1;
  const daysLeft = current ? new Date(year, month, 0).getDate() - day.getDate() + 1 : 0;
  const limit = Math.round(budget * 100);
  const spent = Math.round(expense * 100);
  const today = Math.round(todayExpense * 100);
  const remaining = limit - spent;
  // 恢复今天开始时的额度，平均分配后再扣今天实际支出，避免重复扣减。
  const allowance = daysLeft > 0 && limit > 0 ? Math.floor((remaining + today) / daysLeft) : 0;
  return {
    current, daysLeft,
    remaining: remaining / 100,
    todayLeft: Math.max(0, allowance - today) / 100,
    used: limit > 0 ? Math.min(100, Math.max(0, spent * 100 / limit)) : 0
  };
}

export function budgetAfterReserve(amount: string, reserve: string): number {
  const money = /^\d{1,12}(\.\d{0,2})?$/;
  if (!money.test(amount) || (reserve !== '' && !money.test(reserve))) return 0;
  return Math.max(0, Math.round(Number(amount) * 100) - Math.round(Number(reserve) * 100)) / 100;
}

// 用本地日历计算天数，跨夏令时时不受每天小时数变化的影响。
export function daysToGoal(now: Date, deadline: Date): number {
  const start = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
  const end = Date.UTC(deadline.getFullYear(), deadline.getMonth(), deadline.getDate());
  return (end - start) / 86400000;
}

// 从今天存到截止日，首尾都算一天。以分为单位向上取整，避免最后一天差几分钱。
export function dailyGoalAmount(target: number, saved: number, daysLeft: number): number {
  if (!Number.isFinite(target) || !Number.isFinite(saved) || !Number.isInteger(daysLeft) ||
    target <= 0 || saved < 0 || daysLeft < 0) return 0;
  const cents = Math.max(0, Math.round(target * 100) - Math.round(saved * 100));
  return Math.ceil(cents / (daysLeft + 1)) / 100;
}

// 目标金额在“元”和“万元”间切换时，保留同一笔钱的分值。
export function convertGoalUnit(value: string, toWan: boolean): string {
  if (!value.trim()) return '';
  const amount = Number(value);
  if (!Number.isFinite(amount) || amount < 0) return value;
  const cents = Math.round(amount * (toWan ? 100 : 1000000));
  return String(cents / (toWan ? 1000000 : 100));
}
