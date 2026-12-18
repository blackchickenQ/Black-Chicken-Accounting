import { BrandSignals, DeviceSignals } from '../common/V2Signals';
import { withAlpha } from '../common/AppTheme';
import { PRESS_FEEDBACK, RevealBox, PulseOnChange, bounceIn } from '../common/Motion';
import { AnimatedNumber } from '../common/AnimatedNumber';

// 页面背景延伸到系统栏，只有固定标题栏负责顶部避让。窗口变化时直接跟随系统信号。
@ComponentV2
export struct CampusHeader {
  @Local device: DeviceSignals = DeviceSignals.connect();
  @Local brand: BrandSignals = BrandSignals.connect();
  @Require @Param title: string;
  @Require @Param actionLabel: string;
  @Param refresh: boolean = false;
  @Param actionEnabled: boolean = true;
  @Event onBack: () => void = () => {};
  @Event onAction: () => void = () => {};

  build() {
    Row({ space: 12 }) {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_backward')).fontSize(21).fontWeight(FontWeight.Medium)
          .fontColor([$r('app.color.text_primary')])
      }.width(44).height(44).padding(0).backgroundColor($r('app.color.card_bg'))
        .accessibilityText('返回').attributeModifier(PRESS_FEEDBACK).onClick(() => { this.onBack(); })
      Text(this.title).layoutWeight(1).fontSize(22).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary')).maxLines(1).minFontSize(16).maxFontSize(22)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph(this.refresh ? $r('sys.symbol.arrow_clockwise') : $r('sys.symbol.plus'))
          .fontSize(21).fontWeight(FontWeight.Medium).fontColor([this.brand.main])
      }.width(44).height(44).padding(0).backgroundColor($r('app.color.card_bg'))
        .accessibilityText(this.actionLabel).enabled(this.actionEnabled)
        .attributeModifier(PRESS_FEEDBACK).onClick(() => { this.onAction(); })
    }
    .width('100%').padding({ top: this.device.statusBarVp + 8, bottom: 16 })
  }
}

@ComponentV2
export struct CampusSummary {
  @Local brand: BrandSignals = BrandSignals.connect();
  @Require @Param label: string;
  @Require @Param amount: number;
  @Param secondLabel: string = '';
  @Param secondAmount: number = 0;
  @Param note: string = '';

  @Builder
  Metric(caption: string, value: number) {
    Column({ space: 6 }) {
      Text(caption).fontSize(14).fontColor('#E6FFFFFF')
      PulseOnChange({ trigger: value }) {
        AnimatedNumber({
          targetValue: value,
          prefix: '¥',
          fontSize: this.secondLabel ? 24 : 28,
          fontColor: Color.White,
          durationMs: 900
        })
      }
    }.layoutWeight(1).alignItems(HorizontalAlign.Start).accessibilityGroup(true)
  }

  build() {
    RevealBox({ delayMs: 0, enterScale: 0.94, enterOffsetY: 16 }) {
      Column({ space: 8 }) {
        Row({ space: 16 }) {
          this.Metric(this.label, this.amount)
          if (this.secondLabel) {
            Divider().vertical(true).height(42).color('#40FFFFFF')
            this.Metric(this.secondLabel, this.secondAmount)
          }
        }.width('100%')
        if (this.note) {
          Text(this.note).fontSize(13).fontColor('#E6FFFFFF')
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(20).borderRadius(24)
        .linearGradient({ angle: 115, colors: [['#16283C', 0], [this.brand.deep, 1]] })
        .margin({ bottom: 14 })
    }
  }
}

@ComponentV2
export struct CampusEmptyCard {
  @Local brand: BrandSignals = BrandSignals.connect();
  // 未指定工具图标时显示乌鸡插画。
  @Param symbol: Resource | undefined = undefined;
  @Require @Param heading: string;
  @Require @Param hint: string;
  @Param actionLabel: string = '';
  @Param actionEnabled: boolean = true;
  @Event onAction: () => void = () => {};

  build() {
    RevealBox({ delayMs: 0, enterScale: 0.92, enterOffsetY: 20 }) {
      Column() {
        if (this.symbol) {
          Stack() {
            SymbolGlyph(this.symbol).fontSize(36).fontColor([this.brand.main])
          }.width(76).height(76).borderRadius(38).backgroundColor(this.brand.tint).accessibilityLevel('no')
        } else {
          Image($r('app.media.wuji_coin')).width(134).height(92).objectFit(ImageFit.Contain).accessibilityLevel('no')
        }
        Text(this.heading).fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
          .textAlign(TextAlign.Center).margin({ top: 12 })
          .transition(bounceIn(80))
        Text(this.hint).fontSize(14).lineHeight(22).fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center).constraintSize({ maxWidth: 300 }).margin({ top: 8 })
          .transition(bounceIn(140))
        if (this.actionLabel) {
          Button(this.actionLabel).height(48).width('100%').constraintSize({ maxWidth: 320 })
            .margin({ top: 22 }).fontSize(16).fontWeight(FontWeight.Medium)
            .backgroundColor(this.brand.deep).fontColor(Color.White)
            .enabled(this.actionEnabled).attributeModifier(PRESS_FEEDBACK)
            .transition(bounceIn(200))
            .onClick(() => { this.onAction(); })
        }
      }.width('100%').padding({ left: 22, right: 22, top: 28, bottom: 24 })
        .backgroundColor($r('app.color.card_bg')).borderRadius(24)
        .linearGradient({ direction: GradientDirection.Bottom,
          colors: [[withAlpha(this.brand.main, '12'), 0], [withAlpha(this.brand.main, '00'), 0.6]] })
    }
  }
}

// 整页空态：Scroll + 空态卡片。需要追加页面内自定义内容的场景，直接用 CampusEmptyCard 自行组合，
// 避免在 @ComponentV2 里跨组件传递 @BuilderParam（真机会因 this 丢失崩溃）。
@ComponentV2
export struct CampusEmptyState {
  @Local device: DeviceSignals = DeviceSignals.connect();
  @Param symbol: Resource | undefined = undefined;
  @Require @Param heading: string;
  @Require @Param hint: string;
  @Param actionLabel: string = '';
  @Param actionEnabled: boolean = true;
  @Event onAction: () => void = () => {};

  build() {
    Scroll() {
      Column({ space: 20 }) {
        CampusEmptyCard({
          symbol: this.symbol, heading: this.heading, hint: this.hint,
          actionLabel: this.actionLabel, actionEnabled: this.actionEnabled, onAction: this.onAction
        })
      }.width('100%').padding({ bottom: this.device.navBarVp + 16 })
    }.width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Off)
  }
}
