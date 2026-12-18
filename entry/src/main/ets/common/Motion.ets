// ---------- 全局动效库：Q弹弹簧曲线 / 按压回弹组件 / 入场动画工厂 ----------
import { curves } from '@kit.ArkUI';
import { hapticTick } from './Haptics';

// Q弹弹簧曲线集合（springMotion：response 越小回弹越快，dampingFraction 越小弹跳越明显）
export class MotionCurves {
  // 短距离响应，按下快，回位带一点余量
  static readonly RELEASE: curves.ICurve = curves.springMotion(0.29, 0.66);
  static readonly SETTLE: curves.ICurve = curves.springMotion(0.34, 0.83);
  // 标准Q弹：按钮按压回弹
  static readonly PRESS: curves.ICurve = curves.springMotion(0.4, 0.55);
  // 轻柔回弹：内容切换、面板过渡
  static readonly SOFT: curves.ICurve = curves.springMotion(0.5, 0.8);
  // 高弹跳：图标弹跳、强调动效
  static readonly BOUNCY: curves.ICurve = curves.springMotion(0.3, 0.5);
  // 果冻感：大卡片按压
  static readonly JELLY: curves.ICurve = curves.springMotion(0.45, 0.62);
}

// 语义时长令牌：动效一律引用令牌，避免零散毫秒值（长度按距离/范围/复杂度分档）
export class MotionDuration {
  static readonly INSTANT: number = 120;   // 打断收拢、按压回位
  static readonly FAST: number = 160;      // 退场
  static readonly BASE: number = 240;      // 局部内容切换
  static readonly SLOW: number = 320;      // 面板/列表容器
  static readonly ENTER: number = 420;     // 强调入场
  static readonly PULSE: number = 340;     // 金额/数字节拍脉冲
  static readonly COUNT_UP: number = 750;  // 金额滚动结算
}

// ---------- 按压回弹包装组件 ----------
// 用法：BounceTouch({ pressScale: 0.94 }) { 你的卡片/按钮内容 }
// 触摸按下时内容缩小，松手后以弹簧曲线回弹，带轻微触感反馈
// V2 状态管理：@Param 父组件传参（单向同步）+ @Local 按压内部状态
@ComponentV2
export struct BounceTouch {
  // 按下时的缩放比例：按钮建议 0.92-0.95，卡片建议 0.97
  @Param pressScale: number = 0.94;
  // 按下时是否触发触感反馈
  @Param hapticOnPress: boolean = false;
  @Local isPressed: boolean = false;
  @BuilderParam content: () => void;

  build() {
    Column() {
      this.content()
    }
    .scale({
      x: this.isPressed ? this.pressScale : 1,
      y: this.isPressed ? this.pressScale : 1
    })
    .animation({ curve: MotionCurves.PRESS })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.isPressed = true;
        if (this.hapticOnPress) {
          hapticTick();
        }
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.isPressed = false;
      }
    })
  }
}

// ---------- 统一按压反馈（轻量替代逐个手写 pressedXxx 状态） ----------
// 用法：.attributeModifier(PRESS_FEEDBACK)
// 适合图标按钮/次要点击区：按下变暗微缩、松开恢复，无需为每个列表项维护按压状态变量
export class PressFeedbackModifier implements AttributeModifier<CommonAttribute> {
  private readonly pressedScale: number;

  constructor(pressedScale: number = 0.92) {
    this.pressedScale = pressedScale;
  }

  // AttributeModifier 的运行时代理未实现 animation，回弹交给组件的声明式属性。
  applyNormalAttribute(instance: CommonAttribute): void {
    instance.opacity(1);
    instance.scale({ x: 1, y: 1 });
  }

  applyPressedAttribute(instance: CommonAttribute): void {
    instance.opacity(0.8);
    instance.scale({ x: this.pressedScale, y: this.pressedScale });
  }
}

export const PRESS_FEEDBACK: PressFeedbackModifier = new PressFeedbackModifier();
export const CARD_FEEDBACK: PressFeedbackModifier = new PressFeedbackModifier(0.978);

// 分段内容只跟随本次选项切换的 animateTo，首次挂载或跨页跳转时不另起一段动画。
export function segmentSwap(direction: number): TransitionEffect {
  return TransitionEffect.asymmetric(
    TransitionEffect.opacity(0.48).combine(TransitionEffect.translate({ x: direction * 18 })),
    // 旧金额直接退出，避免两组数字在同一位置交叠。
    TransitionEffect.IDENTITY
  );
}

// 同层选项切换：退出只做快速收拢，新内容从选项所在方向进入。
export function panelSwap(direction: number): TransitionEffect {
  return TransitionEffect.asymmetric(
    TransitionEffect.OPACITY.animation({ duration: 185, curve: Curve.EaseOut })
      .combine(TransitionEffect.translate({ x: direction * 28 }).animation({ curve: MotionCurves.SETTLE }))
      .combine(TransitionEffect.scale({ x: 0.978, y: 0.978 }).animation({ curve: MotionCurves.SETTLE })),
    TransitionEffect.OPACITY.animation({ duration: 108, curve: Curve.EaseIn })
      .combine(TransitionEffect.scale({ x: 0.985, y: 0.985 }))
  );
}

// ---------- 入场动画工厂 ----------

// 卡片/区块弹入入场：上浮 + 渐显 + 轻微放大，带交错延迟
// 用法：.transition(bounceIn(0)) / .transition(bounceIn(80))
// 注意：combine 时 animation 只向后传递，必须挂在首个效果上，否则只有最后一个效果生效
export function bounceIn(delayMs: number): TransitionEffect {
  return TransitionEffect.OPACITY
    .animation({
      duration: MotionDuration.ENTER,
      curve: MotionCurves.SOFT,
      delay: delayMs
    })
    .combine(TransitionEffect.translate({ y: 26 }))
    .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 }));
}

