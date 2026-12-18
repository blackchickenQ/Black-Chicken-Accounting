import { common, WantAgent, wantAgent } from '@kit.AbilityKit';
import { liveViewManager } from '@kit.LiveViewKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { EarningSession, computeEarnedAmount } from './EarningTimer';

// 赚钱计时实况窗固定 ID（应用内唯一即可）
const EARNING_VIEW_ID = 1001;
// 主题金：与 resources 中 income_gold 保持一致
const GOLD = '#FFF5A623';

// ========== 赚钱计时实况窗：状态栏计时胶囊 + 通知/锁屏已赚金额卡片 ==========
// 未开通实况窗权益或用户关闭实况窗开关时静默降级，不影响计时功能
export class EarningLiveView {
  // 当前展示中的实况窗实例（进程存活期间持有；进程被杀由 lifeCycleMode 自动关闭）
  private static view: liveViewManager.LiveView | null = null;
  // 点击实况窗拉起应用的 WantAgent（构建一次复用）
  private static cachedClickAction: WantAgent | null = null;

  static isActive(): boolean {
    return EarningLiveView.view !== null;
  }

  // 开启计时/恢复会话时创建实况窗（仅应用前台时调用）
  static async start(context: common.UIAbilityContext, session: EarningSession,
    elapsedMs: number, paused: boolean): Promise<void> {
    if (EarningLiveView.view !== null) {
      return;
    }
    try {
      if (!await liveViewManager.isLiveViewEnabled()) {
        console.info('[EarningLiveView] 实况窗开关未开启，跳过');
        return;
      }
      const view = await EarningLiveView.buildView(context, session, elapsedMs, paused);
      await liveViewManager.startLiveView(view);
      EarningLiveView.view = view;
      console.info('[EarningLiveView] 实况窗已创建');
    } catch (e) {
      EarningLiveView.view = null;
      const err = e as BusinessError;
      console.error(`[EarningLiveView] 创建实况窗失败 code=${err.code} msg=${err.message}`);
    }
  }

  // 每分钟同步金额 / 暂停状态变化时刷新（状态栏计时胶囊由系统每秒自走）
  static async refresh(context: common.UIAbilityContext, session: EarningSession,
    elapsedMs: number, paused: boolean): Promise<void> {
    if (EarningLiveView.view === null) {
      return;
    }
    try {
      const view = await EarningLiveView.buildView(context, session, elapsedMs, paused);
      await liveViewManager.updateLiveView(view);
      EarningLiveView.view = view;
    } catch (e) {
      const err = e as BusinessError;
      console.error(`[EarningLiveView] 更新实况窗失败 code=${err.code} msg=${err.message}`);
    }
  }

  // 结束计时时关闭实况窗
  static async stop(): Promise<void> {
    const view = EarningLiveView.view;
    if (view === null) {
      return;
    }
    EarningLiveView.view = null;
    try {
      await liveViewManager.stopLiveView(view);
      console.info('[EarningLiveView] 实况窗已关闭');
    } catch (e) {
      const err = e as BusinessError;
      console.error(`[EarningLiveView] 关闭实况窗失败 code=${err.code} msg=${err.message}`);
    }
  }

  // 组装实况窗请求体：强调文本模板（大字金额）+ 计时器胶囊
  private static async buildView(context: common.UIAbilityContext, session: EarningSession,
    elapsedMs: number, paused: boolean): Promise<liveViewManager.LiveView> {
    const amount = computeEarnedAmount(session, elapsedMs);
    const amountText = `¥${amount.toFixed(2)}`;
    const content: liveViewManager.RichText[] = [
      { text: '已赚 ' },
      { text: amountText, textColor: GOLD },
      { text: ` · ${EarningLiveView.modeText(session)}` }
    ];
    const layout: liveViewManager.PickupLayout = {
      layoutType: liveViewManager.LayoutType.LAYOUT_TYPE_PICKUP,
      title: '已赚金额',
      content: amountText,
      underlineColor: GOLD
    };
    const capsule: liveViewManager.TimerCapsule = {
      type: liveViewManager.CapsuleType.CAPSULE_TYPE_TIMER,
      status: 1,
      backgroundColor: GOLD,
      time: elapsedMs,
      isCountdown: false,
      isPaused: paused
    };
    const view: liveViewManager.LiveView = {
      id: EARNING_VIEW_ID,
      event: 'TIMER',
      isMute: true,
      // 应用进程结束后系统自动关闭实况窗，避免残留“计时中”
      lifeCycleMode: liveViewManager.LifeCycleMode.AUTO_STOP_WHEN_APP_TERMINATE,
      liveViewData: {
        primary: {
          title: paused ? '赚钱计时已暂停' : '赚钱计时中',
          content: content,
          keepTime: 0,
          clickAction: await EarningLiveView.buildClickAction(context),
          layoutData: layout
        },
        capsule: capsule
      }
    };
    return view;
  }

  // 点击实况窗回到应用
  private static async buildClickAction(context: common.UIAbilityContext): Promise<WantAgent> {
    if (EarningLiveView.cachedClickAction !== null) {
      return EarningLiveView.cachedClickAction;
    }
    const info: wantAgent.WantAgentInfo = {
      wants: [{
        bundleName: context.applicationInfo.name,
        abilityName: 'EntryAbility'
      }],
      actionType: wantAgent.OperationType.START_ABILITIES,
      requestCode: 0,
      actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
    };
    EarningLiveView.cachedClickAction = await wantAgent.getWantAgent(info);
    return EarningLiveView.cachedClickAction;
  }

  private static modeText(session: EarningSession): string {
    return session.mode === 'fixed'
      ? `总价 ¥${session.fixedTotal}`
      : `时薪 ¥${session.hourlyRate}/小时`;
  }
}
