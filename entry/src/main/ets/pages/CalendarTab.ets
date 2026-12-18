import { BillItem, AnimationConfig, Padding } from './Index';
import { MotionCurves } from '../common/Motion';
import { BrandSignals } from '../common/V2Signals';
import { countsAsIncome, txnSign } from '../common/TxnType';


interface CalendarDay {
  day: number;
  isCurrentMonth: boolean;
  isToday: boolean;
  hasBill: boolean;
}

@ComponentV2
export struct CalendarTab {
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Param bills: BillItem[] = [];
  // 嵌入账单页模式：去掉自身左右边距与背景（由外层容器提供）
  @Param embedded: boolean = false;
  @Param initialMonth: number = 0;
  @Param onMonthChanged: (year: number, month: number) => void = () => {};

  @Local currentYear: number = 0;
  @Local currentMonth: number = 0;
  @Local selectedDay: number = 0;
  private active: boolean = false;
  @Local gridShift: number = 0;

  @Computed get selectedDateStr(): string {
    return this.formatDateStr(this.currentYear, this.currentMonth, this.selectedDay);
  }

  @Computed get billsByDay(): Map<number, BillItem[]> {
    const groups = new Map<number, BillItem[]>();
    for (const bill of this.bills) {
      const date = new Date(bill.date);
      const key = date.setHours(0, 0, 0, 0);
      const group = groups.get(key);
      if (group) group.push(bill);
      else groups.set(key, [bill]);
    }
    return groups;
  }

  @Computed get dayBills(): BillItem[] {
    const key = new Date(this.currentYear, this.currentMonth, this.selectedDay).getTime();
    return (this.billsByDay.get(key) || []).slice().sort((a: BillItem, b: BillItem) => b.date - a.date);
  }

  // 日历网格动画状态
  @Local gridOpacity: number = 0;
  @Local gridScale: number = 0.85;

  // ✅ 新增：账单列表动画状态
  @Local listOpacity: number = 0;
  @Local listScale: number = 0.9;

  // 按压的日期格索引
  @Local pressedDayIdx: number = -1;

  // 按压中的导航/药丸 key（Q弹缩放反馈）
  @Local pressedPillKey: string = '';

  @Local touchStartY: number = 0;

  private weekDays: string[] = ['日', '一', '二', '三', '四', '五', '六'];

  aboutToAppear(): void {
    const today = new Date();
    const viewed = this.initialMonth ? new Date(this.initialMonth) : today;
    this.currentYear = viewed.getFullYear();
    this.currentMonth = viewed.getMonth();
    this.selectedDay = this.currentYear === today.getFullYear() && this.currentMonth === today.getMonth()
      ? today.getDate() : 1;
    this.active = true;
  }

  private showCalendar(): void {
    this.getUIContext().animateTo({ curve: MotionCurves.SOFT }, () => {
      this.gridShift = 0;
      this.gridScale = 1;
      this.gridOpacity = 1;
      this.listScale = 1;
      this.listOpacity = 1;
    });
  }

  formatDateStr(year: number, month: number, day: number): string {
    const m = String(month + 1).padStart(2, '0');
    const d = String(day).padStart(2, '0');
    return `${year}-${m}-${d}`;
  }

  @Computed get calendarDays(): CalendarDay[] {
    const year = this.currentYear;
    const month = this.currentMonth;
    const firstDate = new Date(year, month, 1);
    const firstDayOfWeek = firstDate.getDay();

    const startDate = new Date(firstDate);
    startDate.setDate(startDate.getDate() - firstDayOfWeek);

    const today = new Date();
    const days: CalendarDay[] = [];

    for (let i = 0; i < 42; i++) {
      const d = new Date(startDate);
      d.setDate(startDate.getDate() + i);
      const y = d.getFullYear();
      const m = d.getMonth();
      const day = d.getDate();

      days.push({
        day,
        isCurrentMonth: (y === year && m === month),
        isToday: (y === today.getFullYear() && m === today.getMonth() && day === today.getDate()),
        hasBill: this.billsByDay.has(d.getTime())
      });
    }

    return days;
  }

