import { common } from '@kit.AbilityKit';
import { hapticTick } from '../common/Haptics';
import { AnimationConfig } from './Index';
import { MotionCurves } from '../common/Motion';
import { BrandSignals, DeviceSignals } from '../common/V2Signals';
import {
  setGuideIntroDone,
  isGuideDone,
  finishGuide
} from '../common/Gameplay';

// 引导介绍页单页内容定义
interface IntroPageDef {
  image: Resource;     // 插图（应用图标 / 小鸡成长阶段图）
  title: string;
  subtitle: string;
  lines: string[];     // 详细说明行
}

// 从生活费规划出发，先介绍最常用的三个操作。
const INTRO_PAGES: IntroPageDef[] = [
  {
    image: $r('app.media.chick_stage3'),
    title: '生活费能撑到下次到账吗？',
    subtitle: '欢迎使用乌鸡记账',
    lines: [
      '在「到款前」选到账日，填手头余额或勾选账户',
      '预留房租、还款和储蓄，再试算一笔消费够不够',
      '在「本周分类」分配餐饮和出行开销，也可以单独设月预算'
    ]
  },
  {
    image: $r('app.media.chick_stage2'),
    title: '从一顿饭开始',
    subtitle: '食堂、出行、学习，点一下就能填金额',
    lines: [
      '收到生活费时，点「生活费」记一笔收入',
      '点「记一笔」也能拍小票、用语音或计算器',
      '去「统计」点分类，看看这周的钱花在了哪里'
    ]
  },
  {
    image: $r('app.media.chick_stage5'),
    title: '攒一笔毕业旅行费',
    subtitle: '在「财富」里管理账户和目标',
    lines: [
      '添加校园卡、微信等资金账户，一起查看余额和负债',
      '给存钱目标设置截止日期，看看每天需要存多少',
      '预留金额不会自动存入，实际存钱后再去目标里记录'
    ]
  },
  {
    image: $r('app.media.chick_stage4'),
    title: '和小鸡一起成长',
    subtitle: '记录每一笔，小鸡也会慢慢长大',
    lines: [
      '记账能获得成长值，连续记账还有额外加成',
      '完成记账、存钱和喂鸡任务可以赚鸡蛋币',
      '用鸡蛋币装扮小鸡的家，任务每天刷新'
    ]
  },
  {
    image: $r('app.media.foreground'),
    title: '保管好自己的账本',
    subtitle: '在「我的」里管理数据和隐私',
    lines: [
      '日常和旅行可以分开记，每个账本都有独立预算',
      '开启隐私锁，误删的账单可以去回收站找回',
      '更换设备前记得备份，保管好备份文件'
    ]
  }
];

