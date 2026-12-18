import { describe, expect, it } from '@ohos/hypium';
import { accountNetCents, amountInCents, linkLegacySplits, totalBalance, BalanceRow, FlowBill, SplitRecord, applyBalance, splitDebts,
  splitShares, pendingTotals } from '../main/ets/common/CampusFlows';
import { emptyBudget, planActivity } from '../main/ets/common/CampusBudget';

export default function campusFlowsTest() {
  describe('CampusFlows', () => {
    it('moneyRequiresWholeCents', 0, () => {
      expect(amountInCents(' 7.05 ')).assertEqual(705);
      expect(amountInCents('0.009')).assertEqual(-1);
      expect(amountInCents('9abc')).assertEqual(-1);
      expect(amountInCents('1e3')).assertEqual(-1);
      expect(amountInCents('-0.5')).assertEqual(-1);
    });
    it('sharesConserveEveryCent', 0, () => {
      const names = ['小杨', '小林', '小李'];
      for (let cents = 1; cents <= 1000; cents++) {
        const shares = splitShares(names, names[0], cents, []);
        let total = 0;
        for (const m of shares) total += Math.round(m.share * 100);
        expect(total).assertEqual(cents);
      }
      expect(splitShares(names, names[0], 100, ['0.111', '0', '0.89']).length).assertEqual(0);
    });
    it('onlyRegisterMySideOfAA', 0, () => {
      const names = ['小明', '小周', '我'];
      const record: SplitRecord = {
        id: 1, title: '聚餐', total: 100, date: 1, settled: false, payer: '小明',
        members: splitShares(names, '小明', 10000, [])
      };
      const owe = splitDebts(record, '我');
      expect(owe.length).assertEqual(1);
      expect(owe[0].lending).assertEqual(false);
      expect(owe[0].amount).assertEqual(33.33);
      expect(owe[0].name).assertEqual('小明');
      const collect = splitDebts(record, '小明');
      expect(collect.length).assertEqual(2);
      expect(collect[0].lending).assertEqual(true);
      expect(splitDebts(record, '未参与').length).assertEqual(0);
    });
    it('transferDeletionAndRestoreConserveAssets', 0, () => {
      const rows: BalanceRow[] = [{ name: '微信', amount: 5 }, { name: '校园卡', amount: 0 }];
      const transfer: FlowBill = { id: 1, name: '充值', date: 1, amount: 20.01, source: '微信',
        transferTo: '校园卡', type: '支出', txnType: 'transfer' };
      applyBalance(rows, transfer, 1);
      expect(rows[0].amount).assertEqual(-15.01);
      expect(rows[1].amount).assertEqual(20.01);
      applyBalance(rows, transfer, -1);
      expect(rows[0].amount).assertEqual(5);
      expect(rows[1].amount).assertEqual(0);
      applyBalance(rows, transfer, 1);
      expect(rows[1].amount).assertEqual(20.01);
    });
    it('samePersonSeparatedByLedgerAndDirection', 0, () => {
      const rows: FlowBill[] = [
        { id: 1, name: '午餐', date: 1, type: '支出', amount: 15.25, source: '微信', counterparty: '王', txnType: 'lend',
          noBalanceEffect: true },
        { id: 2, name: '收回', date: 3, type: '收入', amount: 5.15, source: '微信', counterparty: '王', txnType: 'repay' },
        { id: 3, name: '借入', date: 2, type: '收入', amount: 3, source: '微信', counterparty: '王', txnType: 'borrow' },
        { id: 4, name: '借入', date: 4, type: '收入', amount: 8, source: '微信', counterparty: '王', txnType: 'borrow', ledgerId: 2 },
        { id: 5, name: '归还', date: 5, type: '支出', amount: 2, source: '微信', counterparty: '王', txnType: 'repay', ledgerId: 2 }
      ];
      const summary = pendingTotals(rows, false);
      expect(summary.people.length).assertEqual(0);
      const result = pendingTotals(rows, true);
      expect(result.people.length).assertEqual(2);
      expect(summary.receivable).assertEqual(10.1);
      expect(summary.payable).assertEqual(9);
      expect(result.people[0].payable).assertEqual(3);
      expect(result.people[0].entries[0].id).assertEqual(2);
      const assets: BalanceRow[] = [];
      applyBalance(assets, rows[0], 1);
      applyBalance(assets, rows[0], -1);
      expect(assets.length).assertEqual(0);
    });
    it('calibrationAndTotalsUseCents', 0, () => {
      const rows: FlowBill[] = [
        { id: 1, date: 1, name: '转账', source: '微信', transferTo: '校园卡', amount: 12.34, type: '支出', txnType: 'transfer' },
        { id: 2, date: 2, name: '晚饭', source: '微信', amount: 10.01, type: '支出' },
        { id: 3, date: 3, name: 'AA', source: '微信', amount: 22.11, type: '支出', txnType: 'lend', noBalanceEffect: true }
      ];
      const funds: BalanceRow[] = [];
      for (const row of rows) applyBalance(funds, row, 1);
      const net = accountNetCents(rows);
      expect(net.get('微信')).assertEqual(-2235);
      expect(net.get('校园卡')).assertEqual(1234);
      expect(totalBalance(funds)).assertEqual(-10.01);
    });
    it('legacySplitAssociationRequiresMatchingDetails', 0, () => {
      const split: SplitRecord = { id: 9, date: 1, title: '活动', total: 40, payer: '我', settled: false,
        members: splitShares(['我', '小杨'], '我', 4000, []) };
      const bills: FlowBill[] = [
        { id: 1, name: 'AA·活动', source: '现金', date: 1, amount: 20, counterparty: '小杨', type: '支出', txnType: 'lend' },
        { id: 2, name: 'AA·活动', source: '现金', date: 1, amount: 19, counterparty: '小杨', type: '支出', txnType: 'lend' }
      ];
      expect(linkLegacySplits(bills, [split])).assertEqual(true);
      expect(linkLegacySplits(bills, [split])).assertEqual(false);
      expect(bills[0].splitId).assertEqual(9);
      expect(bills[0].noBalanceEffect).assertEqual(true);
      expect(bills[1].splitId === undefined).assertEqual(true);
      expect(split.posted).assertEqual(true);
    });
    it('cashAndConsumptionAreDifferent', 0, () => {
      const today = new Date(2026, 11, 14).getTime();
      const budget = emptyBudget();
      budget.cycle.since = today;
      const result = planActivity([
        { date: today, type: '支出', category: '餐饮', amount: 15 },
        { date: today, type: '收入', category: '借入', amount: 10, txnType: 'borrow' },
        { date: today, type: '支出', category: '垫付', amount: 50, txnType: 'lend', noBalanceEffect: true },
        { date: today, type: '支出', category: '转账', amount: 100, txnType: 'transfer' },
        { date: today, type: '支出', category: '还款', amount: 1.2, txnType: 'repay' }
      ], budget, 1, 1, today);
      expect(result.weekSpent).assertEqual(15);
      expect(result.sinceNet).assertEqual(-6.2);
    });
  });
}
