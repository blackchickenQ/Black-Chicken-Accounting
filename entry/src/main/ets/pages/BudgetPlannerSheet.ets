import { SegmentButtonV2ItemOptions } from '@kit.ArkUI';
import { AppSegment } from '../common/AppSegment';
import { BrandSignals } from '../common/V2Signals';
import { PRESS_FEEDBACK } from '../common/Motion';
import { CampusBudget, CashCycle, WeeklyLimit, CashSummary, PlanAccount, PlanCredit, PlanActivity,
  cashSummary, coverageText, nextPayday, shortDay, isDue, moneyInput, emptyBudget, localDay } from '../common/CampusBudget';

@ComponentV2
export struct BudgetPlannerSheet {
  @Local theme: BrandSignals = BrandSignals.connect();
  @Require @Param original: CampusBudget;
  @Require @Param activity: PlanActivity;
  @Param accounts: PlanAccount[] = [];
  @Param credits: PlanCredit[] = [];
  @Param categories: string[] = [];
  @Param ledgerId: number = 0;
  @Param ledgerName: string = '';
  @Param weekly: boolean = false;
  @Param commit: (next: CampusBudget) => Promise<boolean> = async (): Promise<boolean> => false;
  @Param close: () => void = () => {};
  @Local payday: number = 0;
  @Local manual: boolean = true;
  @Local selected: string[] = [];
  @Local cash: string = '';
  @Local rent: string = '';
  @Local fees: string = '';
  @Local savings: string = '';
  @Local dailyNeed: string = '';
  @Local other: string = '';
  @Local includeDebt: boolean = true;
  @Local names: string[] = [];
  @Local limits: string[] = [];
  @Local busy: boolean = false;
  @Local warning: string = '';
  @Local resetConfirm: boolean = false;
  private loadedDay: number = 0;
  private sourceModes: SegmentButtonV2ItemOptions[] = [{ text: '按账户余额' }, { text: '手动填余额' }];

  private selectAccounts(): void {
    this.selected = this.accounts.map((account: PlanAccount) => account.name);
  }

  private changeSource(index: number): void {
    this.manual = index === 1;
    if (!this.manual && !this.selected.length) this.selectAccounts();
  }

  private initial(value: number): string {
    return value ? String(value) : '';
  }

  aboutToAppear(): void {
    const c = this.original.cycle;
    this.loadedDay = this.activity.end;
    this.payday = c.payday > this.loadedDay ? c.payday :
      nextPayday(this.loadedDay, c.payday > 0 ? new Date(c.payday).getDate() : 1);
    const existing = c.payday > 0;
    this.selected = this.accounts.map((account: PlanAccount) => account.name)
      .filter((name: string) => !existing || c.accounts.includes(name));
    this.manual = !this.accounts.length || (existing && !c.accounts.length);
    if (existing && !c.accounts.length) {
      const current = cashSummary(c, this.accounts, this.credits, this.loadedDay, this.activity.sinceNet);
      this.cash = current.balance.toFixed(2);
    }
    this.rent = this.initial(c.rent);
    this.fees = this.initial(c.fees);
    this.savings = this.initial(c.savings);
    this.dailyNeed = this.initial(c.dailyNeed);
    this.other = this.initial(c.other);
    this.includeDebt = c.includeDebt;
    const previous = this.original.weekly.filter((item: WeeklyLimit) => item.ledgerId === this.ledgerId);
    const all = new Set<string>(this.categories);
    for (const row of this.activity.rows) all.add(row.category);
    for (const limit of previous) all.add(limit.category);
    this.names = Array.from(all);
    this.limits = this.names.map((name: string) => {
      const found = previous.find((limit: WeeklyLimit) => limit.category === name);
      return found ? String(found.amount) : '';
    });
  }

  @Computed get draft(): CashCycle {
    return {
      payday: this.payday, accounts: this.manual ? [] : this.selected.slice(),
      balance: this.manual ? moneyInput(this.cash) : 0,
      since: this.loadedDay, baseline: this.activity.todayNet,
      rent: moneyInput(this.rent), fees: moneyInput(this.fees), other: moneyInput(this.other),
      savings: moneyInput(this.savings), includeDebt: this.includeDebt, dailyNeed: moneyInput(this.dailyNeed)
    };
  }

