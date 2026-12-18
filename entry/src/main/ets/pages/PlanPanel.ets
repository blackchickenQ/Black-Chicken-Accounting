import { BrandSignals } from '../common/V2Signals';
import { MotionCurves, PRESS_FEEDBACK, segmentSwap } from '../common/Motion';
import { WujiCompanion } from './WujiCompanion';
import { CashCycle, CashSummary, PlanActivity, WeekRow, shortDay, weeklyText, moneyInput, coverageText } from '../common/CampusBudget';

@ComponentV2
export struct CashCard {
  @Local theme: BrandSignals = BrandSignals.connect();
  @Require @Param cycle: CashCycle;
  @Require @Param summary: CashSummary;
  @Param visibleMoney: boolean = true;
  @Param receipt: number = 0;
  @Param open: () => void = () => {};
  @Param openWallet: () => void = () => {};
  @Local trying: boolean = false;
  @Local price: string = '';

  private amount(value: number): string {
    return this.visibleMoney ? '¥' + value.toFixed(2) : '¥••••';
  }

  private afterPurchase(): string {
    const amount = moneyInput(this.price);
    if (!this.price) return '只做试算，不会记账';
    if (amount < 0) return '请输入金额，最多两位小数';
    if (this.cycle.dailyNeed > 0) {
      return '买完后按每天 ¥' + this.cycle.dailyNeed.toFixed(2) + ' 算，' +
        coverageText(this.summary.available, this.summary.days, this.cycle.dailyNeed, amount);
    }
    const left = Math.round(this.summary.available * 100) - Math.round(amount * 100);
    if (left < 0) return '买完后还差 ' + this.amount(-left / 100);
    return '买完剩 ' + this.amount(left / 100) + '，日均 ' +
      this.amount(Math.floor(left / this.summary.days) / 100);
  }

  @Builder
  Metric(index: number) {
    Column({ space: 4 }) {
      Text(index === 0 ? (this.cycle.accounts.length ? '所选余额' : '手头余额') : (index === 1 ? '已预留' : '可动用'))
        .fontSize(13).fontColor($r('app.color.text_secondary'))
      Text(this.amount(index === 0 ? this.summary.balance :
        (index === 1 ? this.summary.reserved : Math.max(0, this.summary.available)))).maxLines(1).minFontSize(11).maxFontSize(18)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
    }.alignItems(HorizontalAlign.Start).layoutWeight(1)
  }

