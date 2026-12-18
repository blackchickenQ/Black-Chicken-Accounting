import { MotionCurves, staggerDelay } from '../common/Motion';

// 动画只影响当前快捷图标，手指移到滚动区域后不执行点击。
@ComponentV2
export struct QuickTile {
  @Require @Param label: string;
  @Require @Param icon: Resource;
  @Require @Param color: string;
  @Param order: number = -1;
  @Param compact: boolean = false;
  @Param shortLabel: string = '';
  @Event activate: () => void = () => {};
  @Local pressure: number = 0;
  @Local entry: number = 0;

  private respond(down: boolean): void {
    const amount = down ? 1 : 0;
    if (amount === this.pressure) return;
    const ui = this.getUIContext();
    if (down) {
      ui.animateTo({ duration: 76, curve: Curve.EaseOut }, () => { this.pressure = 1; });
    } else {
      ui.animateTo({ curve: MotionCurves.BOUNCY }, () => { this.pressure = 0; });
    }
  }

  build() {
    Button({ type: ButtonType.Normal, stateEffect: false }) {
      Column({ space: 5 }) {
        SymbolGlyph(this.icon).fontSize(this.compact ? 22 : 24).fontColor([this.color])
          .rotate({ angle: (this.order % 2 === 0 ? -1 : 1) * this.pressure * 11 })
          .scale({ x: (0.82 + this.entry * 0.18) * (1 - this.pressure * 0.12),
            y: (0.82 + this.entry * 0.18) * (1 - this.pressure * 0.16) })
          .translate({ y: (1 - this.entry) * 6 + this.pressure * 2 })
          .opacity(0.52 + this.entry * 0.48)
        Text(this.compact && this.shortLabel.length > 0 ? this.shortLabel : this.label)
          .fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
          .maxLines(1).minFontSize(10).maxFontSize(13)
      }.width('100%')
    }.width('100%').padding(0).height(this.compact ? 60 : 68).backgroundColor(Color.Transparent)
      .accessibilityGroup(true).accessibilityText(this.label)
      .onAppear(() => {
        if (this.order < 0) {
          this.entry = 1;
          return;
        }
        this.getUIContext().animateTo({ curve: MotionCurves.RELEASE, delay: staggerDelay(this.order, 24, 120) }, () => {
          this.entry = 1;
        });
      })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) this.respond(true);
        if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.respond(false);
      })
      .onClick(() => { this.activate(); })
  }
}
