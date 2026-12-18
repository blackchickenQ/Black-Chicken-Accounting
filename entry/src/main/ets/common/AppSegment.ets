import { deviceInfo } from '@kit.BasicServicesKit';
import { ColorMetrics, LengthMetrics, SegmentButtonV2ItemOptions, SegmentButtonV2Items, TabSegmentButtonV2 } from '@kit.ArkUI';
import { BrandSignals } from './V2Signals';
import { MotionCurves } from './Motion';

// 通用分段控件：封装系统 TabSegmentButtonV2（V1 页面无法直接使用 !! 双向绑定语法）
@ComponentV2
export struct AppSegment {
  // 页面只保存普通选项。API 14–17 不实例化 V2 分段组件。
  @Require @Param items: SegmentButtonV2ItemOptions[];
  @Param useDeepColor: boolean = true;
  @Param trackColor: ResourceColor = $r('app.color.category_btn_bg');
  @Param selectedFill: ResourceColor | undefined = undefined;
  @Param selectedTextColor: ResourceColor = $r('app.color.text_white');
  private nativeItems?: SegmentButtonV2Items;
  @Param selected: number = 0;
  // 需要二次确认的选项（例如自定义日期）由父页确认后才移动。
  @Param pendingIndex: number = -1;
  @Param segmentHeight: number = 36;
  @Param segmentRadius: number = 18;
  @Param segmentPadding: number = 3;
  @Param itemHeight: number = 30;
  @Param itemRadius: number = 15;
  @Param labelSize: number = 13;
  @Param symbolSize: number = 18;
  @Param symbolColor: ResourceColor = $r('app.color.text_secondary');
  @Event onSelect: (index: number) => void = () => {};
  @Local index: number = 0;
  @Local theme: BrandSignals = BrandSignals.connect();

  aboutToAppear(): void {
    if (deviceInfo.sdkApiVersion >= 18) {
      this.nativeItems = new SegmentButtonV2Items(this.items);
    }
    this.index = this.selected;
  }

  @Monitor('selected')
  onSelectedChanged(): void {
    // 外层跳转与日期确认也需要连续位移。原生交互已经更新过的值不再写第二次。
    if (this.index === this.selected) return;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.index = this.selected;
    });
  }

  private choose(next: number): void {
    if (next === this.index || next < 0 || next >= this.items.length) return;
    if (next !== this.pendingIndex) {
      // 系统在自己的动画上下文里调用 $selectedIndex，必须在此同步回写。
      this.index = next;
    }
    this.onSelect(next);
  }

  build() {
    if (deviceInfo.sdkApiVersion >= 18 && this.nativeItems) {
      TabSegmentButtonV2({
        items: this.nativeItems!,
        selectedIndex: this.index,
        $selectedIndex: (next: number) => { this.choose(next); },
        itemSelectedBackgroundColor: ColorMetrics.resourceColor(
          this.selectedFill ?? (this.useDeepColor ? this.theme.deep : this.theme.main)),
        itemSelectedFontColor: ColorMetrics.resourceColor(this.selectedTextColor),
        itemFontColor: ColorMetrics.resourceColor($r('app.color.text_secondary')),
        buttonBackgroundColor: ColorMetrics.resourceColor(this.trackColor),
        buttonBorderRadius: LengthMetrics.vp(this.segmentRadius),
        buttonMinHeight: LengthMetrics.vp(this.segmentHeight),
        buttonPadding: LengthMetrics.vp(this.segmentPadding),
        itemBorderRadius: LengthMetrics.vp(this.itemRadius),
        itemMinHeight: LengthMetrics.vp(this.itemHeight),
        itemFontSize: LengthMetrics.fp(this.labelSize),
        itemSelectedFontSize: LengthMetrics.fp(this.labelSize),
        itemSymbolFontSize: LengthMetrics.fp(this.symbolSize),
        itemSymbolFontColor: ColorMetrics.resourceColor(this.symbolColor),
        itemSelectedSymbolFontColor: ColorMetrics.resourceColor(this.selectedTextColor)
      })
        .width('100%')
    } else {
      // 兼容分支共用一个滑块，按自身宽度移动，分屏、旋转时不缓存像素坐标。
      Stack({ alignContent: Alignment.Start }) {
        Row().width((100 / Math.max(1, this.items.length)) + '%').height(this.itemHeight)
          .borderRadius(this.itemRadius)
          .backgroundColor(this.selectedFill ?? (this.useDeepColor ? this.theme.deep : this.theme.main))
          .translate({ x: (100 * this.index) + '%' })
          .animation({ curve: MotionCurves.SETTLE })
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        Row() {
          ForEach(this.items, (option: SegmentButtonV2ItemOptions, position: number) => {
            Button({ type: ButtonType.Normal }) {
              if (option.symbol) {
                SymbolGlyph(option.symbol).fontSize(this.symbolSize)
                  .fontColor([this.index === position ? this.selectedTextColor : this.symbolColor])
              } else {
                Text(option.text ?? '').fontSize(this.labelSize).minFontSize(10).maxFontSize(this.labelSize)
                  .maxLines(1).fontWeight(this.index === position ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.index === position ? this.selectedTextColor : $r('app.color.text_secondary'))
              }
            }.layoutWeight(1).height(this.itemHeight).borderRadius(this.itemRadius).padding(0)
              .backgroundColor(Color.Transparent)
              .accessibilityText(typeof option.text === 'string' ? option.text : (position === 0 ? '列表' : '日历'))
              .onClick(() => { this.choose(position); })
          }, (_: SegmentButtonV2ItemOptions, position: number) => position.toString())
        }.width('100%')
      }.width('100%').height(this.segmentHeight).backgroundColor(this.trackColor)
        .padding(this.segmentPadding).borderRadius(this.segmentRadius)
    }
  }
}