  @Computed get preview(): CashSummary {
    return cashSummary(this.draft, this.accounts, this.credits, this.activity.end, this.activity.todayNet);
  }

  @Computed get dueAccounts(): PlanCredit[] {
    return this.credits.filter((account: PlanCredit) => isDue(account, this.payday));
  }

  @Computed get limitTotal(): number {
    return this.limits.reduce((sum: number, value: string) => sum + Math.max(0, moneyInput(value)), 0);
  }

  private issue(): string {
    if (this.weekly) {
      return this.limits.some((value: string) => moneyInput(value) < 0) ? '请检查分类金额，最多两位小数' : '';
    }
    if (this.payday <= this.activity.end) return '请选择今天之后的到账日';
    if (!this.manual && !this.selected.length) return '请至少选择一个账户';
    if (this.manual && !this.cash) return '请填写现在手头的余额';
    const c = this.draft;
    if ([c.balance, c.rent, c.fees, c.other, c.savings, c.dailyNeed].some((amount: number) => amount < 0)) {
      return '金额须为非负数，最多两位小数';
    }
    if (this.preview.missing) return '账户有变化，请重新选择';
    return '';
  }

  private async save(reset: boolean): Promise<void> {
    if (this.busy) return;
    if (this.activity.end !== this.loadedDay || this.loadedDay !== localDay(Date.now())) {
      this.warning = '日期已变化，请关闭后重新核对';
      return;
    }
    this.warning = reset ? '' : this.issue();
    if (this.warning) return;
    const plan: CampusBudget = { cycle: this.original.cycle, weekly: this.original.weekly.slice() };
    if (this.weekly) {
      plan.weekly = plan.weekly.filter((item: WeeklyLimit) => item.ledgerId !== this.ledgerId);
      this.names.forEach((category: string, index: number) => {
        const amount = moneyInput(this.limits[index]);
        if (amount > 0) plan.weekly.push({ ledgerId: this.ledgerId, category, amount });
      });
    } else {
      plan.cycle = reset ? emptyBudget().cycle : this.draft;
    }
    this.busy = true;
    const success = await this.commit(plan);
    if (success) {
      this.close();
    } else {
      this.busy = false;
      this.warning = '保存失败，输入已保留，请重试';
    }
  }

  private pickDate(): void {
    this.getUIContext().showDatePickerDialog({
      start: new Date(localDay(this.loadedDay, 1)),
      end: new Date(2100, 11, 31),
      selected: new Date(this.payday),
      onDateAccept: (date: Date) => { this.payday = localDay(date.getTime()); }
    });
  }

  @Builder
  Heading(label: string) {
    Text(label).fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
      .margin({ top: 6 })
  }

  @Builder
  Note(label: string) {
    Text(label).fontSize(13).lineHeight(20).fontColor($r('app.color.text_secondary'))
  }

  @Builder
  AmountField(label: string, value: string, change: (input: string) => void) {
    Row({ space: 10 }) {
      Text(label).layoutWeight(1).fontSize(15).fontColor($r('app.color.text_primary')).maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      TextInput({ text: value, placeholder: '¥ 0.00' }).width('48%').height(44)
        .textAlign(TextAlign.End).type(InputType.NUMBER_DECIMAL)
        .backgroundColor($r('app.color.bg_main')).fontColor($r('app.color.text_primary'))
        .borderRadius(13).accessibilityText(label + '，元').onChange(change)
    }.width('100%')
  }

  @Builder
  DateShortcut(label: string, target: number) {
    Button(label).layoutWeight(1).height(40).fontSize(14)
      .fontColor(this.payday === target ? Color.White : $r('app.color.text_primary'))
      .backgroundColor(this.payday === target ? this.theme.deep : $r('app.color.bg_main'))
      .animation({ duration: 200, curve: Curve.EaseOut })
      .onClick(() => {
        this.getUIContext().animateTo({ duration: 200, curve: Curve.EaseOut }, () => {
          this.payday = target;
        });
      })
  }

