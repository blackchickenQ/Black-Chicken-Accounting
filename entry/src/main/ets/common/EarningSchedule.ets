import { common } from '@kit.AbilityKit';
import {
  EarningSession,
  MAX_EARNING_SESSION_MS,
  earningSessionElapsed,
  loadEarningSettings,
  loadEarningSession,
  saveEarningSession,
  clearEarningSession,
  appendEarningRecord,
  buildScheduledSession,
  createRecordFromSession,
  loadScheduleLastKey,
  saveScheduleLastKey
} from './EarningTimer';
import { EarningLiveView } from './EarningLiveView';

// 'HH:mm' -> base 所在当日该时刻的时间戳
function todayAt(hhmm: string, base: number): number {
  const h = parseInt(hhmm.substring(0, 2), 10);
  const m = parseInt(hhmm.substring(3, 5), 10);
  const d = new Date(base);
  d.setHours(h, m, 0, 0);
  return d.getTime();
}

// ========== 赚钱计时定时调度：每天固定时段自动开始/结束（仅应用进程存活期间生效） ==========
// - 自动开始：进入设定窗口且无进行中会话时，按已保存设置创建会话（每个窗口每天仅触发一次）
// - 自动结束：到点结束调度器自己开启的会话（scheduled=true），生成历史记录但不写账单
// - 页面不在前台时由调度器续接实况窗的分钟级金额刷新（胶囊计时由系统每秒自走）
export class EarningSchedule {
  private static timerId: number = -1;
  private static context: common.UIAbilityContext | null = null;
  // 实况窗金额分钟水位线（页面销毁后续接）
  private static lastLiveMinute: number = -1;

  static start(context: common.UIAbilityContext): void {
    if (EarningSchedule.timerId >= 0) {
      return;
    }
    EarningSchedule.context = context;
    EarningSchedule.timerId = setInterval(() => {
      EarningSchedule.tick();
    }, 15000);
    // 启动即检查一次（应用在窗口内被打开时立即补开始）
    EarningSchedule.tick();
  }

  private static async tick(): Promise<void> {
    const ctx = EarningSchedule.context;
    if (ctx === null) {
      return;
    }
    try {
      const now = Date.now();
      const session = await loadEarningSession(ctx);
      // 1) 任意会话达到 8 小时上限：自动结束（实况窗规范要求单个实况窗不超过 8 小时；
      //    只生成赚钱记录，不自动入账，由用户在结算页确认）
      if (session !== null && earningSessionElapsed(session, now) >= MAX_EARNING_SESSION_MS) {
        await EarningSchedule.finishSession(ctx, session.startTs);
        return;
      }
      // 2) 定时会话到点自动结束（复核仍是同一会话，避免与页面手动结束并发）
      if (session !== null && session.scheduled && session.scheduleEndTs > 0 && now >= session.scheduleEndTs) {
        await EarningSchedule.finishSession(ctx, session.startTs);
        return;
      }
      // 3) 页面不在前台时续接实况窗金额刷新
      if (session !== null && EarningLiveView.isActive()) {
        const elapsed = earningSessionElapsed(session, now);
        const minute = Math.floor(elapsed / 60000);
        if (minute !== EarningSchedule.lastLiveMinute) {
          EarningSchedule.lastLiveMinute = minute;
          EarningLiveView.refresh(ctx, session, elapsed, session.segmentStartTs === 0);
        }
      }
      // 4) 窗口内自动开始
      const settings = await loadEarningSettings(ctx);
      if (!settings.scheduleEnabled) {
        return;
      }
      if (settings.scheduleWorkdayOnly) {
        const day = new Date(now).getDay();
        if (day === 0 || day === 6) {
          return;
        }
      }
      const startTs = todayAt(settings.scheduleStart, now);
      const endTs = todayAt(settings.scheduleEnd, now);
      if (endTs <= startTs || now < startTs || now >= endTs) {
        return;
      }
      if (session !== null) {
        return;
      }
      const d = new Date(now);
      const windowKey = `${d.getFullYear()}_${d.getMonth()}_${d.getDate()}_${startTs}`;
      if (await loadScheduleLastKey(ctx) === windowKey) {
        return;
      }
      // 二次确认期间未被并发创建
      if (await loadEarningSession(ctx) !== null) {
        return;
      }
      const newSession = buildScheduledSession(settings, now, endTs);
      await saveEarningSession(ctx, newSession);
      await saveScheduleLastKey(ctx, windowKey);
      EarningSchedule.lastLiveMinute = 0;
      EarningLiveView.start(ctx, newSession, 0, false);
      console.info(`[EarningSchedule] 定时自动开始计时: ${settings.scheduleStart} - ${settings.scheduleEnd}`);
    } catch (e) {
      console.error('[EarningSchedule] 调度检查失败', e);
    }
  }

  private static async finishSession(ctx: common.UIAbilityContext, sessionStartTs: number): Promise<void> {
    const latest = await loadEarningSession(ctx);
    if (latest === null || latest.startTs !== sessionStartTs) {
      return;
    }
    const record = createRecordFromSession(latest, Date.now());
    const saved = await appendEarningRecord(ctx, record);
    if (!saved) {
      // 记录未真正落盘：保留会话，下个 tick 继续重试，不展示虚假的“已结束”
      console.error('[EarningSchedule] 自动结束落盘失败，将于下个周期重试');
      return;
    }
    await clearEarningSession(ctx);
    EarningLiveView.stop();
    EarningSchedule.lastLiveMinute = -1;
    console.info(`[EarningSchedule] 计时自动结束（定时到点/8小时上限），已生成赚钱记录 ¥${record.amount.toFixed(2)}`);
  }
}