  build() {
    Column({ space: 12 }) {
      if (this.cycle.payday === 0) {
        Row({ space: 8 }) {
          Column({ space: 8 }) {
            Text('生活费能用到哪天？').fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
            Text('留好固定开销，算出每日可用。')
              .fontSize(14).fontColor($r('app.color.text_secondary')).lineHeight(22)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          WujiCompanion({ receipt: this.receipt }).width('30%').height(80)
        }.width('100%')
        Button('设置到账日').height(40).fontSize(15).fontColor(this.theme.main)
          .backgroundColor(this.theme.tint).fontWeight(FontWeight.Medium).onClick(() => { this.open(); })
      } else {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.calendar')).fontSize(17).fontColor([this.theme.main])
          Text(shortDay(this.cycle.payday) + (this.summary.days > 0 ? ' 到账 · 还有 ' + this.summary.days + ' 天' : ' · 已到预计日期'))
            .fontSize(14).fontColor($r('app.color.text_primary')).layoutWeight(1)
          Button('调整计划').height(40).fontSize(14).backgroundColor(this.theme.tint).fontColor(this.theme.main)
            .onClick(() => { this.open(); })
        }.width('100%')
        if (this.summary.missing || this.summary.days === 0) {
          Text(this.summary.missing ? '原来的账户有变动' : '生活费到账了吗？')
            .fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text(this.summary.missing ? '请重新勾选能用的账户。' : '核对余额后，选一个新的到账日。')
            .fontSize(14).fontColor($r('app.color.text_secondary'))
          Button(this.summary.missing ? '重新选账户' : '规划下一笔生活费')
            .width('100%').height(44).backgroundColor(this.theme.tint).fontColor(this.theme.main).onClick(() => { this.open(); })
        } else {
          Column({ space: 4 }) {
            Text(this.summary.available < 0 ? '预留后还差' : '从现在起，日均可用')
              .fontSize(15).fontColor($r('app.color.text_secondary'))
            Text(this.amount(this.summary.available < 0 ? -this.summary.available : this.summary.daily))
              .minFontSize(20).maxFontSize(38).maxLines(1).fontWeight(FontWeight.Bold)
              .fontColor(this.summary.available < 0 ? $r('app.color.expense_tag_text') : $r('app.color.text_primary'))
          }.alignItems(HorizontalAlign.Start).width('100%')
          if (this.cycle.dailyNeed > 0 && this.visibleMoney) {
            Text('每天花 ¥' + this.cycle.dailyNeed.toFixed(2) + '，到账前' +
              coverageText(this.summary.available, this.summary.days, this.cycle.dailyNeed))
              .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.theme.main)
          }
          Row({ space: 8 }) {
            this.Metric(0)
            this.Metric(1)
            this.Metric(2)
          }.width('100%')
          Divider().color($r('app.color.border_color'))
          Row({ space: 10 }) {
            Text(this.cycle.accounts.length ? '核对账户  ›' : '校准余额  ›').fontColor(this.theme.main).fontSize(14)
              .padding({ top: 10, bottom: 10 }).attributeModifier(PRESS_FEEDBACK)
              .onClick(() => { if (this.cycle.accounts.length) this.openWallet(); else this.open(); })
            Blank()
            if (this.visibleMoney) {
              Button(this.trying ? '收起试算' : '买完还够吗？').fontColor(this.theme.main).backgroundColor(this.theme.tint)
                .fontSize(14).height(42).onClick(() => {
                  this.price = '';
                  this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => { this.trying = !this.trying; });
                })
            }
          }.width('100%')
          if (this.trying && this.visibleMoney) {
            Column({ space: 9 }) {
              TextInput({ text: this.price, placeholder: '输入想买的东西的价格' })
                .type(InputType.NUMBER_DECIMAL).height(46).backgroundColor($r('app.color.bg_main'))
                .fontColor($r('app.color.text_primary')).accessibilityText('试算购买金额，元')
                .onChange((value: string) => { this.price = value; })
              Text(this.afterPurchase()).fontSize(14).fontColor(this.theme.main)
            }.width('100%').alignItems(HorizontalAlign.Start)
              .transition(TransitionEffect.OPACITY
                .combine(TransitionEffect.translate({ y: -8 }))
                .animation({ duration: 200, curve: Curve.EaseOut }))
          }
        }
      }
    }
    .width('100%').padding({ left: 4, right: 4, top: 6 }).alignItems(HorizontalAlign.Start)
  }
}

@ComponentV2
export struct WeekCard {
  @Local theme: BrandSignals = BrandSignals.connect();
  @Require @Param activity: PlanActivity;
  @Param receipt: number = 0;
  @Param open: () => void = () => {};
  @Param details: (category: string) => void = () => {};
  @Local expanded: boolean = false;

  @Computed get highlights(): WeekRow[] {
    return this.activity.rows.slice(0, 3);
  }

