import { deviceInfo } from '@kit.BasicServicesKit';
import { uiMaterial } from '@kit.ArkUI';

// 仅修改调用方为本次 bindSheet 新建的选项，保留各弹层的尺寸、键盘避让和回调。
export function nativeSheet(options: SheetOptions): SheetOptions {
  if (deviceInfo.sdkApiVersion < 26) return options;
  if (deviceInfo.apiAvailable('26.0.0')) {
    if (!uiMaterial.isImmersiveMaterialSupported()) return options;
    // 加厚表单衬底，避免背后的金额、日历数字干扰输入。
    options.backgroundColor = undefined;
    options.blurStyle = undefined;
    options.systemMaterial = new uiMaterial.ImmersiveMaterial({ style: uiMaterial.ImmersiveStyle.THICK });
  }
  return options;
}
