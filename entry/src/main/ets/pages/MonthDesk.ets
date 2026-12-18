import { BrandSignals } from '../common/V2Signals';
import { MotionCurves, PRESS_FEEDBACK } from '../common/Motion';

// 首页、账单页共用同一套日期与金额语义。数组以 1 为月初，-1 表示没有记录。
@ComponentV2
export struct MonthDesk {
  @Param year: number = 0;
  @Param month: number = 0;
  @Param today: number = 0;
  @Param selected: number = 0;
  @Param cents: number[] = [];
  @Param showMoney: boolean = true;
  @Param title: string = '记账日历';
  @Event pick: (day: number) => void = () => {};
  @Event shift: (step: number) => void = () => {};
  @Local theme: BrandSignals = BrandSignals.connect();
  @Local drift: number = 0;
  @Local clarity: number = 1;
  private monthIndex: number = 0;

  aboutToAppear(): void {
    this.monthIndex = this.year * 12 + this.month;
  }

  @Monitor('year', 'month')
  onShift(): void {
    const next = this.year * 12 + this.month;
    if (next === this.monthIndex) return;
    this.drift = next > this.monthIndex ? 22 : -22;
    this.monthIndex = next;
    this.clarity = 0.62;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.drift = 0;
      this.clarity = 1;
    });
  }

  private week: string[] = ['一', '二', '三', '四', '五', '六', '日'];
  @Computed get firstWeekday(): number {
    return (new Date(this.year, this.month - 1, 1).getDay() + 6) % 7;
  }
  @Computed get length(): number {
    return new Date(this.year, this.month, 0).getDate();
  }
  @Computed get rows(): number[] {
    return [0, 1, 2, 3, 4, 5].slice(0, Math.ceil((this.firstWeekday + this.length) / 7));
  }
  private stamp(day: number): number {
    return new Date(this.year, this.month - 1, day).getTime();
  }
  private label(day: number): string {
    const value = this.cents[day];
    if (!(value > 0) || !this.showMoney) return '';
    if (value >= 1000000) return (value / 1000000).toFixed(1) + '万';
    return '¥' + (value / 100).toFixed(value % 100 === 0 ? 0 : 2);
  }

  @Builder
  Day(day: number) {
    if (day < 1 || day > this.length) {
      Blank().layoutWeight(1)
    } else {
      Column({ space: 2 }) {
        Text(day.toString()).fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(this.stamp(day) === this.selected ? Color.White :
            (this.stamp(day) === this.today ? this.theme.main : $r('app.color.text_primary')))
        if (this.cents[day] > 0 && this.showMoney) {
          Text(this.label(day)).fontSize(11).minFontSize(9).maxFontSize(11).maxLines(1)
            .fontColor(this.stamp(day) === this.selected ? Color.White : this.theme.main)
        } else if (this.cents[day] >= 0) {
          Row().width(5).height(5).borderRadius(3)
            .backgroundColor(this.stamp(day) === this.selected ? Color.White : this.theme.main)
        }
      }.layoutWeight(1).height(44).justifyContent(FlexAlign.Center)
        .borderRadius(13)
        .backgroundColor(this.stamp(day) === this.selected ? this.theme.deep :
          (this.stamp(day) === this.today ? $r('app.color.category_btn_bg') : Color.Transparent))
        .border({ width: this.stamp(day) === this.today ? 1.3 : 0, color: this.theme.main })
        .scale({ x: this.stamp(day) === this.selected ? 1.04 : 1, y: this.stamp(day) === this.selected ? 1.04 : 1 })
        .animation({ curve: MotionCurves.RELEASE })
        .accessibilityGroup(true).accessibilityText(this.month + '月' + day + '日' +
          (this.cents[day] >= 0 ? '，已有记录 ' + this.label(day) : '，暂无记录'))
        .onClick(() => { this.pick(this.stamp(day)); })
    }
  }

  build() {
    Column() {
      Row() {
        Text(this.title).fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          .maxLines(1).layoutWeight(1)
        Stack() {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(16).fontColor([$r('app.color.text_secondary')])
        }.width(42).height(44).accessibilityText('上个月').attributeModifier(PRESS_FEEDBACK)
          .onClick(() => { this.shift(-1); })
        Text(this.year + '年' + this.month + '月').fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Stack() {
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([$r('app.color.text_secondary')])
        }.width(42).height(44).accessibilityText('下个月').attributeModifier(PRESS_FEEDBACK)
          .onClick(() => { this.shift(1); })
      }.width('100%').padding({ left: 6 })
      Row({ space: 4 }) {
        ForEach(this.week, (label: string) => {
          Text(label).fontSize(12).fontColor($r('app.color.text_secondary')).layoutWeight(1)
            .textAlign(TextAlign.Center)
        }, (label: string) => label)
      }.width('100%').height(32)
      Column() {
        ForEach(this.rows, (row: number) => {
          Row({ space: 4 }) {
            ForEach(this.week, (label: string, index: number) => {
              this.Day(row * 7 + index + 1 - this.firstWeekday)
            }, (label: string) => label)
          }.width('100%').height(46)
        }, (row: number) => this.year + '-' + this.month + '-' + row)
      }.width('100%').translate({ x: this.drift }).opacity(this.clarity)
      Divider().color($r('app.color.border_color')).margin({ top: 8, bottom: 12 })
      Row({ space: 6 }) {
        Row().width(5).height(5).borderRadius(3).backgroundColor(this.theme.main)
        Text(this.showMoney ? '有记录 · 金额为当日支出' : '有记录').fontSize(12)
          .fontColor($r('app.color.text_secondary')).layoutWeight(1)
        Text(this.selected ? '再点一次取消' : '点日期查账').fontSize(12).fontColor($r('app.color.text_secondary'))
      }.padding({ left: 6, right: 6 }).width('100%')
    }.width('100%').padding({ left: 14, right: 14, top: 8, bottom: 16 })
      .borderRadius(24).backgroundColor($r('app.color.card_bg'))
  }
}