  aboutToDisappear(): void {
    this.active = false;
  }

  private changeDate(target: Date): void {
    if (this.gridOpacity < 0.5) return;
    const direction: number = target.getTime() < new Date(this.currentYear, this.currentMonth, this.selectedDay).getTime() ? -1 : 1;
    this.getUIContext().animateTo({
      duration: 120,
      curve: Curve.EaseIn,
      onFinish: () => {
        if (!this.active) return;
        this.currentYear = target.getFullYear();
        this.currentMonth = target.getMonth();
        this.selectedDay = target.getDate();
        this.onMonthChanged(this.currentYear, this.currentMonth + 1);
        this.gridShift = direction * 20;
        this.showCalendar();
      }
    }, () => {
      this.gridShift = -direction * 20;
      this.gridOpacity = 0;
      this.gridScale = 0.97;
      this.listOpacity = 0;
      this.listScale = 0.98;
    });
  }

  switchMonth(delta: number): void {
    const month = this.currentMonth + delta;
    const maxDay = new Date(this.currentYear, month + 1, 0).getDate();
    this.changeDate(new Date(this.currentYear, month, Math.min(this.selectedDay, maxDay)));
  }

  prevMonth(): void {
    this.switchMonth(-1);
  }

  nextMonth(): void {
    this.switchMonth(1);
  }

  // 是否已定位到今天
  isOnToday(): boolean {
    const today = new Date();
    return this.currentYear === today.getFullYear() &&
      this.currentMonth === today.getMonth() &&
      this.selectedDay === today.getDate();
  }

  // 回到今天
  goToday(): void {
    if (!this.isOnToday()) this.changeDate(new Date());
  }

  selectDay(day: number): void {
    if (this.selectedDay === day || this.gridOpacity < 0.5) return;
    this.selectedDay = day;
    this.listOpacity = 0.65;
    this.listScale = 0.98;
    this.getUIContext().animateTo({ curve: MotionCurves.SOFT }, () => {
      this.listOpacity = 1;
      this.listScale = 1;
    });
  }

  formatAmount(bill: BillItem): string {
    return txnSign(bill.type, bill.txnType) + '¥' + bill.amount.toFixed(2);
  }

  getAmountColor(bill: BillItem): ResourceColor {
    return countsAsIncome(bill.type, bill.txnType) ? $r('app.color.income_gold') : $r('app.color.expense_red');
  }

  getRootPadding(): Padding {
    if (this.embedded) {
      return { top: 0, bottom: 20, left: 0, right: 0 };
    }
    return { left: 20, right: 20, top: 12, bottom: 50 };
  }

  // ---------- 账单面板放大弹层 ----------
  @Local billPanelExpanded: boolean = false;
  // 弹层转场起始偏移（原位置 → 视野中央）
  @Local panelFlyX: number = 0;
  @Local panelFlyY: number = 0;
  // 弹层转场起始缩放（起始尺寸 = 原账单区域尺寸）
  @Local panelScaleX: number = 1;
  @Local panelScaleY: number = 1;
  private billAreaX: number = 0;
  private billAreaY: number = 0;
  private billAreaW: number = 0;
  private billAreaH: number = 0;
  private rootX: number = 0;
  private rootY: number = 0;
  private rootW: number = 0;
  private rootH: number = 0;

  openBillPanel(): void {
    const panelW = this.rootW * 0.88;
    const panelH = this.rootH * 0.68;
    const origCX = this.billAreaX + this.billAreaW / 2;
    const origCY = this.billAreaY + this.billAreaH / 2;
    animateTo({ curve: AnimationConfig.SPRING_SOFT }, () => {
      this.panelFlyX = origCX - (this.rootX + this.rootW / 2);
      this.panelFlyY = origCY - (this.rootY + this.rootH / 2);
      this.panelScaleX = panelW > 0 ? this.billAreaW / panelW : 1;
      this.panelScaleY = panelH > 0 ? this.billAreaH / panelH : 1;
      this.billPanelExpanded = true;
    });
  }