// 引导介绍页：首启展示（Index.aboutToAppear 检测 guide_intro_done 后压入），
// 也可从「设置 → 新手引导」重新体验；完成后 pop 回上级（首页或设置页）
// 页面切换不用 Swiper，改用键控内容 + 过渡动画：点击/滑动均可靠，动画更 Q 弹
@ComponentV2
struct GuideIntroPage {
  // V2 全局信号（AppStorageV2 桥接层，替代原 @StorageProp）
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Local devSignals: DeviceSignals = DeviceSignals.connect();
  @Computed get statusBarVp(): number { return this.devSignals.statusBarVp; }
  @Computed get navBarVp(): number { return this.devSignals.navBarVp; }
  @Local curPage: number = 0;
  @Local imageBreath: number = 1;
  @Local nextBtnScale: number = 1;
  @Local skipBtnScale: number = 1;
  @Local pressedChipKey: string = '';  // 按压中的胶囊按钮 key（Q弹缩放反馈）
  // 所在导航栈：由 NavDestination.onReady 注入
  pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    // 插图呼吸：轻微缩放往复，让页面有生命感
    animateTo({
      duration: 1400,
      curve: Curve.EaseInOut,
      iterations: -1,
      playMode: PlayMode.Alternate
    }, () => {
      this.imageBreath = 1.07;
    });
  }

  // 切页：震感 + 弹簧驱动（圆点宽度等属性随之弹动）
  goToPage(target: number): void {
    if (target < 0 || target >= INTRO_PAGES.length || target === this.curPage) {
      return;
    }
    hapticTick();
    animateTo({ curve: AnimationConfig.SPRING }, () => {
      this.curPage = target;
    });
  }

  // 结束引导：标记已看过；首次结束发放新手礼包（幂等）；
  // 首启场景 pop 回主页（Index 已在栈底），重看场景 pop 回设置页
  async finishIntro(): Promise<void> {
    hapticTick();
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context) {
      this.pathStack.pop();
      return;
    }
    await setGuideIntroDone(context);
    if (!await isGuideDone(context)) {
      await finishGuide(context);
      this.getUIContext().getPromptAction().showToast({
        message: '新手礼包：鸡蛋币 +50、樱花庭院场景已解锁！',
        duration: 3000
      });
    }
    this.pathStack.pop();
  }

  build() {
    NavDestination() {
    Column() {
      // 顶部品牌行：应用图标 + 名称
      Row() {
        Image($r('app.media.foreground'))
          .width(34)
          .height(34)
          .borderRadius(9)
          .clip(true)
        Text('乌鸡记账')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .margin({ left: 8 })
      }
      .alignItems(VerticalAlign.Center)
      .margin({ top: this.statusBarVp + 18, bottom: 6 })

      // 内容区：键控切换（curPage 变化 → 旧页退场、新页弹性入场），支持左右滑动
      Stack() {
        ForEach([this.curPage], (p: number) => {
          Column() {
            // 插图：入场从小弹到大（低阻尼弹簧），平时轻微呼吸
            Column() {
              Image(INTRO_PAGES[p].image)
                .width(128)
                .height(128)
                .borderRadius(28)
                .clip(true)
                .scale({ x: this.imageBreath, y: this.imageBreath })
            }
            .transition(TransitionEffect.OPACITY
              .animation({ duration: 500, curve: AnimationConfig.SPRING })
              .combine(TransitionEffect.scale({ x: 0.35, y: 0.35 })))

            Text(INTRO_PAGES[p].title)
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .margin({ top: 22 })
              .transition(TransitionEffect.OPACITY
                .animation({ delay: 90, duration: 420, curve: AnimationConfig.SPRING })
                .combine(TransitionEffect.translate({ y: 18 })))

            Text(INTRO_PAGES[p].subtitle)
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .margin({ top: 8 })
              .transition(TransitionEffect.OPACITY
                .animation({ delay: 150, duration: 420, curve: AnimationConfig.SPRING })
                .combine(TransitionEffect.translate({ y: 14 })))

            // 详细说明行：逐条交错弹入
            Column() {
              ForEach(INTRO_PAGES[p].lines, (line: string, idx: number) => {
                Row() {
                  Column()
                    .width(6)
                    .height(6)
                    .borderRadius(3)
                    .backgroundColor(this.brandMain)
                    .margin({ right: 10 })
                  Text(line)
                    .fontSize(14)
                    .fontColor($r('app.color.text_primary'))
                    .lineHeight(21)
                    .layoutWeight(1)
                }
                .alignItems(VerticalAlign.Center)
                .width('100%')
                .margin({ top: 12 })
                .transition(TransitionEffect.OPACITY
                  .animation({ delay: 210 + idx * 80, duration: 420, curve: AnimationConfig.SPRING })
                  .combine(TransitionEffect.translate({ y: 16 })))
              }, (line: string, idx: number) => `${p}_${idx}`)
            }
            .width('100%')
            .constraintSize({ maxWidth: 300 })
            .alignItems(HorizontalAlign.Start)
            .margin({ top: 14 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .transition(TransitionEffect.asymmetric(
            // 入场：整体上浮 + 轻微放大淡入（弹簧回弹）
            TransitionEffect.OPACITY
              .animation({ duration: 450, curve: AnimationConfig.SPRING })
              .combine(TransitionEffect.translate({ y: 30 }))
              .combine(TransitionEffect.scale({ x: 0.88, y: 0.88 })),
            // 退场：快速左滑淡出，给新页让位
            TransitionEffect.OPACITY
              .animation({ duration: 200, curve: Curve.EaseIn })
              .combine(TransitionEffect.translate({ x: -46 }))
          ))
        }, (p: number) => `page_${p}`)
      }
      .width('100%')
      .layoutWeight(1)
      .gesture(PanGesture({ fingers: 1 })
        .onActionEnd((event: GestureEvent) => {
          if (event.offsetX < -50) {
            this.goToPage(this.curPage + 1);
          } else if (event.offsetX > 50) {
            this.goToPage(this.curPage - 1);
          }
        }))

      // 自定义指示点：当前页胶囊形（宽度弹簧过渡），可点击跳页
      Row() {
        ForEach(INTRO_PAGES, (page: IntroPageDef, idx: number) => {
          Column()
            .width(this.curPage === idx ? 22 : 8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(this.curPage === idx ? this.brandMain : $r('app.color.border_color'))
            .margin({ left: idx === 0 ? 0 : 6 })
            .onClick(() => { this.goToPage(idx); })
        }, (page: IntroPageDef, idx: number) => `dot_${idx}_${this.curPage === idx}`)
      }
      .margin({ bottom: 22 })

      // 底部按钮：跳过（最后一页隐藏）/ 下一页 · 开始使用
      Row() {
        if (this.curPage < INTRO_PAGES.length - 1) {
          Text('跳过')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .scale({ x: this.skipBtnScale, y: this.skipBtnScale })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                animateTo({ curve: AnimationConfig.SPRING }, () => { this.skipBtnScale = 0.9; });
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                animateTo({ curve: AnimationConfig.SPRING }, () => { this.skipBtnScale = 1; });
              }
            })
            .onClick(() => { this.finishIntro(); })
        }

        Blank().layoutWeight(1)

        Text(this.curPage < INTRO_PAGES.length - 1 ? '下一页' : '开始使用')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_white'))
          .backgroundColor(this.brandMain)
          .borderRadius(24)
          .padding({ left: 34, right: 34, top: 12, bottom: 12 })
          .scale({ x: this.nextBtnScale, y: this.nextBtnScale })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              animateTo({ curve: AnimationConfig.SPRING }, () => { this.nextBtnScale = 0.92; });
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              animateTo({ curve: AnimationConfig.SPRING }, () => { this.nextBtnScale = 1; });
            }
          })
          .onClick(() => {
            if (this.curPage < INTRO_PAGES.length - 1) {
              this.goToPage(this.curPage + 1);
            } else {
              this.finishIntro();
            }
          })
      }
      .width('100%')
      .padding({ bottom: this.navBarVp + 30 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 28, right: 28 })
    .backgroundColor($r('app.color.bg_main'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bg_main'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }

}

// 系统路由表（router_map.json）构建入口：导航栈按 name 路由到此页
@Builder
export function GuideIntroPageBuilder(name: string, param: object) {
  if (name === 'GuideIntroPage') {
    GuideIntroPage()
  }
}
