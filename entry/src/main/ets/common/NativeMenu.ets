import { deviceInfo } from '@kit.BasicServicesKit';
import { LengthMetrics, uiMaterial } from '@kit.ArkUI';
import { MotionCurves, MotionDuration } from './Motion';

// 标题栏固定在顶部，展开与收起共用靠近右上按钮的锚点。
// 列表操作可能贴近下边缘，交给系统按剩余空间选择方向和动效。
export function rightMenuOptions(inHeader: boolean): MenuOptions {
  const options = nativeMenuOptions(Placement.BottomRight);
  if (inHeader) {
    options.transition = TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.animation({ duration: MotionDuration.FAST, curve: Curve.EaseOut })
        .combine(TransitionEffect.scale({ x: 0.84, y: 0.72, centerX: '90%', centerY: '0%' })
          .animation({ curve: MotionCurves.SETTLE }))
        .combine(TransitionEffect.translate({ y: -8 }).animation({ curve: MotionCurves.SETTLE })),
      TransitionEffect.OPACITY.animation({ duration: MotionDuration.FAST, curve: Curve.EaseIn })
        .combine(TransitionEffect.scale({ x: 0.9, y: 0.8, centerX: '90%', centerY: '0%' }))
        .combine(TransitionEffect.translate({ y: -8 }))
    );
  }
  return options;
}

export function nativeMenuOptions(placement: Placement): MenuOptions {
  const options: MenuOptions = { placement: placement };
  if (deviceInfo.sdkApiVersion < 26) return options;
  if (deviceInfo.apiAvailable('26.0.0')) {
    options.targetSpace = LengthMetrics.vp(6);
    if (uiMaterial.isImmersiveMaterialSupported()) {
      options.systemMaterial = new uiMaterial.ImmersiveMaterial({ style: uiMaterial.ImmersiveStyle.THICK });
    }
  }
  return options;
}
