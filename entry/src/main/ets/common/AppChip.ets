import { Chip } from '@kit.ArkUI';

// 统一筛选/标签胶囊：包装系统 Chip，获得系统选中态、按压反馈与无障碍语义
@ComponentV2
export struct AppChip {
  @Param label: string = '';
  @Param selected: boolean = false;
  @Param brandMain: string = '#4E6EF2';
  @Param chipHeight: number = 32;
  @Param chipFontSize: number = 13;
  @Param chipRadius: number = 16;
  @Param labelColor: ResourceColor = $r('app.color.text_secondary');
  @Param marginRight: number = 8;
  @Param marginBottom: number = 8;
  @Event onTap: () => void = () => {};
  @Local selectionLift: number = 0;

  @Monitor('selected')
  onSelectionChange(): void {
    if (!this.selected) return;
    // 只强调刚被选中的标签，原生 Chip 负责按压反馈。
    this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
      { duration: 98, curve: Curve.EaseOut, event: () => { this.selectionLift = 1; } },
      { duration: 155, curve: Curve.EaseInOut, event: () => { this.selectionLift = 0; } }
    ]);
  }

  build() {
    Row() {
      Chip({
        size: { height: this.chipHeight },
        activated: this.selected,
        backgroundColor: $r('app.color.category_btn_bg'),
        activatedBackgroundColor: this.brandMain,
        borderRadius: this.chipRadius,
        allowClose: false,
        label: {
          text: this.label,
          fontSize: this.chipFontSize,
          fontColor: this.labelColor,
          activatedFontColor: $r('app.color.text_white')
        },
        onClicked: () => {
          this.onTap();
        }
      })
    }
    .margin({ right: this.marginRight, bottom: this.marginBottom })
    .scale({ x: 1 + this.selectionLift * 0.045, y: 1 + this.selectionLift * 0.07 })
    .translate({ y: -this.selectionLift * 2 })
  }
}