  @Builder
  CycleFields() {
    this.Heading('下次生活费什么时候到？')
    Row() {
      SymbolGlyph($r('sys.symbol.calendar')).fontSize(18).fontColor([this.theme.main])
      Text(new Date(this.payday).getFullYear() + '年' + shortDay(this.payday))
        .fontSize(17).fontColor($r('app.color.text_primary')).margin({ left: 10 }).layoutWeight(1)
      Text('改日期  ›').fontSize(14).fontColor(this.theme.main)
    }.width('100%').height(46).attributeModifier(PRESS_FEEDBACK).onClick(() => { this.pickDate(); })
    Row({ space: 8 }) {
      this.DateShortcut('7 天后', localDay(this.loadedDay, 7))
      this.DateShortcut('下月 1 日', nextPayday(this.loadedDay, 1))
      this.DateShortcut('下个 15 日', nextPayday(this.loadedDay, 15))
    }.width('100%')
    if (this.original.cycle.payday > 0 && this.original.cycle.payday <= this.loadedDay) {
      this.Note('上期已结束，已按原到账日预选下一次。请核对余额和待付款项。')
    } else {
      this.Note('算到到账前一天。到期核对余额，不自动记收入。')
    }
    Row({ space: 8 }) {
      Text('现在有多少钱能用？').fontSize(17).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary')).layoutWeight(1)
      if (!this.manual && this.selected.length < this.accounts.length) {
        Button('全选', { buttonStyle: ButtonStyleMode.TEXTUAL }).height(36).fontSize(14)
          .fontColor(this.theme.main).accessibilityText('选中所有生活费账户')
          .onClick(() => { this.selectAccounts(); })
      }
    }.width('100%').constraintSize({ minHeight: 36 })
    if (this.accounts.length) {
      AppSegment({
        items: this.sourceModes, selected: this.manual ? 1 : 0, trackColor: $r('app.color.bg_main'),
        segmentHeight: 46, segmentRadius: 23, itemHeight: 40, itemRadius: 20, labelSize: 15,
        onSelect: (index: number) => { this.changeSource(index); }
      })
    }
    if (this.manual) {
      this.AmountField('手头余额', this.cash, (v: string) => { this.cash = v; })
      this.Note('填此刻的总余额。保存后按所有账本的新增收支更新，补记或修改今天以前的账单不会影响它。')
    } else {
      ForEach(this.accounts, (account: PlanAccount) => {
        Row({ space: 10 }) {
          SymbolGlyph(this.selected.includes(account.name) ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.circle'))
            .fontSize(22).fontColor([this.selected.includes(account.name) ? this.theme.main : $r('app.color.text_secondary')])
          Text(account.name).fontSize(15).layoutWeight(1).fontColor($r('app.color.text_primary'))
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('¥' + account.amount.toFixed(2)).fontSize(16).fontColor($r('app.color.text_primary'))
            .constraintSize({ maxWidth: '55%' }).maxLines(1).minFontSize(11).maxFontSize(16)
        }.width('100%').constraintSize({ minHeight: 44 }).attributeModifier(PRESS_FEEDBACK)
          .accessibilityGroup(true).accessibilityDescription(this.selected.includes(account.name) ? '已计入' : '未计入')
          .onClick(() => {
            this.selected = this.selected.includes(account.name) ?
              this.selected.filter((name: string) => name !== account.name) : [...this.selected, account.name];
          })
      }, (account: PlanAccount) => JSON.stringify(account))
      this.Note('只勾选能用于生活费的账户。余额来自「财富」里的记录，不会读取银行卡或支付软件。')
    }
    this.Heading('一天通常要花多少？')
    this.AmountField('日常开销（选填）', this.dailyNeed, (v: string) => { this.dailyNeed = v; })
    this.Note('比如三餐和通勤。按这个金额估算能否撑到到账，不包含下面单独预留的钱。')
    this.Heading('哪些钱还不能动？')
    this.Note('只填还未支付、仍在余额里的钱。支付后把对应金额改小或清零，避免重复预留。')
    this.AmountField('房租 / 住宿', this.rent, (v: string) => { this.rent = v; })
    this.AmountField('话费 / 水电', this.fees, (v: string) => { this.fees = v; })
    this.AmountField('想存下的钱', this.savings, (v: string) => { this.savings = v; })
    this.AmountField('其他待付', this.other, (v: string) => { this.other = v; })
    Row() {
      Text('预留到期还款').fontSize(15).fontColor($r('app.color.text_primary')).layoutWeight(1)
      Toggle({ type: ToggleType.Switch, isOn: this.includeDebt }).selectedColor(this.theme.main)
        .accessibilityText('预留到期还款').onChange((v: boolean) => { this.includeDebt = v; })
    }.width('100%')
    if (this.includeDebt) {
      this.Note('含已逾期和到账日当天到期的信用欠款。未设还款日的欠款请填到其他待付。')
      ForEach(this.dueAccounts, (account: PlanCredit) => {
        Text(account.name + ' · ' + shortDay(account.dueDate) + '   ¥' + account.debt.toFixed(2))
          .fontSize(14).fontColor($r('app.color.text_primary'))
      }, (account: PlanCredit) => JSON.stringify(account))
    }
    this.Note('仅做规划，不会转账、记账或改动月预算和存钱目标。')
    if (this.original.cycle.payday > 0) {
      Button(this.resetConfirm ? '再次点击确认停用' : '停用到账前计划')
        .height(44).width('100%').backgroundColor($r('app.color.bg_main')).fontColor($r('app.color.expense_tag_text'))
        .onClick(() => {
          if (this.resetConfirm) this.save(true);
          else this.resetConfirm = true;
        })
    }
  }

  @Builder
  WeekFields() {
    this.Heading(this.ledgerName + ' · 每周分类上限')
    this.Note('周一到周日，每周沿用。留空或填 0 取消该分类上限。它只用于提醒，不会再从生活费里扣钱。')
    ForEach(this.names, (name: string, index: number) => {
      this.AmountField(name, this.limits[index], (value: string) => {
        const next = this.limits.slice();
        next[index] = value;
        this.limits = next;
      })
    }, (name: string) => name)
  }

  build() {
    Column({ space: 10 }) {
      Text(this.weekly ? '分配周预算' : '规划到下次到账')
        .fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
        .width('100%').padding({ right: 38, top: 20, bottom: 6 })
      Scroll() {
        Column({ space: 12 }) {
          if (this.weekly) {
            this.WeekFields()
          } else {
            this.CycleFields()
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 12 })
      }.layoutWeight(1).width('100%').scrollBar(BarState.Auto)
      Divider().color($r('app.color.border_color'))
      if (this.warning && (this.issue().length > 0 || this.warning.includes('失败') || this.warning.includes('日期已变化'))) {
        Text(this.issue() || this.warning).fontSize(14).fontColor($r('app.color.expense_tag_text'))
          .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
      }
      if (this.weekly) {
        Text('每周已分配 ¥' + this.limitTotal.toFixed(2)).fontSize(17).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
      } else if (this.issue() === '') {
        Text('预留 ¥' + this.preview.reserved.toFixed(2) + '  ·  ' + this.preview.days + ' 天' +
          (this.draft.dailyNeed > 0 ? '  ·  ' + coverageText(this.preview.available, this.preview.days, this.draft.dailyNeed) : ''))
          .fontSize(13).fontColor($r('app.color.text_secondary'))
        Text(this.preview.available < 0 ? '还差 ¥' + (-this.preview.available).toFixed(2) :
          '可动用 ¥' + this.preview.available.toFixed(2) + '  ·  日均 ¥' + this.preview.daily.toFixed(2))
          .fontWeight(FontWeight.Bold).fontSize(17).fontColor($r('app.color.text_primary'))
      }
      Button(this.busy ? '保存中…' : '保存计划').height(48).width('100%')
        .backgroundColor(this.theme.deep).fontColor(Color.White)
        .onClick(() => { this.save(false); })
    }.width('100%').height('100%').constraintSize({ maxWidth: 600 }).padding({ left: 20, right: 20, bottom: 20 })
      .alignItems(HorizontalAlign.Start).enabled(!this.busy)
  }
}
