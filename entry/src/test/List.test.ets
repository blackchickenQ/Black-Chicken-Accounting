import campusFlowsTest from './CampusFlows.test';
import localUnitTest from './LocalUnit.test';
import livingPlanTest from './LivingPlan.test';
import campusBudgetTest from './CampusBudget.test';

export default function testsuite() {
  localUnitTest();
  livingPlanTest();
  campusBudgetTest();
  campusFlowsTest();
}