  closeBillPanel(): void {
    animateTo({ curve: AnimationConfig.SPRING_SOFT }, () => {
      this.billPanelExpanded = false;
    });
  }

  @Builder
  DayBillRow(row: RepeatItem<BillItem>) {
    Row() {
      // 收支色点：红=支出 橙黄=收入（与列表模式一致）
      Column() { }
      .width(8)
      .height(8)
      .borderRadius(4)
      .backgroundColor(row.item.type === '收入' ?
        $r('app.color.income_gold') : $r('app.color.expense_red'))
      .margin({ right: 10 })

      Text(row.item.name)
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)

      Text(this.formatAmount(row.item))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.getAmountColor(row.item))
    }
    .width('100%')
    .padding({ top: 14, left: 16, bottom: 14, right: 12 })
    .backgroundColor($r('app.color.card_bg'))
    .borderRadius(12)
    .shadow({
      radius: 4,
      color: $r('app.color.shadow_color'),
      offsetX: 0,
      offsetY: 1
    })
  }

  @Builder
  DayBillListBody() {
    if (this.dayBills.length === 0) {
      Column() {
        SymbolGlyph($r('sys.symbol.calendar'))
          .fontSize(48)
          .fontColor([$r('app.color.text_secondary')])
          .margin({ bottom: 8 })
        Text('当天没有账单')
          .fontSize(16)
          .fontColor($r('app.color.text_secondary'))
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .layoutWeight(1)
    } else {
      List({ space: 8 }) {
        Repeat<BillItem>(this.dayBills)
          .each((row: RepeatItem<BillItem>) => {
            ListItem() {
              this.DayBillRow(row)
            }
          })
          .key((item: BillItem) => item.id.toString())
          .virtualScroll()
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor(Color.Transparent)
      .edgeEffect(EdgeEffect.Spring)
      .chainAnimation(true)
    }
  }

  build() {
    Stack() {
      Column() {
      // 日历卡片（不变）
      Column() {
        Row() {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(22)
            .fontColor([this.brandMain])
            .accessibilityText('上个月')
            .scale({ x: this.pressedPillKey === 'prev' ? 0.8 : 1, y: this.pressedPillKey === 'prev' ? 0.8 : 1 })
            .animation({ curve: MotionCurves.PRESS })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                this.pressedPillKey = 'prev';
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.pressedPillKey = '';
              }
            })
            .onClick(() => this.prevMonth())
            .padding({ left: 8, right: 8, top: 9, bottom: 9 })

          Text(`${this.currentYear}年${this.currentMonth + 1}月`)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
            .textAlign(TextAlign.Center)

          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(22)
            .fontColor([this.brandMain])
            .accessibilityText('下个月')
            .scale({ x: this.pressedPillKey === 'next' ? 0.8 : 1, y: this.pressedPillKey === 'next' ? 0.8 : 1 })
            .animation({ curve: MotionCurves.PRESS })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                this.pressedPillKey = 'next';
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.pressedPillKey = '';
              }
            })
            .onClick(() => this.nextMonth())
            .padding({ left: 8, right: 14, top: 9, bottom: 9 })

          // 回到今天（已在今天时隐藏）
          if (!this.isOnToday()) {
            Text('今天')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.brandMain)
              .backgroundColor($r('app.color.category_btn_bg'))
              .borderRadius(8)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .margin({ left: 14 })
              .scale({ x: this.pressedPillKey === 'today' ? 0.88 : 1, y: this.pressedPillKey === 'today' ? 0.88 : 1 })
              .animation({ curve: MotionCurves.PRESS })
              .onTouch((event: TouchEvent) => {
                if (event.type === TouchType.Down) {
                  this.pressedPillKey = 'today';
                } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                  this.pressedPillKey = '';
                }
              })
              .onClick(() => this.goToday())
          }
        }
        .width('100%')
        .height(44)
        .padding({ left: 8, right: 8 })

        Divider()
          .color($r('app.color.border_color'))
          .width('100%')
          .margin({ top: 4, bottom: 4 })

        Row() {
          ForEach(this.weekDays, (day: string, index: number) => {
            Text(day)
              .fontSize(14)
              .fontColor(index === 0 || index === 6 ? this.brandMain : $r('app.color.text_secondary'))
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
          }, (day: string) => day)
        }
        .width('100%')
        .height(30)

        Grid() {
          ForEach(
            this.calendarDays,
            (item: CalendarDay, index: number) => {
              GridItem() {
                Column() {
                  Text(`${item.day}`)
                    .fontSize(16)
                    .fontWeight(item.isToday ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(
                      item.isToday ? $r('app.color.calendar_today_text') :
                        item.isCurrentMonth ? $r('app.color.calendar_text') :
                          $r('app.color.calendar_other_text')
                    )
                    .margin({ bottom: item.hasBill ? 2 : 0 })

                  if (item.hasBill) {
                    Column()
                      .width(6)
                      .height(6)
                      .borderRadius(3)
                      .backgroundColor(item.isToday ? $r('app.color.calendar_today_text') : this.brandMain)
                  } else {
                    Column()
                      .width(6)
                      .height(6)
                      .borderRadius(3)
                      .backgroundColor(Color.Transparent)
                  }
                }
                .width('100%')
                .height('100%')
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .borderRadius(20)
                .backgroundColor(
                  item.isToday ? this.brandMain :
                    item.isCurrentMonth && item.day === this.selectedDay ? this.brandMain + '1A' :
                      Color.Transparent
                )
                .onClick(() => {
                  if (item.isCurrentMonth) {
                    this.selectDay(item.day);
                  }
                })
                .scale({
                  x: this.pressedDayIdx === index && item.isCurrentMonth ? 0.85 : 1,
                  y: this.pressedDayIdx === index && item.isCurrentMonth ? 0.85 : 1
                })
                .animation({ curve: AnimationConfig.SPRING })
                .onTouch((event: TouchEvent) => {
                  if (event.type === TouchType.Down) {
                    this.pressedDayIdx = index;
                  } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                    this.pressedDayIdx = -1;
                  }
                })
              }
            },
            (item: CalendarDay, index: number) => `${this.currentYear}_${this.currentMonth}_${item.hasBill}_${item.isToday}_${index}`
          )
        }
        .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
        .rowsTemplate('1fr 1fr 1fr 1fr 1fr 1fr')
        .width('100%')
        .height(252)
        .onAppear(() => { this.showCalendar(); })
        .translate({ x: this.gridShift })
        .opacity(this.gridOpacity)
        .scale({ x: this.gridScale, y: this.gridScale })
      }
      .width('100%')
      .backgroundColor($r('app.color.calendar_bg'))
      .borderRadius(16)
      .padding({ top: 4, bottom: 8, left: 8, right: 8 })
      .margin({ bottom: 8 })

      Divider()
        .width('100%')
        .height(1)
        .color($r('app.color.border_color'))
        .margin({ top: 2, bottom: 8 })

      // ✅ 账单列表区域（带有动画）
      Column() {
        Row() {
          Text(`${this.selectedDateStr} 的账单`)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text(`${this.dayBills.length} 笔`)
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
          Text('放大')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.brandMain)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor($r('app.color.category_btn_bg'))
            .borderRadius(8)
            .margin({ left: 8 })
            .scale({ x: this.pressedPillKey === 'expand' ? 0.88 : 1, y: this.pressedPillKey === 'expand' ? 0.88 : 1 })
            .animation({ curve: MotionCurves.PRESS })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                this.pressedPillKey = 'expand';
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.pressedPillKey = '';
              }
            })
            .onClick(() => { this.openBillPanel(); })
        }
        .width('100%')
        .padding({ left: 4, right: 4 })
        .margin({ bottom: 8 })
        .onTouch((event: TouchEvent) => {
          if (event.type === TouchType.Down) {
            // 记录触摸起始位置
            this.touchStartY = event.touches[0].y;
          } else if (event.type === TouchType.Up) {
            if (event.changedTouches.length === 0) return;
            const deltaY = event.changedTouches[0].y - this.touchStartY;
            // 滑动距离超过 30vp 才触发切换
            if (Math.abs(deltaY) > 30) {
              if (deltaY > 0) {
                // 向下滑 → 上个月
                this.prevMonth();
              } else {
                // 向上滑 → 下个月
                this.nextMonth();
              }
            }
          }
        })

        this.DayBillListBody()
      }
      .width('100%')
      .layoutWeight(1)
      .opacity(this.listOpacity)
      .scale({ x: this.listScale, y: this.listScale })
      .onAreaChange((oldArea: Area, newArea: Area) => {
        this.billAreaX = (newArea.globalPosition.x ?? 0) as number;
        this.billAreaY = (newArea.globalPosition.y ?? 0) as number;
        this.billAreaW = newArea.width as number;
        this.billAreaH = newArea.height as number;
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.embedded ? Color.Transparent : $r('app.color.bg_main'))
    .padding(this.getRootPadding())

    // ===== 放大弹层：遮罩 + 居中账单面板（从原位置飞入视野中央） =====
    if (this.billPanelExpanded) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.mask_bg'))
        .transition(TransitionEffect.OPACITY.animation({ duration: 240, curve: Curve.EaseInOut }))
        .onClick(() => { this.closeBillPanel(); })

      Column() {
        Row() {
          Text(`${this.selectedDateStr} 的账单`)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text(`${this.dayBills.length} 笔`)
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
          Text('收起')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.brandMain)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor($r('app.color.category_btn_bg'))
            .borderRadius(8)
            .margin({ left: 8 })
            .scale({ x: this.pressedPillKey === 'collapse' ? 0.88 : 1, y: this.pressedPillKey === 'collapse' ? 0.88 : 1 })
            .animation({ curve: MotionCurves.PRESS })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                this.pressedPillKey = 'collapse';
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.pressedPillKey = '';
              }
            })
            .onClick(() => { this.closeBillPanel(); })
        }
        .width('100%')
        .margin({ bottom: 12 })

        this.DayBillListBody()
      }
      .width('88%')
      .height('68%')
      .padding(16)
      .backgroundColor($r('app.color.card_bg'))
      .borderRadius(20)
      .shadow({ radius: 16, color: 'rgba(0, 0, 0, 0.12)', offsetX: 0, offsetY: 6 })
      .zIndex(1)
      .transition(TransitionEffect.asymmetric(
        // 出现：从原位置原尺寸弹性放大飞入中央
        TransitionEffect.translate({ x: this.panelFlyX, y: this.panelFlyY })
          .animation({ curve: AnimationConfig.SPRING_SOFT })
          .combine(TransitionEffect.scale({ x: this.panelScaleX, y: this.panelScaleY })),
        // 消失：飞回原位置原尺寸的同时淡出，短时长避免尾帧滞留
        TransitionEffect.translate({ x: this.panelFlyX, y: this.panelFlyY })
          .animation({ duration: 240, curve: Curve.EaseInOut })
          .combine(TransitionEffect.scale({ x: this.panelScaleX, y: this.panelScaleY }))
          .combine(TransitionEffect.OPACITY)
      ))
    }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((oldArea: Area, newArea: Area) => {
      this.rootX = (newArea.globalPosition.x ?? 0) as number;
      this.rootY = (newArea.globalPosition.y ?? 0) as number;
      this.rootW = newArea.width as number;
      this.rootH = newArea.height as number;
    })
  }
}