// 交错入场延迟：按下标递增，超过上限后收敛，避免长列表末尾等待过久
export function staggerDelay(index: number, stepMs: number = 45, capMs: number = 360): number {
  if (index <= 0) {
    return 0;
  }
  return Math.min(index * stepMs, capMs);
}

// 列表项交错入场：按下标递增延迟（索引过大时收敛到上限，避免长列表等待）
export function listBounceIn(index: number): TransitionEffect {
  const delayMs: number = staggerDelay(index, 45, 360);
  return TransitionEffect.OPACITY
    .animation({
      duration: MotionDuration.SLOW,
      curve: MotionCurves.SOFT,
      delay: delayMs
    })
    .combine(TransitionEffect.translate({ y: 22 }))
    .combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }));
}

// 弹窗/浮层内容入场：更Q弹的放大回弹
export function popIn(delayMs: number = 0): TransitionEffect {
  return TransitionEffect.OPACITY
    .animation({
      duration: MotionDuration.ENTER,
      curve: MotionCurves.BOUNCY,
      delay: delayMs
    })
    .combine(TransitionEffect.scale({ x: 0.8, y: 0.8 }));
}

// 卡片交错入场 + 快速淡出退场（页面状态切换时旧内容快速让位，新内容上浮弹入）
export function cardIn(delayMs: number): TransitionEffect {
  return TransitionEffect.asymmetric(
    TransitionEffect.OPACITY
      .animation({ duration: MotionDuration.ENTER, curve: MotionCurves.SOFT, delay: delayMs })
      .combine(TransitionEffect.translate({ y: 26 }))
      .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 })),
    // 退场用加速曲线：对象离开视线时应收拢加速，减速曲线会显得拖尾
    TransitionEffect.OPACITY.animation({ duration: MotionDuration.FAST, curve: Curve.FastOutLinearIn })
  );
}

// 表单内容切换：轻柔上浮入场 + 快速淡出（模式切换/面板展开收起等同级分支互换）
export function contentSwap(): TransitionEffect {
  return TransitionEffect.asymmetric(
    TransitionEffect.OPACITY
      .animation({ duration: MotionDuration.BASE, curve: MotionCurves.SOFT })
      .combine(TransitionEffect.translate({ y: 14 })),
    TransitionEffect.OPACITY.animation({ duration: MotionDuration.FAST, curve: Curve.FastOutLinearIn })
  );
}

// ---------- 挂载入场包装组件 ----------
// 用法：RevealBox({ delayMs: staggerDelay(i) }) { 卡片内容 }
// 首帧先置为透明/下沉/缩小，挂载后按 delayMs 弹入；用于新页面有条不紊地"长出来"，
// 无需每个 struct 自己维护 reveal 状态。V2：@Param 传参 + @Local 内部显隐。
@ComponentV2
export struct RevealBox {
  // 入场延迟（配合 staggerDelay 使用）
  @Param delayMs: number = 0;
  // 入场起始缩放：卡片 0.9，小块 0.94
  @Param enterScale: number = 0.9;
  // 入场起始下沉距离
  @Param enterOffsetY: number = 24;
  @BuilderParam content: () => void = this.emptyContent;
  @Local shown: boolean = false;
  private revealTimer: number = -1;

  @Builder
  emptyContent() {
  }

  aboutToAppear(): void {
    if (this.delayMs <= 0) {
      this.shown = true;
      return;
    }
    this.revealTimer = setTimeout(() => {
      this.shown = true;
    }, this.delayMs);
  }

  aboutToDisappear(): void {
    if (this.revealTimer >= 0) {
      clearTimeout(this.revealTimer);
      this.revealTimer = -1;
    }
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .opacity(this.shown ? 1 : 0)
    .translate({ y: this.shown ? 0 : this.enterOffsetY })
    .scale({ x: this.shown ? 1 : this.enterScale, y: this.shown ? 1 : this.enterScale })
    .animation({ duration: MotionDuration.ENTER, curve: MotionCurves.BOUNCY })
  }
}

// ---------- 数字脉冲包装：值变化时整块轻弹一下 ----------
// 用法：PulseOnChange({ trigger: this.total }) { 金额文本 }
@ComponentV2
export struct PulseOnChange {
  // 触发值：变化即脉冲
  @Param trigger: number = 0;
  // 脉冲峰值缩放
  @Param peakScale: number = 1.06;
  @BuilderParam content: () => void = this.emptyContent;
  @Local pulseScale: number = 1;

  @Builder
  emptyContent() {
  }

  @Monitor('trigger')
  onTrigger(): void {
    this.pulseScale = this.peakScale;
    this.getUIContext().animateTo({ curve: MotionCurves.RELEASE }, () => {
      this.pulseScale = 1;
    });
  }

  build() {
    Column() {
      this.content()
    }
    .alignItems(HorizontalAlign.Start)
    .scale({ x: this.pulseScale, y: this.pulseScale })
    .animation({ curve: MotionCurves.BOUNCY })
  }
}

// ---------- 页面转场说明（重要） ----------
// 本项目是 Navigation + 系统路由表架构，子页面转场由 NavDestination 系统转场统一负责。
// 不要在 NavDestination 页面里再用 PageTransitionEnter/Exit 或整页滑入+淡入的入场动画，
// 否则会与系统转场叠加成"双重位移"（HD-MOTION-008）。
// 页面内的局部内容变化（切换月份、展开面板）仍可用 contentSwap()/cardIn() 表达。
