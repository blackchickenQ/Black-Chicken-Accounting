import { describe, it, expect } from '@ohos/hypium';
import { PlanAccount, PlanCredit, PlanBill, cashSummary, emptyBudget, localDay,
  moneyInput, nextPayday, planActivity, readBudget, weeklyText, coverageText } from '../main/ets/common/CampusBudget';

export default function campusBudgetTest() {
  describe('CampusBudget', () => {
    const today = new Date(2026, 11, 31).getTime();
    const pay = localDay(today, 5);
    const funds: PlanAccount[] = [
      { name: '微信', amount: 362.15 }, { name: '校园卡', amount: 100 }, { name: '定期', amount: 2000 }
    ];
    const debts: PlanCredit[] = [
      { name: '逾期', debt: 50, dueDate: localDay(today, -1) },
      { name: '到账当天', debt: 40, dueDate: pay + 3600000 },
      { name: '未设日期', debt: 80, dueDate: 0 },
      { name: '下期', debt: 60, dueDate: localDay(pay, 1) }
    ];
    it('cashAfterBillsAndSavings', 0, () => {
      const c = emptyBudget().cycle;
      c.payday = pay;
      c.accounts = ['微信', '校园卡'];
      c.rent = 150;
      c.fees = 20;
      c.savings = 50;
      c.other = 2.12;
      const result = cashSummary(c, funds, debts, today, -260);
      expect(result.days).assertEqual(5);
      expect(result.balance).assertEqual(462.15);
      expect(result.debt).assertEqual(90);
      expect(result.available).assertEqual(150.03);
      expect(result.daily).assertEqual(30);
      c.includeDebt = false;
      expect(cashSummary(c, funds, debts, today, 0).available).assertEqual(240.03);
    });
    it('expiredAndMissingAccounts', 0, () => {
      const c = emptyBudget().cycle;
      c.payday = pay;
      c.accounts = ['微信', '已删除'];
      expect(cashSummary(c, funds, [], today, 0).missing).assertEqual(true);
      expect(cashSummary(c, funds, [], today, 0).daily).assertEqual(0);
      c.accounts = ['微信'];
      expect(cashSummary(c, funds, [], pay, 0).days).assertEqual(0);
      expect(cashSummary(c, funds, [], localDay(pay, 1), 0).daily).assertEqual(0);
    });
    it('shortfallIsNotSpendingMoney', 0, () => {
      const c = emptyBudget().cycle;
      c.payday = pay;
      c.balance = 30;
      c.rent = 50;
      expect(cashSummary(c, [], [], today, 0).daily).assertEqual(0);
      expect(cashSummary(c, [], [], today, 0).available).assertEqual(-20);
    });
    it('manualBalanceDoesNotDoubleCount', 0, () => {
      const p = emptyBudget();
      p.cycle.payday = pay;
      p.cycle.since = today;
      p.cycle.balance = 500;
      const rows: PlanBill[] = [
        { type: '支出', date: today, amount: 30, category: '餐饮' },
        { type: '支出', date: today - 1, amount: 50, category: '出行' }
      ];
      p.cycle.baseline = planActivity(rows, p, 1, 1, today).todayNet;
      rows.push({ type: '收入', date: today + 1000, amount: 10, category: '其他', ledgerId: 2 });
      rows.push({ type: '支出', date: localDay(today, 1), amount: 32.01, category: '餐饮' });
      const now = planActivity(rows, p, 1, 1, today);
      expect(cashSummary(p.cycle, [], [], today, now.sinceNet).balance).assertEqual(510);
      const tomorrow = planActivity(rows, p, 2, 1, localDay(today, 1));
      expect(cashSummary(p.cycle, [], [], tomorrow.end, tomorrow.sinceNet).balance).assertEqual(477.99);
    });
    it('weeklyLimitsByLedgerMondayThroughSunday', 0, () => {
      const p = emptyBudget();
      p.weekly = [{ ledgerId: 1, category: '餐饮', amount: 100 }, { ledgerId: 2, category: '餐饮', amount: 300 }];
      const bills: PlanBill[] = [
        { type: '支出', date: localDay(today, -3), amount: 80, category: '餐饮' },
        { type: '支出', date: localDay(today, -4), amount: 15, category: '餐饮' },
        { type: '支出', date: localDay(today, 3), amount: 21.05, category: '餐饮' },
        { type: '支出', date: today, amount: 2.50, category: '餐饮', ledgerId: 2 },
        { type: '收入', date: today, amount: 1000, category: '餐饮' }
      ];
      const now = planActivity(bills, p, 1, 1, today);
      expect(now.weekSpent).assertEqual(80);
      expect(now.rows[0].ratio).assertEqual(0.8);
      expect(weeklyText(now.rows[0])).assertEqual('剩余 ¥20.00');
      const sunday = planActivity(bills, p, 1, 1, localDay(today, 3));
      expect(weeklyText(sunday.rows[0])).assertEqual('超出 ¥1.05');
      const monday = planActivity(bills, p, 1, 1, localDay(today, 4));
      expect(monday.rows[0].spent).assertEqual(0);
      expect(monday.rows[0].limit).assertEqual(100);
      expect(planActivity(bills, p, 2, 1, today).rows[0].limit).assertEqual(300);
    });
    it('nextPaydayAndInput', 0, () => {
      expect(nextPayday(today, 1)).assertEqual(new Date(2027, 0, 1).getTime());
      expect(nextPayday(today, 15)).assertEqual(new Date(2027, 0, 15).getTime());
      expect(moneyInput('0.09')).assertEqual(0.09);
      expect(moneyInput('-1')).assertEqual(-1);
      expect(moneyInput('38.888')).assertEqual(-1);
      expect(moneyInput('')).assertEqual(0);
    });
    it('forecastBeforeAndAfterPurchase', 0, () => {
      expect(coverageText(300, 10, 25)).assertEqual('预计剩 ¥50.00');
      expect(coverageText(300, 10, 25, 50)).assertEqual('刚好够用');
      expect(coverageText(300, 10, 25, 50.01)).assertEqual('还差 ¥0.01');
      expect(coverageText(300, 0, 25)).assertEqual('请更新到账日');
    });
    it('roundTrip', 0, () => {
      const p = emptyBudget();
      p.cycle.accounts = ['校园卡'];
      p.cycle.payday = pay;
      p.weekly.push({ ledgerId: 2, category: '日常', amount: 78.12 });
      const restored = readBudget(JSON.stringify(p));
      expect(restored.weekly[0].amount).assertEqual(78.12);
      expect(restored.cycle.accounts[0]).assertEqual('校园卡');
    });
  });
}