  @Builder
  Category(row: WeekRow) {
    Column({ space: 5 }) {
      Text(row.category).fontSize(13).fontColor($r('app.color.text_secondary'))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('¥' + row.spent.toFixed(2)).fontSize(17).minFontSize(10).maxFontSize(17)
        .maxLines(1).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
      if (row.limit > 0) {
        Progress({ value: Math.min(100, row.ratio * 100), total: 100, type: ProgressType.Linear })
          .color(row.ratio >= 1 ? $r('app.color.expense_red') :
            (row.ratio >= 0.8 ? $r('app.color.budget_orange') : this.theme.main))
          .width('100%').height(4)
        Text(weeklyText(row)).fontSize(12).minFontSize(9).maxFontSize(12).maxLines(1)
          .fontColor(row.ratio >= 1 ? $r('app.color.expense_tag_text') : $r('app.color.text_secondary'))
      }
    }.layoutWeight(1).constraintSize({ minHeight: 44 }).alignItems(HorizontalAlign.Start)
      .attributeModifier(PRESS_FEEDBACK).accessibilityGroup(true)
      .accessibilityDescription('查看' + row.category + '账单')
      .onClick(() => { this.details(row.category); })
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Column({ space: 4 }) {
          Text('本周已花').fontSize(14).fontColor($r('app.color.text_secondary'))
          Text('¥' + this.activity.weekSpent.toFixed(2)).fontSize(36).minFontSize(16).maxFontSize(36)
            .maxLines(1).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          Text(shortDay(this.activity.start) + '至今 · 每周一重置').fontSize(13).fontColor($r('app.color.text_secondary'))
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        WujiCompanion({ receipt: this.receipt }).width('30%').height(80)
      }.width('100%')
      Divider().color($r('app.color.border_color'))
      Row() {
        Button('分配周预算').fontSize(14).fontColor(this.theme.main).backgroundColor(this.theme.tint)
          .height(38).padding({ left: 14, right: 14 }).onClick(() => { this.open(); })
        Blank()
        if (this.activity.rows.length > 0) {
          Button({ type: ButtonType.Capsule }) {
            Row({ space: 4 }) {
              Text(this.expanded ? '收起' : '全部 ' + this.activity.rows.length + ' 类')
                .fontSize(14).fontColor($r('app.color.text_secondary'))
              SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(13).fontColor([$r('app.color.text_secondary')])
                .rotate({ angle: this.expanded ? 180 : 0 })
            }
          }.height(40).padding({ left: 10, right: 4 }).backgroundColor(Color.Transparent)
            .onClick(() => {
              this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => { this.expanded = !this.expanded; });
            })
        }
      }.width('100%')
      if (this.activity.rows.length > 0) {
        if (!this.expanded) {
          Row({ space: 14 }) {
            ForEach(this.highlights, (row: WeekRow) => {
              this.Category(row)
            }, (row: WeekRow) => JSON.stringify(row))
          }.width('100%').alignItems(VerticalAlign.Top).transition(segmentSwap(0))
        } else {
          Column() {
            ForEach(this.activity.rows, (row: WeekRow) => {
              Row({ space: 8 }) {
                Text(row.category).fontSize(15).fontColor($r('app.color.text_primary'))
                  .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Column({ space: 3 }) {
                  Text('¥' + row.spent.toFixed(2) + (row.limit ? ' / ¥' + row.limit.toFixed(2) : ''))
                    .fontSize(15).minFontSize(11).maxFontSize(15).maxLines(1).fontColor($r('app.color.text_primary'))
                  Text(weeklyText(row) + (row.ratio >= 0.8 && row.ratio < 1 ? ' · 快用完了' : ''))
                    .fontSize(12).fontColor(row.limit > 0 && row.ratio >= 1 ?
                      $r('app.color.expense_tag_text') : $r('app.color.text_secondary'))
                }.constraintSize({ maxWidth: '68%' }).alignItems(HorizontalAlign.End)
                SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(13).fontColor([$r('app.color.text_secondary')])
              }.width('100%').padding({ top: 8, bottom: 8 }).attributeModifier(PRESS_FEEDBACK)
                .accessibilityGroup(true).onClick(() => { this.details(row.category); })
            }, (row: WeekRow) => JSON.stringify(row))
          }.width('100%').transition(segmentSwap(0))
        }
      } else {
        Text('本周还没有支出').fontSize(14).fontColor($r('app.color.text_secondary'))
      }
    }.alignItems(HorizontalAlign.Start).padding({ left: 4, right: 4, top: 8 }).width('100%')
  }
}
