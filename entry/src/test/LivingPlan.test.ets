import { describe, it, expect } from '@ohos/hypium';
import { budgetAfterReserve, convertGoalUnit, dailyGoalAmount, daysToGoal, livingPlan } from '../main/ets/common/LivingPlan';

export default function livingPlanTest() {
  describe('LivingPlan', () => {
    it('deductTodayOnlyOnce', 0, () => {
      const plan = livingPlan(2026, 12, new Date(2026, 11, 12), 1500, 530, 30);
      expect(plan.daysLeft).assertEqual(20);
      expect(plan.remaining).assertEqual(970);
      expect(plan.todayLeft).assertEqual(20);
    });
    it('lastDayOfLeapMonth', 0, () => {
      const plan = livingPlan(2024, 2, new Date(2024, 1, 29), 1000, 990.01, 5);
      expect(plan.todayLeft).assertEqual(9.99);
      expect(plan.daysLeft).assertEqual(1);
    });
    it('doNotSpendBeyondBudget', 0, () => {
      const plan = livingPlan(2026, 12, new Date(2026, 11, 11), 100, 101, 1);
      expect(plan.remaining).assertEqual(-1);
      expect(plan.todayLeft).assertEqual(0);
      expect(plan.used).assertEqual(100);
    });
    it('noDailySuggestionForOtherMonths', 0, () => {
      const plan = livingPlan(2025, 12, new Date(2026, 11, 11), 100, 20, 0);
      expect(plan.current).assertEqual(false);
      expect(plan.todayLeft).assertEqual(0);
      expect(plan.remaining).assertEqual(80);
    });
    it('reserveIsOptionalAndInCents', 0, () => {
      expect(budgetAfterReserve('1500', '')).assertEqual(1500);
      expect(budgetAfterReserve('1400.30', '200.10')).assertEqual(1200.2);
      expect(budgetAfterReserve('500', '600')).assertEqual(0);
      expect(budgetAfterReserve('1500abc', '20')).assertEqual(0);
      expect(budgetAfterReserve('10.001', '')).assertEqual(0);
    });
    it('savingsCrossYearBoundary', 0, () => {
      expect(daysToGoal(new Date(2026, 11, 31, 23), new Date(2027, 0, 1))).assertEqual(1);
      expect(daysToGoal(new Date(2026, 11, 31), new Date(2026, 11, 30))).assertEqual(-1);
    });
    it('savingsPreviewIncludesBothDates', 0, () => {
      expect(dailyGoalAmount(240, 0, 29)).assertEqual(8);
      expect(dailyGoalAmount(100.05, 0.05, 2)).assertEqual(33.34);
      expect(dailyGoalAmount(1.1, 1.09, 0)).assertEqual(0.01);
      expect(dailyGoalAmount(30, 31, 3)).assertEqual(0);
      expect(dailyGoalAmount(300, 0, -1)).assertEqual(0);
    });
    it('switchingUnitPreservesMoney', 0, () => {
      expect(convertGoalUnit('1530.01', true)).assertEqual('0.153001');
      expect(convertGoalUnit('0.153001', false)).assertEqual('1530.01');
      expect(convertGoalUnit('', false)).assertEqual('');
    });
  });
}
