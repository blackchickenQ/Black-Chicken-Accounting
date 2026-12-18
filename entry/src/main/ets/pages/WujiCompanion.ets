import { hapticTick } from '../common/Haptics';

// 只在交互时播放一轮。进度由 ArkUI 关键帧驱动，空闲时不注册定时器或帧回调。
@ComponentV2
export struct WujiCompanion {
  @Param receipt: number = 0;
  @Param period: number = 0;
  @Local lift: number = 0;
  @Local stretch: number = 0;
  @Local tilt: number = 0;
  @Local tokenX: number = 0;
  @Local tokenY: number = 0;
  @Local tokenScale: number = 0;
  @Local glint: number = 0;
  private facing: number = 1;

  @Monitor('receipt')
  onReceipt(): void {
    if (this.receipt > 0) this.hop(true);
  }

  @Monitor('period')
  onPeriod(): void {
    this.hop(false);
  }

  private pose(lift: number, stretch: number, tilt: number): void {
    this.lift = lift;
    this.stretch = stretch;
    this.tilt = tilt;
  }

  private hop(reward: boolean): void {
    const side = this.facing;
    this.facing = -side;
    const height = reward ? 13 : 7;
    const ui = this.getUIContext();
    ui.keyframeAnimateTo({ iterations: 1 }, [
      { duration: 78, curve: Curve.EaseOut, event: () => { this.pose(0, -0.095, -side * 4); } },
      { duration: 155, curve: Curve.EaseOut, event: () => { this.pose(height, 0.055, side * 7); } },
      { duration: 144, curve: Curve.EaseIn, event: () => { this.pose(0, -0.065, -side * 1.5); } },
      { duration: 90, curve: Curve.EaseOut, event: () => { this.pose(2, 0.025, side * 1); } },
      { duration: 105, curve: Curve.EaseInOut, event: () => { this.pose(0, 0, 0); } }
    ]);
    if (!reward) return;

    // 金币从左翅抛起，越过头顶落到右侧。着陆时两侧星光错开收束。
    ui.keyframeAnimateTo({ iterations: 1 }, [
      { duration: 70, event: () => {
        this.tokenX = -26; this.tokenY = 14; this.tokenScale = 0; this.glint = 0;
      } },
      { duration: 132, curve: Curve.EaseOut, event: () => {
        this.tokenX = -17; this.tokenY = -41; this.tokenScale = 1; this.glint = 0.45;
      } },
      { duration: 105, curve: Curve.Linear, event: () => {
        this.tokenX = 2; this.tokenY = -51; this.tokenScale = 1.12; this.glint = 1;
      } },
      { duration: 105, curve: Curve.Linear, event: () => {
        this.tokenX = 21; this.tokenY = -40; this.tokenScale = 1; this.glint = 0.65;
      } },
      { duration: 148, curve: Curve.EaseIn, event: () => {
        this.tokenX = 36; this.tokenY = 18; this.tokenScale = 0.7; this.glint = 1.2;
      } },
      { duration: 165, curve: Curve.EaseOut, event: () => {
        this.tokenScale = 0; this.glint = 0;
      } }
    ]);
  }

  @Builder
  Spark(dx: number, dy: number, size: number) {
    Text('✦').fontSize(size).fontColor('#FFF0AC')
      .rotate({ angle: this.glint * 40 }).scale({ x: this.glint, y: this.glint })
      .translate({ x: dx * this.glint, y: dy * this.glint })
  }

  build() {
    Stack() {
      Image($r('app.media.wuji_coin')).width('100%').height('100%').objectFit(ImageFit.Contain)
        .scale({ x: 1 - this.stretch * 0.64, y: 1 + this.stretch, centerY: '84%' })
        .rotate({ angle: this.tilt, centerY: '80%' })
        .translate({ y: -this.lift })
      this.Spark(-37, -26, 15)
      this.Spark(35, -22, 12)
      Text('¥').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#914008')
        .width(20).height(20).textAlign(TextAlign.Center).borderRadius(10)
        .backgroundColor('#FFDA65').border({ width: 2, color: '#FFF3AD' })
        .rotate({ angle: this.tokenX * 6 }).scale({ x: this.tokenScale, y: this.tokenScale })
        .translate({ x: this.tokenX, y: this.tokenY })
    }.width('100%').height('100%').accessibilityGroup(true).accessibilityText('点按让乌鸡抛金币')
      .onAppear(() => { this.hop(false); })
      .onClick(() => { hapticTick(); this.hop(true); })
  }
}
