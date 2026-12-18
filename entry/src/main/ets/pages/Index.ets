import { nativeSheet } from '../common/NativeSheet';
import { MonthDesk } from './MonthDesk';
import { CampusInbox } from './CampusInbox';
import { EXPECTED_KEY, REIMBURSE_KEY, SPLIT_KEY, ExpectedIncome, ReimburseItem, commitStrings, StoreChange } from '../common/LedgerPosting';
import { FlowBill, SplitRecord, linkLegacySplits, applyBalance, amountInCents, pendingTotals, totalBalance } from '../common/CampusFlows';
import { CampusBudget, PlanActivity, PlanAccount, CashSummary, CAMPUS_PLAN_KEY,
  emptyBudget, planActivity, cashSummary, readBudget } from '../common/CampusBudget';
import { CashCard, WeekCard } from './PlanPanel';
import { AppChip } from '../common/AppChip';
import { AppSegment } from '../common/AppSegment';
import { BudgetPlannerSheet } from './BudgetPlannerSheet';
import { LivingPlan, livingPlan, budgetAfterReserve } from '../common/LivingPlan';
import { promptAction } from '@kit.ArkUI';
import { ConfigurationConstant } from '@kit.AbilityKit';
import dataPreferences from '@ohos.data.preferences';
import { picker } from '@kit.CoreFileKit';
import { systemShare } from '@kit.ShareKit';
import { common } from '@kit.AbilityKit';
import { BusinessError, deviceInfo } from '@kit.BasicServicesKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { fileUri } from '@kit.CoreFileKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { HdsTabs, HdsTabsController, hdsMaterial, HdsTabsFloatingStyle } from '@kit.UIDesignKit';
import ExcelJS from '@archermind/exceljs';
import { taskpool } from '@kit.ArkTS';
import { util } from '@kit.ArkTS';
import { window } from '@kit.ArkUI';
import { LengthMetrics, SegmentButtonV2ItemOptions, SymbolGlyphModifier, uiMaterial } from '@kit.ArkUI';
import { nativeMenuOptions, rightMenuOptions } from '../common/NativeMenu';
import notificationManager from '@ohos.notificationManager';
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { CalendarTab } from './CalendarTab';
import { WealthTab, SavingGoal, CreditAccount } from './WealthTab';
import { WealthSignals, BrandSignals, ColorModeSignals, DeviceSignals } from '../common/V2Signals';
import { CategoryManageParams } from './CategoryManagePage';
import { ASSET_PALETTE, getChartPalette, applyBrandTheme, BRAND_THEMES, BRAND_THEME_INDEX_KEY, BrandThemePreset, withAlpha } from '../common/AppTheme';
import {
  getLevelInfo,
  addXp,
  loadXp,
  loadUnlocked,
  checkAndUnlock,
  buildCriteriaFromPrefs,
  AchievementDef
} from '../common/Achievements';
import { getStreakMultiplier, markDailyTask, dropCoinsIntoPiggy, boostTravel, trackFortuneBill } from '../common/Gameplay';
import { trackPlaygroundOnBill } from '../common/GameplayPlus';
import { HandIcon } from '../common/HandIcon';
import { curves } from '@kit.ArkUI';
import { AnimatorOptions, AnimatorResult } from '@kit.ArkUI';
import { updateAllWidgetCards } from '../entryformability/EntryFormAbility';
import { isPinSet, savePin, clearPin, verifyPin, saveBackupPassword, isBackupSet,
  verifyBackupPassword, saveLockHint, getLockHint, saveFingerprintUnlockEnabled,
  getFingerprintUnlockEnabled, HuaweiAccountInfo, saveHuaweiAccountInfo,
  loadHuaweiAccountInfo, clearHuaweiAccountInfo } from '../common/PrivacyLock';
import { userAuth } from '@kit.UserAuthenticationKit';
import { ReminderItem, ReminderInput, ReminderCreditAccount, ReminderSavingGoal, buildReminders } from '../common/Reminders';
import { authentication } from '@kit.AccountKit';
import { pickBillPhotos, takeBillPhoto, deleteBillPhotos, clearAllBillPhotos, MAX_BILL_PHOTOS, sandboxPathFromUri } from '../common/BillPhotos';
import { recognizeBillInfo, pickPayment, OcrBillInfo } from '../common/BillOcr';
import { rotateBillPhoto, enhanceBillPhoto } from '../common/BillPhotoEdit';
import { requestMicPermission, parseVoiceBillText, VoiceBillParse, VoiceInputEngine } from '../common/VoiceBill';
import { requestLocationPermission, getCurrentLocationName } from '../common/BillLocation';
import { zlib } from '@kit.BasicServicesKit';
import { pdfService } from '@kit.PDFKit';
import { image } from '@kit.ImageKit';
import { hapticTick } from '../common/Haptics';
import { MotionCurves, MotionDuration, PRESS_FEEDBACK, CARD_FEEDBACK, panelSwap, segmentSwap, staggerDelay, RevealBox, contentSwap } from '../common/Motion';
import { WujiCompanion } from './WujiCompanion';
import { QuickTile } from './QuickTile';
import { AnimatedNumber } from '../common/AnimatedNumber';
import { CalculatorSheet } from '../common/CalculatorSheet';
import { formatCalcAmount } from '../common/CalcExpr';
import { BillListSkeleton, EmptyState } from '../common/Skeleton';
import { ShakeHelper } from '../common/ShakeHelper';
import { pasteboard } from '@kit.BasicServicesKit';
import { countsAsExpense, countsAsIncome, isFundFlow, isTransfer, normalizeTxn, txnLabel, txnSign,
  TXN_EXPENSE, TXN_INCOME, TXN_TRANSFER, TXN_LEND, TXN_BORROW,
  TXN_PICKER_KEYS, TXN_PICKER_LABELS } from '../common/TxnType';


// ---------- 1. 全局动画配置 ----------
export class AnimationConfig {
  static DURATION: number = 310;
  static CURVE: Curve = Curve.EaseInOut;
  static LIST_DURATION: number = 300;
  // Q弹弹簧曲线：按压回弹（阻尼小，弹跳明显）
  static SPRING: curves.ICurve = curves.springMotion(0.4, 0.6);
  // 柔和弹簧曲线：内容切换、弹窗（阻尼大，轻微回弹）
  static SPRING_SOFT: curves.ICurve = curves.springMotion(0.5, 0.8);
}

// 云服务能力开关：置为 false 可隐藏华为账号登录、记账提醒（代理提醒）入口（如调试签名不支持时）
export const CLOUD_FEATURES_ENABLED: boolean = true;

// ---------- 2. 分类定义 ----------
export const CATEGORIES: string[] = ['餐饮', '交通', '购物', '娱乐', '医疗', '教育', '其他'];
export const CATEGORY_COLORS: Record<string, string> = {
  '餐饮': '#FF6B6B',
  '交通': '#4ECDC4',
  '购物': '#45B7D1',
  '娱乐': '#FFA94D',
  '医疗': '#A29BFE',
  '教育': '#FD79A8',
  '其他': '#B2BEC3'
};

interface AssetCategory {
  name: string;
  amount: number;
  initial?: number;
}

// ---------- 3. 多账本定义 ----------
export const DEFAULT_LEDGER_ID: number = 1;

export interface LedgerItem {
  id: number;
  name: string;
  icon: string;
  color: string;
  categories: string[];
  createdAt: number;
  isDefault: boolean;
}

// 账本可选图标（sys.symbol 名称已在 SDK sysResource.js 中验证）
export const LEDGER_ICON_KEYS: string[] = [
  'book', 'house', 'airplane', 'briefcase', 'cart', 'gift', 'heart',
  'pawprint', 'gamecontroller', 'graduationcap', 'creditcard', 'wallet',
  'car', 'fork_knife', 'lightbulb', 'leaf'
];

export function getLedgerIconResource(iconKey: string): Resource {
  switch (iconKey) {
    case 'house':
      return $r('sys.symbol.house');
    case 'airplane':
      return $r('sys.symbol.airplane');
    case 'briefcase':
      return $r('sys.symbol.briefcase');
    case 'cart':
      return $r('sys.symbol.cart');
    case 'gift':
      return $r('sys.symbol.gift');
    case 'heart':
      return $r('sys.symbol.heart');
    case 'pawprint':
      return $r('sys.symbol.pawprint');
    case 'gamecontroller':
      return $r('sys.symbol.gamecontroller');
    case 'graduationcap':
      return $r('sys.symbol.graduationcap');
    case 'creditcard':
      return $r('sys.symbol.creditcard');
    case 'wallet':
      return $r('sys.symbol.wallet');
    case 'car':
      return $r('sys.symbol.car');
    case 'fork_knife':
      return $r('sys.symbol.fork_knife');
    case 'lightbulb':
      return $r('sys.symbol.lightbulb');
    case 'leaf':
      return $r('sys.symbol.leaf');
    default:
      return $r('sys.symbol.book');
  }
}

// 剪贴板金额提取：依次尝试「¥/￥开头」「金额：xx」「xx元/块结尾」三种常见写法，识别失败返回 null
function extractClipAmount(text: string): number | null {
  const currencyMatch: RegExpMatchArray | null = text.match(/(?:¥|￥)\s*([0-9]+(?:\.[0-9]{1,2})?)/);
  if (currencyMatch !== null) {
    const v: number = Number(currencyMatch[1]);
    if (v > 0) {
      return v;
    }
  }
  const labelMatch: RegExpMatchArray | null = text.match(/金额[:：]?\s*([0-9]+(?:\.[0-9]{1,2})?)/);
  if (labelMatch !== null) {
    const v: number = Number(labelMatch[1]);
    if (v > 0) {
      return v;
    }
  }
  const suffixMatch: RegExpMatchArray | null = text.match(/([0-9]+(?:\.[0-9]{1,2})?)\s*(?:元|块)/);
  if (suffixMatch !== null) {
    const v: number = Number(suffixMatch[1]);
    if (v > 0) {
      return v;
    }
  }
  return null;
}

// 文件名安全化：去掉文件名非法字符并限长（报销包小票图片命名用）
function sanitizeFileNamePart(name: string): string {
  let cleaned: string = name.replace(/[\\/:*?"<>|\r\n\t]+/g, '_');
  if (cleaned.length > 20) {
    cleaned = cleaned.substring(0, 20);
  }
  cleaned = cleaned.trim();
  return cleaned.length > 0 ? cleaned : 'bill';
}

// 按字符数截断文本（PDF 行内空间有限，超长用途/分类截断用）
function truncateText(text: string, maxChars: number): string {
  if (text.length <= maxChars) {
    return text;
  }
  return text.substring(0, maxChars - 1) + '…';
}

// 分类取色：内置分类用固定色，自定义分类按名称哈希取调色板颜色
export function getCategoryColor(category: string): string {
  const color = CATEGORY_COLORS[category];
  if (color !== undefined) {
    return color;
  }
  const palette: string[] = [
    '#FF6B6B', '#4ECDC4', '#45B7D1', '#FFA94D', '#A29BFE',
    '#FD79A8', '#00B894', '#E17055', '#6C5CE7', '#FDCB6E'
  ];
  let hash: number = 0;
  for (let i = 0; i < category.length; i++) {
    hash = (hash * 31 + category.charCodeAt(i)) % 1000000;
  }
  return palette[hash % palette.length];
}

// 记账草稿：记一笔表单未保存关闭时自动暂存，下次打开直接恢复（不含照片，临时 URI 不可靠）
interface BillAddDraft {
  name: string;
  amount: string;
  dateMs: number;
  category: string;
  type: string;  // '收入' | '支出'
  source: string;
  tags: string[];
  location: string;
  savedAt: number;
  txnType?: string;
  transferTo?: string;
  counterparty?: string;
}

// 新增账单入参（跨组件传递，避免超长位置参数）
export interface AddBillInput {
  name: string;
  amount: number;
  type: '收入' | '支出';
  date: Date;
  category: string;
  source: string;
  tags: string[];
  photos: string[];
  location: string;
  txnType: string;
  transferTo: string;
  counterparty: string;
}

// ========== 添加账单弹层（原生半模态 bindSheet，构建器见 Index.AddSheetBuilder） ==========
// V2 状态管理：@Local 内部输入状态 + @Param 父组件数据/回调 + @Computed 全局信号
@ComponentV2
struct AddBillSheetContent {
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Param onClose: (saved?: boolean) => void = () => {};
  @Local colorModeSignals: ColorModeSignals = ColorModeSignals.connect();
  @Computed get currentColorMode(): ConfigurationConstant.ColorMode { return this.colorModeSignals.mode; }
  // 当前账本的分类列表（由父组件传入）
  @Param categories: string[] = ['其他'];
  @Local inputName: string = '';
  @Local inputAmount: string = '';
  @Local selectedType: '收入' | '支出' = '支出';
  @Local selectedTxn: string = TXN_EXPENSE;   // 业务类型：支出/收入/转账
  @Local transferTo: string = '';            // 转账目标账户
  @Local counterpartyName: string = '';      // 借出/借入对象
  @Local selectedDate: Date = new Date();
  @Local selectedCategory: string = '其他';
  @Local selectedSource: string = '现金';
  @Local sourceList: string[] = ['现金', '微信', '支付宝', '银行卡'];
  @Local inputTags: string = '';  // 标签输入框内容
  @Local selectedTags: string[] = [];  // 已选择的标签列表
  @Local availableTags: string[] = [];  // 已有的标签列表
  @Local selectedPhotos: string[] = [];  // 已选小票图片
  @Local ocrRunning: boolean = false;  // 小票 OCR 识别中
  @Local previewPhotoUri: string = '';  // 全屏预览的小票图片
  @Local previewPhotoShow: boolean = false;  // 全屏预览显隐
  // OCR 结果可编辑确认
  @Local ocrConfirmShow: boolean = false;
  @Local ocrEditAmount: string = '';
  @Local ocrEditName: string = '';
  @Local ocrEditDateMs: number = 0;
  @Local ocrEditHasDate: boolean = false;
  @Local ocrEditSource: string = '';
  // 小票图片优化（旋转/增强后再 OCR）
  @Local photoEditShow: boolean = false;
  @Local photoEditUri: string = '';
  @Local photoEditBusy: boolean = false;
  // 语音记账
  @Local voiceSheetShow: boolean = false;
  @Local voiceListening: boolean = false;
  @Local voiceText: string = '';
  private voiceEngine: VoiceInputEngine = new VoiceInputEngine();
  private formScroller: Scroller = new Scroller();
  private resetFormScroll(): void {
    try {
      this.formScroller.scrollEdge(Edge.Top);
    } catch (e) {
      console.error('重置记账滚动失败', e);
    }
  }
  // 消费地点记录：定位 + 逆地理编码得到的可读地名
  @Local selectedLocation: string = '';
  @Local locationLoading: boolean = false;
  @Local pressedChipKey: string = '';  // 按压中的胶囊按钮 key（Q弹缩放反馈）
  @Local cancelBtnScale: number = 1;  // 取消按钮按压缩放
  @Local amountFocused: boolean = false;
  @Local amountError: boolean = false;
  @Local amountNudge: number = 0;
  @Local formOffset: number = 0;
  @Local confirmBtnScale: number = 1;  // 添加按钮按压缩放
  submitted: boolean = false;  // 是否已提交（取消时清理未使用的图片文件）
  @Local savingBill: boolean = false;
  @Local savedThisSession: boolean = false;  // 本次已成功保存：关闭时不再写记账草稿
  @Local calcSheetShow: boolean = false;  // 金额计算器弹层显隐

  // 打开弹层时预填的金额（剪贴板识别到金额后带值打开记一笔）；空串表示不预填
  @Local formDevice: DeviceSignals = DeviceSignals.connect();
  @Param presetDay: number = 0;
  @Param presetAmount: string = '';
  @Param ledgerId: number = DEFAULT_LEDGER_ID;
  @Param scene: string = '';
  @Param sceneCategory: string = '';
  @Local restoredDraft: boolean = false;
  @Local draftReady: boolean = false;
  private closed: boolean = false;

  private initialCategory(): string {
    if (this.categories.includes(this.sceneCategory)) return this.sceneCategory;
    if (this.scene.length && this.categories.includes('其他')) return '其他';
    return this.categories.length ? this.categories[0] : '其他';
  }

  // 记账业务类型：支出 / 收入 / 转账 / 借出 / 借入（系统分段控件）
  private txnTypeItems: SegmentButtonV2ItemOptions[] = [
    { text: TXN_PICKER_LABELS[TXN_EXPENSE] },
    { text: TXN_PICKER_LABELS[TXN_INCOME] },
    { text: TXN_PICKER_LABELS[TXN_TRANSFER] },
    { text: TXN_PICKER_LABELS[TXN_LEND] },
    { text: TXN_PICKER_LABELS[TXN_BORROW] }
  ];

  private txnTypeIndex(): number {
    const idx: number = TXN_PICKER_KEYS.indexOf(this.selectedTxn);
    return idx >= 0 ? idx : 0;
  }

  // 转账默认转入账户：取第一个与转出账户不同的账户
  private pickDefaultTransferTo(): void {
    for (const item of this.sourceList) {
      if (item !== this.selectedSource) {
        this.transferTo = item;
        return;
      }
    }
    this.transferTo = '';
  }

  private isTransferMode(): boolean {
    return this.selectedTxn === TXN_TRANSFER;
  }

  // 资金往来类（转账 / 借出 / 借入）不选消费分类
  private isFundOnlyMode(): boolean {
    return this.selectedTxn !== TXN_EXPENSE && this.selectedTxn !== TXN_INCOME;
  }

  // 借出 / 借入需要填写往来对象
  private needsCounterparty(): boolean {
    return this.selectedTxn === TXN_LEND || this.selectedTxn === TXN_BORROW;
  }

  private submitLabel(): string {
    if (this.selectedTxn === TXN_TRANSFER) return '记下转账';
    if (this.selectedTxn === TXN_LEND) return '记下借出';
    if (this.selectedTxn === TXN_BORROW) return '记下借入';
    return this.selectedType === '收入' ? '记下收入' : '记下支出';
  }


  // 第 42 行附近
  @Param onAddBill: (input: AddBillInput) => Promise<boolean> =
    async (input: AddBillInput): Promise<boolean> => false;

  // 添加小票图片：先弹菜单选择「当场拍照」或「从图库选择」，成功后拷贝到沙箱并自动端侧 OCR 预填金额/日期
  async choosePhotos() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const remain = MAX_BILL_PHOTOS - this.selectedPhotos.length;
      if (remain <= 0) {
        return;
      }
      const menu = await this.getUIContext().getPromptAction().showActionMenu({
        title: '添加小票图片',
        buttons: [
          { text: '当场拍照', color: this.brandMain },
          { text: '从图库选择', color: this.brandMain }
        ]
      });
      let saved: string[] = [];
      if (menu.index === 0) {
        saved = await takeBillPhoto(context);
      } else if (menu.index === 1) {
        saved = await pickBillPhotos(context, remain);
      }
      if (saved.length > 0) {
        this.selectedPhotos = [...this.selectedPhotos, ...saved];
        // 打开小票图片优化层：可旋转/增强后再 OCR
        this.photoEditUri = saved[0];
        this.photoEditShow = true;
      }
    } catch (e) {
      console.error('选择账单图片失败: ' + JSON.stringify(e));
    }
  }

  // 小票 OCR：端侧识别金额/日期/商户/支付方式，弹出可编辑确认层，用户核对后再填入表单
  async fillFromOcr(photoUri: string) {
    if (this.ocrRunning) {
      return;
    }
    this.ocrRunning = true;
    try {
      const info: OcrBillInfo | null = await recognizeBillInfo(photoUri);
      if (info === null) {
        this.getUIContext().getPromptAction().showToast({ message: '小票识别失败，请手动填写', duration: 2000 });
        return;
      }
      // 清空上次编辑态后回填本次识别结果
      this.ocrEditAmount = '';
      this.ocrEditName = '';
      this.ocrEditHasDate = false;
      this.ocrEditDateMs = this.selectedDate.getTime();
      this.ocrEditSource = '';
      let foundAny: boolean = false;
      if (info.hasAmount) {
        this.ocrEditAmount = info.amount.toFixed(2);
        foundAny = true;
      }
      if (info.hasDate) {
        this.ocrEditDateMs = info.dateMs;
        this.ocrEditHasDate = true;
        foundAny = true;
      }
      if (info.hasMerchant) {
        this.ocrEditName = info.merchant;
        foundAny = true;
      }
      const payment: string | null = pickPayment(info.fullText, this.sourceList);
      if (payment !== null) {
        this.ocrEditSource = payment;
      }
      if (!foundAny && payment === null) {
        this.getUIContext().getPromptAction().showToast({ message: '未从小票识别到有效信息', duration: 2000 });
        return;
      }
      this.ocrConfirmShow = true;
    } finally {
      this.ocrRunning = false;
    }
  }

  // 确认 OCR 结果：把编辑后的值填入表单
  applyOcrConfirm(): void {
    const amountInput: string = this.ocrEditAmount.trim();
    if (amountInput.length > 0) {
      const amount: number = Number(amountInput);
      if (!Number.isNaN(amount) && amount > 0) {
        this.inputAmount = amount.toFixed(2);
      }
    }
    const nameInput: string = this.ocrEditName.trim();
    if (nameInput.length > 0) {
      this.inputName = nameInput;
    }
    if (this.ocrEditHasDate) {
      this.selectedDate = new Date(this.ocrEditDateMs);
    }
    if (this.ocrEditSource.length > 0 && this.sourceList.indexOf(this.ocrEditSource) !== -1) {
      this.selectedSource = this.ocrEditSource;
    }
    this.ocrConfirmShow = false;
  }

  // 替换沙箱中的小票图片 URI（编辑后生成新文件）
  replacePhotoUri(oldUri: string, newUri: string): void {
    this.selectedPhotos = this.selectedPhotos.map((uri: string): string => uri === oldUri ? newUri : uri);
  }

  // 小票图片优化操作：left/right 旋转 90 度，enhance 灰度增强
  async runPhotoEdit(kind: string): Promise<void> {
    if (this.photoEditBusy || this.photoEditUri.length === 0) {
      return;
    }
    this.photoEditBusy = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      let newUri: string = '';
      if (kind === 'left') {
        newUri = await rotateBillPhoto(context, this.photoEditUri, -90);
      } else if (kind === 'right') {
        newUri = await rotateBillPhoto(context, this.photoEditUri, 90);
      } else {
        newUri = await enhanceBillPhoto(context, this.photoEditUri);
      }
      if (newUri.length > 0) {
        this.replacePhotoUri(this.photoEditUri, newUri);
        this.photoEditUri = newUri;
      }
    } catch (e) {
      console.error('小票图片处理失败: ' + JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: '图片处理失败', duration: 1500 });
    } finally {
      this.photoEditBusy = false;
    }
  }

  // 完成图片优化：关闭编辑层并开始 OCR
  finishPhotoEdit(): void {
    this.photoEditShow = false;
    const uri: string = this.photoEditUri;
    this.photoEditUri = '';
    if (uri.length > 0) {
      this.fillFromOcr(uri);
    }
  }

  // 跳过图片优化：保留原图且不做 OCR
  cancelPhotoEdit(): void {
    this.photoEditShow = false;
    this.photoEditUri = '';
  }

  // 语音记账入口：申请麦克风权限 → 初始化端侧引擎 → 打开聆听面板
  async startVoiceInput(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const granted: boolean = await requestMicPermission(context);
    if (!granted) {
      this.getUIContext().getPromptAction().showToast({ message: '需要麦克风权限才能语音记账', duration: 2000 });
      return;
    }
    const ready: boolean = await this.voiceEngine.ensureEngine();
    if (!ready) {
      this.getUIContext().getPromptAction().showToast({ message: '语音引擎初始化失败', duration: 2000 });
      return;
    }
    this.voiceText = '';
    this.voiceListening = true;
    this.voiceSheetShow = true;
    this.voiceEngine.start(
      (text: string, isLast: boolean): void => {
        this.voiceText = text;
      },
      (): void => {
        this.applyVoiceText();
      },
      (message: string): void => {
        // 面板已关闭（用户取消/已应用）时忽略引擎后续回调
        if (!this.voiceSheetShow) {
          return;
        }
        this.voiceSheetShow = false;
        this.voiceListening = false;
        this.getUIContext().getPromptAction().showToast({ message: '语音识别失败：' + message, duration: 2000 });
      }
    );
  }

  // 解析语音识别文本并填入表单
  applyVoiceText(): void {
    if (!this.voiceSheetShow) {
      return;
    }
    this.voiceListening = false;
    const parsed: VoiceBillParse = parseVoiceBillText(this.voiceText, this.categories, this.sourceList);
    let filled: boolean = false;
    if (parsed.hasAmount) {
      this.inputAmount = parsed.amount.toFixed(2);
      filled = true;
    }
    if (parsed.name.length > 0) {
      this.inputName = parsed.name;
      filled = true;
    }
    if (parsed.isIncome) {
      this.selectedType = '收入';
      this.selectedTxn = TXN_INCOME;
    }
    if (parsed.categoryHint.length > 0) {
      this.selectedCategory = parsed.categoryHint;
      filled = true;
    }
    if (parsed.sourceHint.length > 0) {
      this.selectedSource = parsed.sourceHint;
    }
    this.voiceSheetShow = false;
    this.getUIContext().getPromptAction().showToast({ message: filled ? '语音识别完成，请核对信息' : '没听清，再试一次吧', duration: 2000 });
  }

  // 说完了：结束录音，等待最终识别结果
  finishVoiceInput(): void {
    this.voiceListening = false;
    this.voiceEngine.finishSession();
  }

  // 取消语音记账
  cancelVoiceInput(): void {
    this.voiceSheetShow = false;
    this.voiceListening = false;
    this.voiceEngine.cancelSession();
  }

  // 记地点：申请定位权限 → 获取当前位置并逆地理编码为可读地名（市/区/路）
  async getBillLocation(): Promise<void> {
    if (this.locationLoading) {
      return;
    }
    this.locationLoading = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const granted: boolean = await requestLocationPermission(context);
      if (!granted) {
        this.getUIContext().getPromptAction().showToast({ message: '需要定位权限才能记录消费地点', duration: 2000 });
        return;
      }
      const name: string | null = await getCurrentLocationName(context);
      if (name === null) {
        this.getUIContext().getPromptAction().showToast({ message: '定位失败，请检查位置服务是否开启', duration: 2000 });
        return;
      }
      this.selectedLocation = name;
      hapticTick();
    } finally {
      this.locationLoading = false;
    }
  }

  // 清除已记录的地点
  clearLocation(): void {
    this.selectedLocation = '';
  }

  closePhotoPreview(): void {
    this.previewPhotoShow = false;
  }

  // 全屏预览小票图片，点击任意处关闭
  @Builder
  PhotoPreviewBuilder() {
    Column() {
      Image(this.previewPhotoUri)
        .objectFit(ImageFit.Contain)
        .width('100%')
        .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0,0,0,0.92)')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.closePhotoPreview(); })
  }

  // OCR 识别结果确认层：识别值可编辑，核对后再填入表单
  @Builder
  OcrConfirmBuilder() {
    Column({ space: 14 }) {
      Text('小票识别结果')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text('识别可能有误，请核对修改后再填入')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      TextInput({ placeholder: '金额', text: this.ocrEditAmount })
        .type(InputType.NUMBER_DECIMAL)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .backgroundColor($r('app.color.card_bg'))
        .borderRadius(12)
        .borderColor($r('app.color.border_color'))
        .borderWidth(1)
        .padding({ left: 16, right: 16 })
        .height(44)
        .fontSize(15)
        .onChange((val: string) => { this.ocrEditAmount = val; })

      TextInput({ placeholder: '用途 / 商户', text: this.ocrEditName })
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .backgroundColor($r('app.color.card_bg'))
        .borderRadius(12)
        .borderColor($r('app.color.border_color'))
        .borderWidth(1)
        .padding({ left: 16, right: 16 })
        .height(44)
        .fontSize(15)
        .onChange((val: string) => { this.ocrEditName = val; })

      Row() {
        Text('日期：')
          .fontSize(15)
          .fontColor($r('app.color.text_secondary'))
        DatePicker({ selected: new Date(this.ocrEditDateMs) })
          .onChange((value: DatePickerResult) => {
            const year = value.year ?? new Date().getFullYear();
            const month = value.month ?? new Date().getMonth();
            const day = value.day ?? new Date().getDate();
            this.ocrEditDateMs = new Date(year, month, day).getTime();
            this.ocrEditHasDate = true;
          })
          .layoutWeight(1)
      }
      .width('100%')

      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.sourceList, (source: string) => {
          Button(source)
            .type(ButtonType.Capsule)
            .backgroundColor(this.ocrEditSource === source ? this.brandMain : $r('app.color.category_btn_bg'))
            .fontColor(this.ocrEditSource === source ? $r('app.color.text_white') : $r('app.color.text_primary'))
            .borderColor(this.ocrEditSource === source ? this.brandMain : 'transparent')
            .borderWidth(1)
            .padding({ left: 14, right: 14 })
            .height(32)
            .fontSize(13)
            .margin({ right: 6, bottom: 6 })
            .onClick(() => {
              hapticTick();
              this.ocrEditSource = source;
            })
        }, (source: string) => source)
      }
      .width('100%')

      Row({ space: 10 }) {
        Button('放弃')
          .layoutWeight(1)
          .height(42)
          .fontSize(15)
          .backgroundColor($r('app.color.card_bg'))
          .fontColor($r('app.color.text_secondary'))
          .borderRadius(21)
          .onClick(() => { this.ocrConfirmShow = false; })
        Button('确认填入')
          .layoutWeight(1)
          .height(42)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(21)
          .onClick(() => {
            hapticTick();
            this.applyOcrConfirm();
          })
      }
      .width('100%')
      .margin({ top: 4 })
    }
    .padding({ left: 20, right: 20, top: 20, bottom: 24 })
  }

  // 小票图片优化层：旋转 / 增强对比度，提高 OCR 识别率
  @Builder
  PhotoEditBuilder() {
    Column({ space: 14 }) {
      Text('优化小票图片')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text('旋转歪斜小票或增强对比度，可提高识别率')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      if (this.photoEditBusy) {
        LoadingProgress()
          .width(28)
          .height(28)
          .color(this.brandMain)
      } else {
        Image(this.photoEditUri)
          .objectFit(ImageFit.Contain)
          .width('100%')
          .height(260)
          .borderRadius(12)
          .backgroundColor($r('app.color.card_bg'))
      }

      Row({ space: 10 }) {
        Button('左转 90°')
          .layoutWeight(1)
          .height(40)
          .fontSize(14)
          .backgroundColor($r('app.color.card_bg'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius(20)
          .border({ width: 1, color: $r('app.color.border_color') })
          .enabled(!this.photoEditBusy)
          .onClick(() => { this.runPhotoEdit('left'); })
        Button('右转 90°')
          .layoutWeight(1)
          .height(40)
          .fontSize(14)
          .backgroundColor($r('app.color.card_bg'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius(20)
          .border({ width: 1, color: $r('app.color.border_color') })
          .enabled(!this.photoEditBusy)
          .onClick(() => { this.runPhotoEdit('right'); })
        Button('增强对比')
          .layoutWeight(1)
          .height(40)
          .fontSize(14)
          .backgroundColor($r('app.color.card_bg'))
          .fontColor($r('app.color.text_primary'))
          .borderRadius(20)
          .border({ width: 1, color: $r('app.color.border_color') })
          .enabled(!this.photoEditBusy)
          .onClick(() => { this.runPhotoEdit('enhance'); })
      }
      .width('100%')

      Row({ space: 10 }) {
        Button('取消')
          .layoutWeight(1)
          .height(42)
          .fontSize(15)
          .backgroundColor($r('app.color.card_bg'))
          .fontColor($r('app.color.text_secondary'))
          .borderRadius(21)
          .onClick(() => { this.cancelPhotoEdit(); })
        Button('完成，开始识别')
          .layoutWeight(2)
          .height(42)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(21)
          .onClick(() => {
            hapticTick();
            this.finishPhotoEdit();
          })
      }
      .width('100%')
    }
    .padding({ left: 20, right: 20, top: 20, bottom: 24 })
  }

  // 语音记账聆听层：实时显示识别文本
  @Builder
  VoiceInputBuilder() {
    Column({ space: 18 }) {
      SymbolGlyph($r('sys.symbol.mic'))
        .fontSize(44)
        .fontColor([this.brandMain])
      Text(this.voiceListening ? '正在聆听，请说出账单内容' : '识别中…')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
      Text(this.voiceText.length > 0 ? this.voiceText : '例如：午饭花了25块')
        .fontSize(14)
        .fontColor(this.voiceText.length > 0 ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .padding({ left: 12, right: 12 })
      if (this.voiceListening) {
        Row({ space: 10 }) {
          Button('取消')
            .layoutWeight(1)
            .height(42)
            .fontSize(15)
            .backgroundColor($r('app.color.card_bg'))
            .fontColor($r('app.color.text_secondary'))
            .borderRadius(21)
            .onClick(() => { this.cancelVoiceInput(); })
          Button('说完了')
            .layoutWeight(1)
            .height(42)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .backgroundColor(this.brandMain)
            .fontColor($r('app.color.text_white'))
            .borderRadius(21)
            .onClick(() => { this.finishVoiceInput(); })
        }
        .width('100%')
      }
    }
    .padding({ left: 20, right: 20, top: 32, bottom: 32 })
  }

  removePhoto(index: number) {
    this.selectedPhotos = this.selectedPhotos.filter((v: string, i: number): boolean => i !== index);
  }

  aboutToDisappear() {
    // 取消添加时清理已拷贝但未随账单保存的图片文件
    if (!this.submitted && this.selectedPhotos.length > 0) {
      deleteBillPhotos(this.selectedPhotos);
    }
    // 释放端侧语音识别引擎
    this.voiceEngine.shutdownEngine();
    // 未保存关闭且有填过内容：自动暂存草稿（下次打开直接恢复）
    this.closed = true;
    if (this.draftReady && !this.savingBill && !this.savedThisSession && this.draftHasContent()) {
      this.saveBillDraft();
    }
  }

  // ---------- 记账草稿：未保存关闭自动暂存，下次打开直接恢复 ----------
  // 表单是否有用户填过的内容（与「打开即默认」状态对比；来源不参与判断，来源列表异步加载会改默认值）
  private draftHasContent(): boolean {
    const today: Date = this.presetDay ? new Date(this.presetDay) : new Date();
    const dateChanged: boolean = this.selectedDate.getFullYear() !== today.getFullYear() ||
      this.selectedDate.getMonth() !== today.getMonth() ||
      this.selectedDate.getDate() !== today.getDate();
    const defaultCategory = this.initialCategory();
    return this.restoredDraft || this.isFundOnlyMode() || this.inputName !== this.scene || this.inputAmount.length > 0 ||
      this.selectedTags.length > 0 || this.selectedLocation.length > 0 ||
      this.selectedType !== (this.sceneCategory === '收入' ? '收入' : '支出') || dateChanged || this.selectedCategory !== defaultCategory;
  }

  private draftKey(): string {
    const key = this.ledgerId === DEFAULT_LEDGER_ID ? 'bill_add_draft' : 'bill_add_draft_' + this.ledgerId;
    if (this.presetDay) return key + '_day_' + this.presetDay;
    return this.scene.length > 0 ? key + '_' + this.scene : key;
  }

  private async saveBillDraft(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const draft: BillAddDraft = {
        name: this.inputName,
        amount: this.inputAmount,
        dateMs: this.selectedDate.getTime(),
        category: this.selectedCategory,
        type: this.selectedType,
        source: this.selectedSource,
        tags: this.selectedTags,
        location: this.selectedLocation,
        txnType: this.selectedTxn,
        transferTo: this.transferTo,
        counterparty: this.counterpartyName,
        savedAt: Date.now()
      };
      await prefs.put(this.draftKey(), JSON.stringify(draft));
      await prefs.flush();
    } catch (e) {
      console.error('保存记账草稿失败', e);
    }
  }

  private async restoreBillDraft(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const raw = await prefs.get(this.draftKey(), '') as string;
      if (this.closed || !raw.length) return;
      const draft = JSON.parse(raw) as BillAddDraft;
      this.restoredDraft = true;
      this.inputName = draft.name;
      this.inputAmount = draft.amount;
      this.selectedDate = new Date(draft.dateMs);
      this.selectedCategory = this.categories.includes(draft.category) ? draft.category : this.initialCategory();
      this.selectedType = draft.type === '收入' ? '收入' : '支出';
      this.selectedTxn = draft.txnType && TXN_PICKER_KEYS.includes(draft.txnType) ? draft.txnType :
        (draft.type === '收入' ? TXN_INCOME : TXN_EXPENSE);
      this.counterpartyName = draft.counterparty || '';
      this.transferTo = draft.transferTo && this.sourceList.includes(draft.transferTo) ? draft.transferTo : '';
      this.selectedSource = this.sourceList.includes(draft.source) ? draft.source : this.selectedSource;
      this.selectedTags = draft.tags ? draft.tags : [];
      this.selectedLocation = draft.location ? draft.location : '';
      this.resetFormScroll();
    } catch (e) {
      console.error('恢复记账草稿失败', e);
    } finally {
      if (!this.closed) this.draftReady = true;
    }
  }

  private async clearSubmittedDraft(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.delete(this.draftKey());
      await prefs.flush();
    } catch (e) {
      console.error('清理已提交草稿失败', e);
    }
  }

  // ---------- 金额计算器：四则运算结果回填 ----------
  @Builder
  CalcBuilder() {
    CalculatorSheet({
      initialExpr: this.inputAmount,
      onConfirm: (value: number) => {
        this.inputAmount = formatCalcAmount(value);
        this.calcSheetShow = false;
      }
    })
  }


  async loadTags() {
  try {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const prefs = await dataPreferences.getPreferences(context, 'bill_data');
    const data = await prefs.get('all_tags', '[]') as string;
    this.availableTags = JSON.parse(data) as string[];
  } catch (e) {
    console.error('加载标签失败', e);
  }
}

  // 添加标签
  async addTag(tag: string) {
    const trimmed = tag.trim();
    if (trimmed.length === 0) return;
    if (this.selectedTags.includes(trimmed)) {
      this.getUIContext().getPromptAction().showToast({ message: '标签已存在', duration: 1000 });
      return;
    }
    this.selectedTags = [...this.selectedTags, trimmed];
    this.inputTags = '';

    // ✅ 如果新标签不在可用列表中，添加到可用列表并持久化
    if (!this.availableTags.includes(trimmed)) {
      this.availableTags = [...this.availableTags, trimmed];
      try {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const prefs = await dataPreferences.getPreferences(context, 'bill_data');
        await prefs.put('all_tags', JSON.stringify(this.availableTags));
        await prefs.flush();
      } catch (e) {
        console.error('保存标签失败', e);
      }
    }
  }

  // 移除标签
  removeTag(tag: string) {
    this.selectedTags = this.selectedTags.filter(t => t !== tag);
  }

  // 在 aboutToAppear 中调用
  aboutToAppear() {
    this.selectedCategory = this.initialCategory();
    if (this.presetDay) this.selectedDate = new Date(this.presetDay);
    this.inputName = this.scene;
    this.selectedType = this.sceneCategory === '收入' ? '收入' : '支出';
    this.selectedTxn = this.sceneCategory === '收入' ? TXN_INCOME : TXN_EXPENSE;
    // 剪贴板金额识别等场景带入的预填金额
    if (this.presetAmount.length > 0) {
      this.inputAmount = this.presetAmount;
    }
    this.loadTags();
    this.loadSources().then(() => {
      if (!this.closed) this.restoreBillDraft();
    });
  }

  async loadSources() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('asset_categories', '[]') as string;
      const parsed = JSON.parse(data) as AssetCategory[];
      if (parsed.length > 0) {
        this.sourceList = parsed.map((item: AssetCategory) => item.name);
        if (!this.sourceList.includes(this.selectedSource)) {
          this.selectedSource = this.sourceList[0];
        }
      }
    } catch (e) {
      console.error('加载来源失败', e);
    }
  }

  build() {
    Column() {
      Text(this.restoredDraft ? '继续上次的草稿' : (this.scene ? this.scene + ' · 记一笔' :
        (this.presetDay ? '为' + (new Date(this.presetDay).getMonth() + 1) + '月' + new Date(this.presetDay).getDate() + '日记账' : '记一笔')))
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 22, bottom: 18 })
        .alignSelf(ItemAlign.Start)
        .bindSheet(!!this.ocrConfirmShow, this.OcrConfirmBuilder(), nativeSheet({ detents: [SheetSize.MEDIUM, SheetSize.LARGE] }))

      Scroll(this.formScroller) {
        Column() {
          Row() {
            AppSegment({
              items: this.txnTypeItems,
              selected: this.txnTypeIndex(),
              segmentHeight: 40,
              segmentRadius: 20,
              segmentPadding: 3,
              itemHeight: 34,
              itemRadius: 17,
              labelSize: 14,
              onSelect: (index: number) => {
                const key: string = TXN_PICKER_KEYS[index];
                if (key === this.selectedTxn) return;
                hapticTick();
                const direction = index > this.txnTypeIndex() ? 1 : -1;
                this.selectedTxn = key;
                this.formOffset = 16 * direction;
                this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => { this.formOffset = 0; });
                this.selectedType = (key === TXN_INCOME || key === TXN_BORROW) ? '收入' : '支出';
                // 资金流转的分类在提交时生成，切回普通收支时保留上次的选择。
                if (key === TXN_TRANSFER) {
                  if (this.transferTo.length === 0) {
                    this.pickDefaultTransferTo();
                  }
                }
                this.resetFormScroll();
              }
            })
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .margin({ bottom: 16 })
          Row({ space: 8 }) {
            TextInput({ placeholder: '¥  0.00', text: this.inputAmount })
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.card_bg'))
              .borderRadius(12)
              .borderColor(this.amountError ? $r('app.color.expense_red') :
                (this.amountFocused ? this.brandMain : $r('app.color.border_color')))
              .borderWidth(1)
              .padding({ left: 16, right: 16 })
              .height(54)
              .fontSize(28).fontWeight(FontWeight.Bold).accessibilityText('金额，元')
              .type(InputType.NUMBER_DECIMAL)
              .onChange((val: string) => { this.inputAmount = val; })
              .onFocus(() => { this.amountFocused = true; })
              .onBlur(() => { this.amountFocused = false; })
              .scale({ x: this.amountFocused ? 1.01 : 1, y: this.amountFocused ? 1.045 : 1 })
              .animation({ curve: MotionCurves.SETTLE })
              .translate({ x: this.amountNudge })
              .layoutWeight(1)

            // 计算器：金额支持四则运算（如 12+8），算完回填
            Button() {
              SymbolGlyph($r('sys.symbol.calculator'))
                .fontSize(20)
                .fontColor([this.brandMain])
            }
            .backgroundColor($r('app.color.category_btn_bg'))
            .borderRadius(12)
            .width(44)
            .height(54)
            .accessibilityText('打开计算器')
            .onClick(() => { this.calcSheetShow = true; })
          }
          .width('100%')
          .margin({ bottom: 12 })
          .translate({ x: this.formOffset })
          .bindSheet(!!this.calcSheetShow, this.CalcBuilder(), nativeSheet({ detents: [SheetSize.MEDIUM, SheetSize.LARGE] }))

          if (!this.isFundOnlyMode()) {
            Text('分类').fontSize(14).fontColor($r('app.color.text_secondary'))
              .alignSelf(ItemAlign.Start).margin({ bottom: 8 })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.categories, (cat: string) => {
                AppChip({ label: cat, selected: this.selectedCategory === cat, brandMain: this.brandSignals.deep,
                  chipHeight: 36, onTap: () => { hapticTick(); this.selectedCategory = cat; } })
              }, (cat: string) => cat)
            }.width('100%').margin({ bottom: 6 })
              .transition(panelSwap(-1))
          }
          Row({ space: 8 }) {
            Text(this.isTransferMode() ? '转出账户' : (this.selectedType === '收入' ? '收款账户' : '付款账户'))
              .fontSize(14).fontColor($r('app.color.text_secondary'))
            // 键盘展开时，已选账户可能在可视区域之外，保留原来的账户顺序。
            if (!this.formDevice.isWideScreen && this.sourceList.length > 3) {
              Text(this.selectedSource).layoutWeight(1).textAlign(TextAlign.End)
                .fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.brandMain)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .accessibilityText('当前账户，' + this.selectedSource)
            }
          }.width('100%').justifyContent(FlexAlign.Start).margin({ bottom: 8 })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.sourceList, (source: string) => {
              AppChip({ label: source, selected: this.selectedSource === source, brandMain: this.brandSignals.deep,
                chipHeight: 36, onTap: () => {
                  hapticTick();
                  this.selectedSource = source;
                  if (this.transferTo === source) this.pickDefaultTransferTo();
                } })
            }, (source: string) => source)
          }.width('100%').margin({ bottom: 6 })
          if (this.isTransferMode()) {
            Row() {
              Text('转入账户').fontSize(14).fontColor($r('app.color.text_secondary'))
              Blank()
              Button('对调账户').fontSize(13).height(36).backgroundColor($r('app.color.category_btn_bg'))
                .fontColor(this.brandMain).enabled(this.transferTo.length > 0 && this.transferTo !== this.selectedSource)
                .onClick(() => {
                  const from = this.selectedSource;
                  this.selectedSource = this.transferTo;
                  this.transferTo = from;
                  hapticTick();
                })
            }.width('100%').margin({ bottom: 8 }).transition(contentSwap())
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.sourceList, (target: string) => {
                if (target !== this.selectedSource) {
                  AppChip({ label: target, selected: this.transferTo === target, brandMain: this.brandSignals.deep,
                    chipHeight: 36, onTap: () => { hapticTick(); this.transferTo = target; } })
                }
              }, (target: string) => target)
            }.width('100%').transition(contentSwap())
            Text(this.sourceList.length < 2 ? '先到「财富」添加第二个资金账户' :
              (this.selectedSource + ' → ' + (this.transferTo || '选择转入账户') + ' · 不计入收支'))
              .fontSize(13).fontColor($r('app.color.text_secondary')).alignSelf(ItemAlign.Start).margin({ bottom: 12 })
              .transition(contentSwap())
          }

          // 往来对象（仅借出 / 借入）
          if (this.needsCounterparty()) {
            Column() {
              Text('往来对象')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .alignSelf(ItemAlign.Start)
                .margin({ bottom: 8 })

              TextInput({ placeholder: '对方名字（如：室友小王）', text: this.counterpartyName })
                .width('100%')
                .height(44)
                .fontSize(15)
                .borderRadius(12)
                .backgroundColor($r('app.color.card_bg'))
                .borderColor($r('app.color.border_color'))
                .borderWidth(1)
                .padding({ left: 16, right: 16 })
                .onChange((val: string) => { this.counterpartyName = val; })
            }
            .width('100%')
            .margin({ bottom: 12 })
            .transition(contentSwap())
          }

          TextInput({ placeholder: '用途选填，留空自动命名', text: this.inputName })
            .fontColor($r('app.color.text_primary'))
            .width('100%')
            .backgroundColor($r('app.color.card_bg'))
            .borderRadius(12)
            .borderColor($r('app.color.border_color'))
            .borderWidth(1)
            .padding({ left: 16, right: 16 })
            .height(44)
            .fontSize(15)
            .onChange((val: string) => { this.inputName = val; })
            .margin({ bottom: 12 })

          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.calendar')).fontSize(18).fontColor([this.brandMain])
            Text(this.selectedDate.getFullYear() + '年' + (this.selectedDate.getMonth() + 1) + '月' +
              this.selectedDate.getDate() + '日').fontSize(15).fontColor($r('app.color.text_primary'))
            Blank()
            Text('修改日期').fontSize(14).fontColor(this.brandMain)
            SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(13).fontColor([this.brandMain])
          }.width('100%').height(44).margin({ bottom: 10 }).attributeModifier(PRESS_FEEDBACK)
            .onClick(() => {
              this.getUIContext().showDatePickerDialog({
                selected: this.selectedDate,
                onDateAccept: (date: Date) => {
                  this.selectedDate = new Date(date.getFullYear(), date.getMonth(), date.getDate());
                }
              });
            })

          // 拍小票/选小票图 → 优化图片 → 端侧 OCR 可编辑确认填单；语音记账 → 说话自动填单
          Row({ space: 10 }) {
            if (this.selectedPhotos.length < MAX_BILL_PHOTOS) {
              Button() {
                Row() {
                  SymbolGlyph($r('sys.symbol.camera'))
                    .fontSize(16)
                    .fontColor([this.brandMain])
                  Text(this.ocrRunning ? '识别中…' : '识别小票')
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.brandMain)
                    .margin({ left: 6 })
                  if (this.ocrRunning) {
                    LoadingProgress()
                      .width(14)
                      .height(14)
                      .margin({ left: 6 })
                      .color($r('app.color.text_white'))
                  }
                }
              }
              .type(ButtonType.Capsule)
              .backgroundColor($r('app.color.category_btn_bg'))
              .height(44)
              .layoutWeight(1)
              .onClick(() => { this.choosePhotos(); })
            }
            Button() {
              Row() {
                SymbolGlyph($r('sys.symbol.mic'))
                  .fontSize(16)
                  .fontColor([this.brandMain])
                Text('语音记账')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.brandMain)
                  .margin({ left: 6 })
              }
            }
            .type(ButtonType.Capsule)
            .backgroundColor($r('app.color.category_btn_bg'))
            .height(44)
            .layoutWeight(1)
            .bindSheet(!!this.voiceSheetShow, this.VoiceInputBuilder(), nativeSheet({ detents: [SheetSize.MEDIUM, SheetSize.LARGE] }))
            .onClick(() => { this.startVoiceInput(); })
          }
          .width('100%')
          .margin({ top: 10, bottom: 12 })
          .alignSelf(ItemAlign.Start)

          // 地点（消费地点记录）
          Column() {
            Row() {
              Text('地点')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .layoutWeight(1)

              if (this.locationLoading) {
                Row() {
                  LoadingProgress()
                    .width(14)
                    .height(14)
                    .color(this.brandMain)
                  Text('定位中…')
                    .fontSize(13)
                    .fontColor($r('app.color.text_secondary'))
                    .margin({ left: 4 })
                }
              } else {
                Button(this.selectedLocation.length > 0 ? '重新定位' : '记地点')
                  .type(ButtonType.Capsule)
                  .backgroundColor($r('app.color.category_btn_bg'))
                  .fontColor(this.brandMain)
                  .border({ width: 1, color: this.brandMain })
                  .height(30)
                  .padding({ left: 14, right: 14 })
                  .fontSize(13)
                  .onClick(() => { this.getBillLocation(); })
              }
            }
            .width('100%')
            .margin({ bottom: 8 })

            if (this.selectedLocation.length > 0) {
              Row() {
                SymbolGlyph($r('sys.symbol.mappin_and_rectangle'))
                  .fontSize(13)
                  .fontColor([this.brandMain])
                Text(this.selectedLocation)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                  .margin({ left: 4, right: 4 })
                SymbolGlyph($r('sys.symbol.xmark'))
                  .fontSize(12)
                  .fontColor([$r('app.color.text_secondary')])
                  .accessibilityText('清除地点')
                  .onClick(() => { this.clearLocation(); })
              }
              .padding({ left: 12, right: 10, top: 5, bottom: 5 })
              .backgroundColor($r('app.color.category_btn_bg'))
              .borderRadius(12)
              .alignSelf(ItemAlign.Start)
              .constraintSize({ maxWidth: '100%' })
            }
          }
          .width('100%')
          .margin({ bottom: 12 })

          // 标签
          Column() {
            Text('标签')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .alignSelf(ItemAlign.Start)
              .margin({ bottom: 8 })

            // 标签输入框 + 添加按钮
            Row() {
              TextInput({ placeholder: '输入标签，按回车添加' })
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.card_bg'))
                .borderRadius(12)
                .borderColor($r('app.color.border_color'))
                .borderWidth(1)
                .padding({ left: 16, right: 16 })
                .height(40)
                .fontSize(15)
                .layoutWeight(1)
                .onChange((val: string) => { this.inputTags = val; })
                .onSubmit(() => { this.addTag(this.inputTags); })

              Button('添加')
                .backgroundColor(this.brandMain)
                .fontColor($r('app.color.text_white'))
                .borderRadius(12)
                .height(40)
                .padding({ left: 16, right: 16 })
                .fontSize(14)
                .margin({ left: 8 })
                .onClick(() => { this.addTag(this.inputTags); })
            }
            .width('100%')
            .margin({ bottom: 8 })

            // 已选标签展示
            if (this.selectedTags.length > 0) {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.selectedTags, (tag: string) => {
                  Row() {
                    Text(tag)
                      .fontSize(13)
                      .fontColor($r('app.color.text_primary'))
                    SymbolGlyph($r('sys.symbol.xmark'))
                      .fontSize(12)
                      .fontColor([$r('app.color.text_secondary')])
                      .margin({ left: 4 })
                      .accessibilityText('移除标签')
                      .onClick(() => { this.removeTag(tag); })
                  }
                  .padding({ left: 12, right: 10, top: 4, bottom: 4 })
                  .backgroundColor($r('app.color.category_btn_bg'))
                  .borderRadius(12)
                  .margin({ right: 6, bottom: 6 })
                }, (tag: string) => tag)
              }
              .width('100%')
            }

            // 快捷标签（已有标签快速选择）
            if (this.availableTags.length > 0) {
              Text('常用标签')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .margin({ top: 8, bottom: 4 })
                .alignSelf(ItemAlign.Start)

              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(
                  // ✅ 直接过滤掉已选的标签
                  this.availableTags.filter(tag => !this.selectedTags.includes(tag)),
                  (tag: string) => {
                    Text('#' + tag)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .backgroundColor($r('app.color.card_bg'))
                      .borderRadius(12)
                      .border({ width: 1, color: $r('app.color.border_color') })
                      .margin({ right: 6, bottom: 6 })
                      .onClick(() => {
                        this.addTag(tag);
                      })
                  },
                  (tag: string) => tag
                )
              }
              .width('100%')
            }
          }
          .width('100%')
          .margin({ bottom: 12 })

          // 小票图片
          Column() {
            Row() {
              Text(`小票图片（最多${MAX_BILL_PHOTOS}张）`)
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
              if (this.ocrRunning) {
                LoadingProgress()
                  .width(14)
                  .height(14)
                  .margin({ left: 8 })
                  .color($r('app.color.text_secondary'))
                Text('识别中…')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
              }
            }
            .alignSelf(ItemAlign.Start)
            .margin({ bottom: 8 })

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.selectedPhotos, (uri: string, idx: number) => {
                Stack({ alignContent: Alignment.TopEnd }) {
                  Image(uri)
                    .width(64)
                    .height(64)
                    .borderRadius(12)
                    .objectFit(ImageFit.Cover)
                  Row() {
                    SymbolGlyph($r('sys.symbol.xmark'))
                      .fontSize(10)
                      .fontColor([$r('app.color.text_white')])
                  }
                  .width(18)
                  .height(18)
                  .backgroundColor('rgba(0,0,0,0.55)')
                  .borderRadius(9)
                  .justifyContent(FlexAlign.Center)
                  .margin({ top: 4, right: 4 })
                  .onClick(() => { this.removePhoto(idx); })
                }
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.previewPhotoUri = uri;
                  this.previewPhotoShow = true;
                })
              }, (uri: string) => uri)

              if (this.selectedPhotos.length < MAX_BILL_PHOTOS) {
                Column() {
                  SymbolGlyph($r('sys.symbol.plus'))
                    .fontSize(22)
                    .fontColor([$r('app.color.text_secondary')])
                }
                .width(64)
                .height(64)
                .borderRadius(12)
                .backgroundColor($r('app.color.card_bg'))
                .border({ width: 1, color: $r('app.color.border_color'), style: BorderStyle.Dashed })
                .justifyContent(FlexAlign.Center)
                .accessibilityText('添加账单图片')
                .onClick(() => { this.choosePhotos(); })
              }
            }
            .width('100%')
            .bindContentCover(!!this.previewPhotoShow, this.PhotoPreviewBuilder(), {
              onDisappear: () => { this.closePhotoPreview(); }
            })
            .bindSheet(!!this.photoEditShow, this.PhotoEditBuilder(), nativeSheet({ detents: [SheetSize.MEDIUM, SheetSize.LARGE] }))
          }
          .width('100%')
          .margin({ bottom: 12 })



        }
        .width('100%')
        .padding({ bottom: 12 })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      // 手机由系统收缩表单，收起键盘时保持当前字段位置。宽屏居中弹窗沿用原有复位行为。
      .onAreaChange((oldValue: Area, newValue: Area) => {
        if (!this.formDevice.isWideScreen) return;
        const prevH: number = Number.parseFloat(String(oldValue.height));
        const nextH: number = Number.parseFloat(String(newValue.height));
        if (Number.isFinite(prevH) && Number.isFinite(nextH) && nextH > prevH + 20) {
          this.resetFormScroll();
        }
      })

      // 操作按钮固定在弹窗底部（不随内容滚动），消除内容不足一屏时底部的大段空白
      Row() {
        Button('取消')
          .backgroundColor('transparent')
          .fontColor($r('app.color.text_secondary'))
          .borderRadius(20)
          .height(40)
          .fontSize(15)
          .layoutWeight(1)
          .scale({ x: this.cancelBtnScale, y: this.cancelBtnScale })
          .animation({ curve: MotionCurves.PRESS })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.cancelBtnScale = 0.94;
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.cancelBtnScale = 1;
            }
          })
          .onClick(() => { this.onClose(); })

        Blank()
          .width(16)

        Button(this.savingBill ? '保存中…' : this.submitLabel())
          .backgroundColor(this.brandSignals.deep)
          .fontColor($r('app.color.text_white'))
          .borderRadius(22)
          .height(44)
          .fontSize(15)
          .layoutWeight(1)
          .scale({ x: this.confirmBtnScale, y: this.confirmBtnScale })
          .animation({ curve: MotionCurves.PRESS })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.confirmBtnScale = 0.93;
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.confirmBtnScale = 1;
            }
          })
          .onClick(() => {
            this.handleAddBill();
          })
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .enabled(this.draftReady && !this.savingBill)
    .padding({ left: this.formDevice.isWideScreen ? 26 : 18, right: this.formDevice.isWideScreen ? 26 : 18, bottom: 20 })
  }

  // 只让需要检查的金额框左右轻摆，不移动键盘和其余表单。
  private markInvalidAmount(): void {
    this.amountError = true;
    this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
      { duration: 48, curve: Curve.EaseOut, event: () => { this.amountNudge = -6; } },
      { duration: 76, curve: Curve.EaseInOut, event: () => { this.amountNudge = 5; } },
      { duration: 70, curve: Curve.EaseInOut, event: () => { this.amountNudge = -2; } },
      { duration: 55, curve: Curve.EaseOut, event: () => { this.amountNudge = 0; } }
    ]);
  }

  @Monitor('inputAmount')
  clearAmountError(): void {
    if (this.amountError) this.amountError = false;
  }

  private async handleAddBill(): Promise<void> {
    if (this.submitted || this.savingBill || !this.draftReady) return;
    if (this.inputAmount.length === 0) {
      this.markInvalidAmount();
      this.getUIContext().getPromptAction().showToast({ message: '请输入记账金额', duration: 2000 });
      return;
    }
    if (this.isTransferMode() && (!this.sourceList.includes(this.transferTo) || this.transferTo === this.selectedSource)) {
      this.getUIContext().getPromptAction().showToast({ message: '请选择不同的转入账户', duration: 2000 });
      return;
    }
    if (this.needsCounterparty() && this.counterpartyName.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请填写往来对象', duration: 2000 });
      return;
    }
    const amountNum = amountInCents(this.inputAmount) / 100;
    if (!Number.isFinite(amountNum) || amountNum <= 0) {
      this.markInvalidAmount();
      this.getUIContext().getPromptAction().showToast({ message: '金额需大于 0，最多两位小数', duration: 2000 });
      return;
    }
    this.savingBill = true;
    this.submitted = true;
    let billName: string = this.inputName.trim();
    if (!billName && !this.isFundOnlyMode()) {
      billName = this.selectedType === '收入' ? '收入' : this.selectedCategory;
    }
    if (this.isFundOnlyMode() && billName.length === 0) {
      if (this.isTransferMode()) {
        billName = this.selectedSource + ' → ' + this.transferTo;
      } else if (this.needsCounterparty()) {
        billName = txnLabel(this.selectedType, this.selectedTxn) + ' · ' + this.counterpartyName.trim();
      } else {
        billName = txnLabel(this.selectedType, this.selectedTxn);
      }
    }
    const input: AddBillInput = {
      name: billName,
      amount: amountNum,
      type: this.selectedType,
      date: this.selectedDate,
      category: this.isFundOnlyMode() ? txnLabel(this.selectedType, this.selectedTxn) : this.selectedCategory,
      source: this.selectedSource,
      tags: this.selectedTags,
      photos: this.selectedPhotos,
      location: this.selectedLocation,
      txnType: this.selectedTxn,
      transferTo: this.isTransferMode() ? this.transferTo : '',
      counterparty: this.needsCounterparty() ? this.counterpartyName.trim() : ''
    };
    const saved = await this.onAddBill(input);
    this.savingBill = false;
    if (!saved) {
      this.submitted = false;
      if (this.closed) {
        this.saveBillDraft();
        if (this.selectedPhotos.length) deleteBillPhotos(this.selectedPhotos);
      }
      return;
    }
    this.savedThisSession = true;
    if (this.restoredDraft) await this.clearSubmittedDraft();
    if (!this.closed) this.onClose(true);
  }
}

// ========== 编辑账单弹层（原生半模态 bindSheet，构建器见 Index.EditSheetBuilder） ==========
// V2 状态管理：@Local 内部编辑状态 + @Param 父组件数据/回调 + @Computed 全局信号
@ComponentV2
struct EditBillSheetContent {
  @Local formDevice: DeviceSignals = DeviceSignals.connect();
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Param onClose: () => void = () => {};
  private formScroller: Scroller = new Scroller();
  private resetFormScroll(): void {
    try {
      this.formScroller.scrollEdge(Edge.Top);
    } catch (e) {
      console.error('重置记账滚动失败', e);
    }
  }

  @Param billId: number = 0;
  @Param paramName: string = '';
  @Param paramAmount: string = '';
  @Param paramType: '收入' | '支出' = '支出';
  private directionItems: SegmentButtonV2ItemOptions[] = [{ text: '支出' }, { text: '收入' }];
  @Param originalTxn: string = '';
  @Param originalTarget: string = '';
  @Param memoOnly: boolean = false;

  private ordinary(): boolean {
    return !this.originalTxn || this.originalTxn === TXN_INCOME || this.originalTxn === TXN_EXPENSE;
  }
  @Param paramDate: Date = new Date();
  @Param paramCategory: string = '其他';
  @Param paramSource: string = '现金';
  @Param onUpdateBill: (id: number, name: string, amount: number, type: '收入' | '支出', date: Date, category: string, source: string, tags: string[], photos: string[], location: string) => Promise<boolean> = () => Promise.resolve(false);
  @Param paramTags: string[] = [];
  @Param paramPhotoUris: string[] = [];
  @Param paramLocation: string = '';  // 账单原消费地点（空串表示没有）
  // 当前账本的分类列表（由父组件传入）
  @Param categories: string[] = ['其他'];

  @Local internalName: string = '';
  @Local internalAmount: string = '';
  @Local internalType: '收入' | '支出' = '支出';
  @Local internalDate: Date = new Date();
  @Local internalCategory: string = '其他';
  @Local internalSource: string = '现金';
  @Local sourceList: string[] = ['现金', '微信', '支付宝', '银行卡'];
  @Local inputTags: string = '';
  @Local selectedTags: string[] = [];
  @Local availableTags: string[] = [];
  @Local internalPhotos: string[] = [];
  // 消费地点记录：定位 + 逆地理编码得到的可读地名
  @Local internalLocation: string = '';
  @Local locationLoading: boolean = false;
  @Local previewPhotoUri: string = '';  // 全屏预览的小票图片
  @Local previewPhotoShow: boolean = false;  // 全屏预览显隐
  @Local pressedChipKey: string = '';  // 按压中的胶囊按钮 key（Q弹缩放反馈）
  @Local cancelBtnScale: number = 1;  // 取消按钮按压缩放
  @Local confirmBtnScale: number = 1;  // 保存按钮按压缩放
  @Local calcSheetShow: boolean = false;  // 金额计算器弹层显隐
  submitted: boolean = false;

  aboutToAppear() {
    this.internalName = this.paramName;
    this.internalAmount = this.paramAmount;
    this.internalType = this.paramType;
    this.internalDate = this.paramDate;
    // 账单原分类若不在当前账本分类中，回退到第一个分类
    if (this.categories.indexOf(this.paramCategory) !== -1) {
      this.internalCategory = this.paramCategory;
    } else if (this.categories.length > 0) {
      this.internalCategory = this.categories[0];
    } else {
      this.internalCategory = '其他';
    }
    this.internalSource = this.paramSource || '现金';
    this.selectedTags = this.paramTags ? [...this.paramTags] : [];
    this.internalPhotos = this.paramPhotoUris ? [...this.paramPhotoUris] : [];
    this.internalLocation = this.paramLocation;
    this.loadSources();
    this.loadTags();
  }

  aboutToDisappear() {
    // 取消编辑时清理新添加但未保存的图片文件
    if (!this.submitted && this.internalPhotos.length > 0) {
      const orphans: string[] = this.internalPhotos.filter((uri: string): boolean =>
        this.paramPhotoUris.indexOf(uri) === -1);
      deleteBillPhotos(orphans);
    }
  }

  // 金额计算器：四则运算结果回填（编辑表单）
  @Builder
  CalcBuilder() {
    CalculatorSheet({
      initialExpr: this.internalAmount,
      onConfirm: (value: number) => {
        this.internalAmount = formatCalcAmount(value);
        this.calcSheetShow = false;
      }
    })
  }

  // 添加小票图片：先弹菜单选择「当场拍照」或「从图库选择」，成功后拷贝到应用沙箱
  async choosePhotos() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const remain = MAX_BILL_PHOTOS - this.internalPhotos.length;
      if (remain <= 0) {
        return;
      }
      const menu = await this.getUIContext().getPromptAction().showActionMenu({
        title: '添加小票图片',
        buttons: [
          { text: '当场拍照', color: this.brandMain },
          { text: '从图库选择', color: this.brandMain }
        ]
      });
      let saved: string[] = [];
      if (menu.index === 0) {
        saved = await takeBillPhoto(context);
      } else if (menu.index === 1) {
        saved = await pickBillPhotos(context, remain);
      }
      if (saved.length > 0) {
        this.internalPhotos = [...this.internalPhotos, ...saved];
      }
    } catch (e) {
      console.error('选择账单图片失败: ' + JSON.stringify(e));
    }
  }

  removePhoto(index: number) {
    this.internalPhotos = this.internalPhotos.filter((v: string, i: number): boolean => i !== index);
  }

  closePhotoPreview(): void {
    this.previewPhotoShow = false;
  }

  // 全屏预览小票图片，点击任意处关闭
  @Builder
  PhotoPreviewBuilder() {
    Column() {
      Image(this.previewPhotoUri)
        .objectFit(ImageFit.Contain)
        .width('100%')
        .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0,0,0,0.92)')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.closePhotoPreview(); })
  }

  async loadSources() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('asset_categories', '[]') as string;
      const parsed = JSON.parse(data) as AssetCategory[];
      if (parsed.length > 0) {
        this.sourceList = parsed.map((item: AssetCategory) => item.name);
        if (!this.sourceList.includes(this.internalSource)) {
          this.internalSource = this.sourceList[0];
        }
      }
    } catch (e) {
      console.error('加载来源失败', e);
    }
  }

  // 在 EditBillSheetContent 中添加这些方法
  async loadTags() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('all_tags', '[]') as string;
      console.info('📌 EditBillSheetContent 加载 all_tags:', data);
      this.availableTags = JSON.parse(data) as string[];
    } catch (e) {
      console.error('加载标签失败', e);
    }
  }

  async addTag(tag: string) {
    const trimmed = tag.trim();
    if (trimmed.length === 0) return;
    if (this.selectedTags.includes(trimmed)) {
      this.getUIContext().getPromptAction().showToast({ message: '标签已存在', duration: 1000 });
      return;
    }
    this.selectedTags = [...this.selectedTags, trimmed];
    this.inputTags = '';

    // ✅ 如果新标签不在可用列表中，添加到可用列表并持久化
    if (!this.availableTags.includes(trimmed)) {
      this.availableTags = [...this.availableTags, trimmed];
      try {
        const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const prefs = await dataPreferences.getPreferences(context, 'bill_data');
        await prefs.put('all_tags', JSON.stringify(this.availableTags));
        await prefs.flush();
      } catch (e) {
        console.error('保存标签失败', e);
      }
    }
  }

  removeTag(tag: string) {
    this.selectedTags = this.selectedTags.filter(t => t !== tag);
  }

  build() {
    Column() {
      Text('编辑账单')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 24, bottom: 20 })
        .alignSelf(ItemAlign.Start)

      Scroll(this.formScroller) {
        Column() {
          Row() {
            Text('日期：')
              .fontSize(16)
              .fontColor($r('app.color.text_secondary'))
            DatePicker({
              selected: this.internalDate
            })
              .onChange((value: DatePickerResult) => {
                const year = value.year ?? new Date().getFullYear();
                const month = value.month ?? new Date().getMonth();
                const day = value.day ?? new Date().getDate();
                this.internalDate = new Date(year, month, day);
              })
              .layoutWeight(1)
          }
          .width('100%')
          .margin({ bottom: 12 })

          TextInput({ placeholder: '用途（如：午餐）', text: this.internalName })
            .fontColor($r('app.color.text_primary'))
            .width('100%')
            .backgroundColor($r('app.color.card_bg'))
            .borderRadius(12)
            .borderColor($r('app.color.border_color'))
            .borderWidth(1)
            .padding({ left: 16, right: 16 })
            .height(44)
            .fontSize(15)
            .onChange((val: string) => { this.internalName = val; })
            .margin({ bottom: 12 })

          Row({ space: 8 }) {
            TextInput({ placeholder: '金额', text: this.internalAmount })
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.card_bg'))
              .borderRadius(12)
              .borderColor($r('app.color.border_color'))
              .borderWidth(1)
              .padding({ left: 16, right: 16 })
              .height(44)
              .fontSize(15)
              .type(InputType.NUMBER_DECIMAL)
              .onChange((val: string) => { this.internalAmount = val; })
              .layoutWeight(1)

            // 计算器：金额支持四则运算（如 12+8），算完回填
            Button() {
              SymbolGlyph($r('sys.symbol.calculator'))
                .fontSize(20)
                .fontColor([this.brandMain])
            }
            .backgroundColor($r('app.color.category_btn_bg'))
            .borderRadius(12)
            .width(44)
            .height(44)
            .accessibilityText('打开计算器')
            .onClick(() => { this.calcSheetShow = true; })
          }
          .width('100%')
          .margin({ bottom: 12 })
          .bindSheet(!!this.calcSheetShow, this.CalcBuilder(), nativeSheet({ detents: [SheetSize.MEDIUM, SheetSize.LARGE] }))

          // 分类
          if (this.ordinary()) {
            Text('分类').fontSize(14).fontColor($r('app.color.text_secondary')).alignSelf(ItemAlign.Start)
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.categories, (cat: string) => {
                AppChip({ label: cat, selected: this.internalCategory === cat, brandMain: this.brandMain,
                  chipHeight: 36, onTap: () => { hapticTick(); this.internalCategory = cat; } })
              }, (cat: string) => cat)
            }.width('100%').margin({ top: 8, bottom: 8 })
          } else {
            Text(txnLabel(this.paramType, this.originalTxn) +
              (this.originalTarget ? ' · 转入 ' + this.originalTarget : '') +
              (this.memoOnly ? ' · 只登记往来，不改余额' : ''))
              .fontSize(15).fontColor(this.brandMain).alignSelf(ItemAlign.Start).margin({ bottom: 12 })
          }

          if (!this.memoOnly) {
            Text(this.originalTarget ? '转出账户' : '资金账户').fontSize(14)
              .fontColor($r('app.color.text_secondary')).alignSelf(ItemAlign.Start)
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.sourceList, (source: string) => {
                if (source !== this.originalTarget) {
                  AppChip({ label: source, selected: this.internalSource === source, brandMain: this.brandMain,
                    chipHeight: 36, onTap: () => { hapticTick(); this.internalSource = source; } })
                }
              }, (source: string) => source)
            }.width('100%').margin({ top: 8, bottom: 8 })
          }

          // 地点（消费地点记录）
          Column() {
            Row() {
              Text('地点')
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .layoutWeight(1)

              if (this.locationLoading) {
                Row() {
                  LoadingProgress()
                    .width(14)
                    .height(14)
                    .color(this.brandMain)
                  Text('定位中…')
                    .fontSize(13)
                    .fontColor($r('app.color.text_secondary'))
                    .margin({ left: 4 })
                }
              } else {
                Button(this.internalLocation.length > 0 ? '重新定位' : '记地点')
                  .type(ButtonType.Capsule)
                  .backgroundColor($r('app.color.category_btn_bg'))
                  .fontColor(this.brandMain)
                  .border({ width: 1, color: this.brandMain })
                  .height(30)
                  .padding({ left: 14, right: 14 })
                  .fontSize(13)
                  .onClick(() => { this.getBillLocation(); })
              }
            }
            .width('100%')
            .margin({ bottom: 8 })

            if (this.internalLocation.length > 0) {
              Row() {
                SymbolGlyph($r('sys.symbol.mappin_and_rectangle'))
                  .fontSize(13)
                  .fontColor([this.brandMain])
                Text(this.internalLocation)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                  .margin({ left: 4, right: 4 })
                SymbolGlyph($r('sys.symbol.xmark'))
                  .fontSize(12)
                  .fontColor([$r('app.color.text_secondary')])
                  .accessibilityText('清除地点')
                  .onClick(() => { this.clearLocation(); })
              }
              .padding({ left: 12, right: 10, top: 5, bottom: 5 })
              .backgroundColor($r('app.color.category_btn_bg'))
              .borderRadius(12)
              .alignSelf(ItemAlign.Start)
              .constraintSize({ maxWidth: '100%' })
            }
          }
          .width('100%')
          .margin({ bottom: 12 })

          Column() {
            Text('标签')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .alignSelf(ItemAlign.Start)
              .margin({ bottom: 8 })

            // 标签输入框 + 添加按钮
            Row() {
              TextInput({ placeholder: '输入标签，按回车添加' })
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.card_bg'))
                .borderRadius(12)
                .borderColor($r('app.color.border_color'))
                .borderWidth(1)
                .padding({ left: 16, right: 16 })
                .height(40)
                .fontSize(15)
                .layoutWeight(1)
                .onChange((val: string) => { this.inputTags = val; })
                .onSubmit(() => { this.addTag(this.inputTags); })

              Button('添加')
                .backgroundColor(this.brandMain)
                .fontColor($r('app.color.text_white'))
                .borderRadius(12)
                .height(40)
                .padding({ left: 16, right: 16 })
                .fontSize(14)
                .margin({ left: 8 })
                .onClick(() => { this.addTag(this.inputTags); })
            }
            .width('100%')
            .margin({ bottom: 8 })

            // 已选标签展示
            if (this.selectedTags.length > 0) {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.selectedTags, (tag: string) => {
                  Row() {
                    Text(tag)
                      .fontSize(13)
                      .fontColor($r('app.color.text_primary'))
                    SymbolGlyph($r('sys.symbol.xmark'))
                      .fontSize(12)
                      .fontColor([$r('app.color.text_secondary')])
                      .margin({ left: 4 })
                      .accessibilityText('移除标签')
                      .onClick(() => { this.removeTag(tag); })
                  }
                  .padding({ left: 12, right: 10, top: 4, bottom: 4 })
                  .backgroundColor($r('app.color.category_btn_bg'))
                  .borderRadius(12)
                  .margin({ right: 6, bottom: 6 })
                }, (tag: string) => tag)
              }
              .width('100%')
            }

            // 快捷标签
            if (this.availableTags.length > 0) {
              Text('常用标签')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .margin({ top: 8, bottom: 4 })
                .alignSelf(ItemAlign.Start)

              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(
                  this.availableTags.filter(tag => !this.selectedTags.includes(tag)),
                  (tag: string) => {
                    Text('#' + tag)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .backgroundColor($r('app.color.card_bg'))
                      .borderRadius(12)
                      .border({ width: 1, color: $r('app.color.border_color') })
                      .margin({ right: 6, bottom: 6 })
                      .onClick(() => { this.addTag(tag); })
                  },
                  (tag: string) => tag
                )
              }
              .width('100%')
            }
          }
          .width('100%')
          .margin({ bottom: 12 })

          // 小票图片
          Column() {
            Text(`小票图片（最多${MAX_BILL_PHOTOS}张）`)
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .alignSelf(ItemAlign.Start)
              .margin({ bottom: 8 })

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.internalPhotos, (uri: string, idx: number) => {
                Stack({ alignContent: Alignment.TopEnd }) {
                  Image(uri)
                    .width(64)
                    .height(64)
                    .borderRadius(12)
                    .objectFit(ImageFit.Cover)
                  Row() {
                    SymbolGlyph($r('sys.symbol.xmark'))
                      .fontSize(10)
                      .fontColor([$r('app.color.text_white')])
                  }
                  .width(18)
                  .height(18)
                  .backgroundColor('rgba(0,0,0,0.55)')
                  .borderRadius(9)
                  .justifyContent(FlexAlign.Center)
                  .margin({ top: 4, right: 4 })
                  .onClick(() => { this.removePhoto(idx); })
                }
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.previewPhotoUri = uri;
                  this.previewPhotoShow = true;
                })
              }, (uri: string) => uri)

              if (this.internalPhotos.length < MAX_BILL_PHOTOS) {
                Column() {
                  SymbolGlyph($r('sys.symbol.plus'))
                    .fontSize(22)
                    .fontColor([$r('app.color.text_secondary')])
                }
                .width(64)
                .height(64)
                .borderRadius(12)
                .backgroundColor($r('app.color.card_bg'))
                .border({ width: 1, color: $r('app.color.border_color'), style: BorderStyle.Dashed })
                .justifyContent(FlexAlign.Center)
                .accessibilityText('添加账单图片')
                .onClick(() => { this.choosePhotos(); })
              }
            }
            .width('100%')
            .bindContentCover(!!this.previewPhotoShow, this.PhotoPreviewBuilder(), {
              onDisappear: () => { this.closePhotoPreview(); }
            })
          }
          .width('100%')
          .margin({ bottom: 12 })

          if (this.ordinary()) {
            AppSegment({ items: this.directionItems, selected: this.internalType === '支出' ? 0 : 1,
              segmentHeight: 44, itemHeight: 38, labelSize: 15,
              onSelect: (index: number) => { this.internalType = index === 0 ? '支出' : '收入'; } })
              .margin({ bottom: 16 })
          }

        }
        .width('100%')
        .padding({ bottom: 12 })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      // 手机由系统收缩表单，收起键盘时保持当前字段位置。宽屏居中弹窗沿用原有复位行为。
      .onAreaChange((oldValue: Area, newValue: Area) => {
        if (!this.formDevice.isWideScreen) return;
        const prevH: number = Number.parseFloat(String(oldValue.height));
        const nextH: number = Number.parseFloat(String(newValue.height));
        if (Number.isFinite(prevH) && Number.isFinite(nextH) && nextH > prevH + 20) {
          this.resetFormScroll();
        }
      })

      // 操作按钮固定在弹窗底部（不随内容滚动），消除内容不足一屏时底部的大段空白
      Row() {
        Button('取消')
          .backgroundColor('transparent')
          .fontColor($r('app.color.text_secondary'))
          .borderRadius(20)
          .height(40)
          .fontSize(15)
          .layoutWeight(1)
          .scale({ x: this.cancelBtnScale, y: this.cancelBtnScale })
          .animation({ curve: MotionCurves.PRESS })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.cancelBtnScale = 0.94;
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.cancelBtnScale = 1;
            }
          })
          .onClick(() => { this.onClose(); })

        Blank()
          .width(16)

        Button('保存')
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(22)
          .height(44)
          .fontSize(15)
          .layoutWeight(1)
          .scale({ x: this.confirmBtnScale, y: this.confirmBtnScale })
          .animation({ curve: MotionCurves.PRESS })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.confirmBtnScale = 0.93;
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.confirmBtnScale = 1;
            }
          })
          .onClick(() => {
            this.handleUpdateBill();
          })
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, bottom: 24 })
    .enabled(!this.updating)
  }

  @Local updating: boolean = false;

  private async handleUpdateBill(): Promise<void> {
    if (this.submitted || this.updating) return;
    if (this.internalName.length === 0 || this.internalAmount.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请填写完整信息！', duration: 2000 });
      return;
    }
    const amountNum = amountInCents(this.internalAmount) / 100;
    if (!Number.isFinite(amountNum) || amountNum <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '金额需大于 0，最多两位小数', duration: 2000 });
      return;
    }
    if (this.originalTxn === TXN_TRANSFER && this.internalSource === this.originalTarget) {
      this.getUIContext().getPromptAction().showToast({ message: '转出和转入账户不能相同' });
      return;
    }
    this.updating = true;
    this.submitted = true;
    const saved = await this.onUpdateBill(
      this.billId,
      this.internalName,
      amountNum,
      this.internalType,
      this.internalDate,
      this.ordinary() ? this.internalCategory : this.paramCategory,
      this.memoOnly ? this.paramSource : this.internalSource,
      this.selectedTags,  // ✅ 传入标签
      this.internalPhotos,  // ✅ 传入小票图片
      this.internalLocation  // ✅ 传入消费地点（空串表示清除）
    );
    this.updating = false;
    this.submitted = saved;
    if (saved) this.onClose();
  }

  // 记地点：申请定位权限 → 获取当前位置并逆地理编码为可读地名（市/区/路）
  async getBillLocation(): Promise<void> {
    if (this.locationLoading) {
      return;
    }
    this.locationLoading = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const granted: boolean = await requestLocationPermission(context);
      if (!granted) {
        this.getUIContext().getPromptAction().showToast({ message: '需要定位权限才能记录消费地点', duration: 2000 });
        return;
      }
      const name: string | null = await getCurrentLocationName(context);
      if (name === null) {
        this.getUIContext().getPromptAction().showToast({ message: '定位失败，请检查位置服务是否开启', duration: 2000 });
        return;
      }
      this.internalLocation = name;
      hapticTick();
    } finally {
      this.locationLoading = false;
    }
  }

  // 清除已记录的地点
  clearLocation(): void {
    this.internalLocation = '';
  }
}

// ========== 账单筛选弹层（类型/多选分类/来源/金额区间/日期范围/关键词/地点/退款凭证，支持跨月） ==========
// 筛选条件快照：筛选弹层点「应用」时一次性回传给 Index
interface BillFilterSelection {
  type: string;          // '全部' | '支出' | '收入'
  categories: string[];  // 多选分类，空数组 = 全部
  source: string;        // 来源账户，'全部' = 不限
  amountMin: string;     // 金额下限（空 = 不限）
  amountMax: string;     // 金额上限（空 = 不限）
  dateStart: number;     // 自定义范围起点（0 = 不启用）
  dateEnd: number;       // 自定义范围终点（0 = 不启用）
  keyword: string;       // 账单名关键词（空 = 不限）
  location: string;      // 消费地点（空 = 不限）
  refundOnly: boolean;   // 只看有退款抵扣
  voucherOnly: boolean;  // 只看有凭证图片
}

// 筛选选项芯片（单选/多选）：独立组件 + @Param 响应式传参。
// 不能用 @Builder 按值传参实现：状态变量改变不会刷新 @Builder 内 UI，芯片高亮会「点了没反应」
@ComponentV2
struct FilterChip {
  @Param label: string = '';
  @Param selected: boolean = false;
  @Param brandMain: string = '#4E6EF2';
  @Event onTap: () => void = () => {};

  build() {
    AppChip({ label: this.label, selected: this.selected, brandMain: this.brandMain,
      onTap: () => { this.onTap(); } })
  }
}

// 构建器见 Index.BillFilterBuilder；点「应用」时经 onApply 一次性写回 Index 筛选状态
@ComponentV2
struct BillFilterSheetContent {
  @Param categories: string[] = [];
  @Param locations: string[] = [];
  @Param initType: string = '全部';
  @Param initCategories: string[] = [];
  @Param initSource: string = '全部';
  @Param initAmountMin: string = '';
  @Param initAmountMax: string = '';
  @Param initDateStart: number = 0;
  @Param initDateEnd: number = 0;
  @Param initKeyword: string = '';
  @Param initLocation: string = '';
  @Param initRefundOnly: boolean = false;
  @Param initVoucherOnly: boolean = false;
  @Param onApply: (sel: BillFilterSelection) => void = (sel: BillFilterSelection) => {};
  @Param onClose: () => void = () => {};

  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }

  @Local selType: string = '全部';
  @Local selCategories: string[] = [];  // 多选分类，空数组 = 全部
  @Local selSource: string = '全部';
  @Local amountMin: string = '';
  @Local amountMax: string = '';
  @Local dateStart: number = 0;
  @Local dateEnd: number = 0;
  @Local keyword: string = '';
  @Local selLocation: string = '';  // 空 = 不限
  @Local refundOnly: boolean = false;
  @Local voucherOnly: boolean = false;
  @Local sourceList: string[] = [];

  aboutToAppear(): void {
    this.selType = this.initType;
    this.selCategories = [...this.initCategories];
    this.selSource = this.initSource;
    this.amountMin = this.initAmountMin;
    this.amountMax = this.initAmountMax;
    this.dateStart = this.initDateStart;
    this.dateEnd = this.initDateEnd;
    this.keyword = this.initKeyword;
    this.selLocation = this.initLocation;
    this.refundOnly = this.initRefundOnly;
    this.voucherOnly = this.initVoucherOnly;
    this.loadSources();
  }

  async loadSources(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('asset_categories', '[]') as string;
      const parsed = JSON.parse(data) as AssetCategory[];
      this.sourceList = parsed.map((item: AssetCategory) => item.name);
    } catch (e) {
      console.error('加载来源失败', e);
    }
  }

  // 分类候选项：当前账本分类 + 兜底保留已选但不在列表中的分类
  getCategoryOptions(): string[] {
    const options: string[] = [];
    for (const c of this.selCategories) {
      if (!this.categories.includes(c)) {
        options.push(c);
      }
    }
    for (const c of this.categories) {
      options.push(c);
    }
    return options;
  }

  // 分类多选切换：已选则移除，未选则加入；清空等价于「全部」
  toggleCategory(c: string): void {
    if (this.selCategories.includes(c)) {
      this.selCategories = this.selCategories.filter((v: string): boolean => v !== c);
    } else {
      this.selCategories = [...this.selCategories, c];
    }
  }

  // 地点候选项：账单中出现过的地点 + 兜底保留已选但已无账单的地点
  getLocationOptions(): string[] {
    const options: string[] = [];
    if (this.selLocation !== '' && !this.locations.includes(this.selLocation)) {
      options.push(this.selLocation);
    }
    for (const loc of this.locations) {
      options.push(loc);
    }
    return options;
  }

  // 来源候选项：资产账户 + 兜底保留已选但已删除的来源
  getSourceOptions(): string[] {
    const options: string[] = ['全部'];
    if (this.selSource !== '全部' && !this.sourceList.includes(this.selSource)) {
      options.push(this.selSource);
    }
    for (const s of this.sourceList) {
      options.push(s);
    }
    return options;
  }

  shortDate(ms: number): string {
    const d = new Date(ms);
    return (d.getMonth() + 1) + '.' + d.getDate();
  }

  rangeReady(): boolean {
    return this.dateStart > 0 && this.dateEnd > 0;
  }

  // 先选起点再选终点，复用统计页嵌套日期弹窗的交互
  pickRange(): void {
    const ui = this.getUIContext();
    const today = new Date();
    ui.showDatePickerDialog({
      start: new Date(2000, 0, 1),
      end: today,
      selected: this.dateStart > 0 ? new Date(this.dateStart) : today,
      onDateAccept: (value: Date) => {
        const start = new Date(value.getFullYear(), value.getMonth(), value.getDate()).getTime();
        ui.showDatePickerDialog({
          start: value,
          end: today,
          selected: this.dateEnd > 0 && this.dateEnd >= start ? new Date(this.dateEnd) : value,
          onDateAccept: (v2: Date) => {
            this.dateStart = start;
            this.dateEnd = new Date(v2.getFullYear(), v2.getMonth(), v2.getDate()).getTime();
          }
        });
      }
    });
  }

  resetAll(): void {
    this.selType = '全部';
    this.selCategories = [];
    this.selSource = '全部';
    this.amountMin = '';
    this.amountMax = '';
    this.dateStart = 0;
    this.dateEnd = 0;
    this.keyword = '';
    this.selLocation = '';
    this.refundOnly = false;
    this.voucherOnly = false;
  }

  hasAnyCondition(): boolean {
    return this.selType !== '全部' || this.selCategories.length > 0 || this.selSource !== '全部' ||
      this.amountMin.length > 0 || this.amountMax.length > 0 || this.rangeReady() ||
      this.keyword.length > 0 || this.selLocation !== '' || this.refundOnly || this.voucherOnly;
  }

  @Builder
  sectionLabel(label: string) {
    Text(label)
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.text_primary'))
      .margin({ top: 20, bottom: 10 })
  }

  build() {
    Column() {
      // 标题行（关闭用系统关闭按钮 showClose，避免出现两个叉号）
      Row() {
        Text('筛选账单')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
      }
      .width('100%')
      .margin({ top: 20, bottom: 4 })

      Scroll() {
        Column() {
          // 类型
          this.sectionLabel('类型')
          Flex({ wrap: FlexWrap.Wrap }) {
            FilterChip({ label: '全部', selected: this.selType === '全部', brandMain: this.brandMain,
              onTap: () => { this.selType = '全部'; } })
            FilterChip({ label: '支出', selected: this.selType === '支出', brandMain: this.brandMain,
              onTap: () => { this.selType = '支出'; } })
            FilterChip({ label: '收入', selected: this.selType === '收入', brandMain: this.brandMain,
              onTap: () => { this.selType = '收入'; } })
            FilterChip({ label: '往来', selected: this.selType === '往来', brandMain: this.brandMain,
              onTap: () => { this.selType = '往来'; } })
          }
          .width('100%')

          // 分类（多选，可同时勾选多个）
          this.sectionLabel('分类')
          Flex({ wrap: FlexWrap.Wrap }) {
            FilterChip({ label: '全部', selected: this.selCategories.length === 0, brandMain: this.brandMain,
              onTap: () => { this.selCategories = []; } })
            ForEach(this.getCategoryOptions(), (c: string) => {
              FilterChip({ label: c, selected: this.selCategories.includes(c), brandMain: this.brandMain,
                onTap: () => { this.toggleCategory(c); } })
            }, (c: string) => c)
          }
          .width('100%')

          // 来源账户
          this.sectionLabel('来源账户')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.getSourceOptions(), (s: string) => {
              FilterChip({ label: s, selected: this.selSource === s, brandMain: this.brandMain,
                onTap: () => { this.selSource = s; } })
            }, (s: string) => s)
          }
          .width('100%')

          // 关键词（账单名称模糊匹配）
          this.sectionLabel('关键词')
          Row() {
            SymbolGlyph($r('sys.symbol.magnifyingglass'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
            TextInput({ placeholder: '搜索账单名称', text: this.keyword })
              .layoutWeight(1)
              .height(40)
              .fontSize(14)
              .backgroundColor(Color.Transparent)
              .padding({ left: 8, right: 8 })
              .onChange((v: string) => { this.keyword = v; })
            if (this.keyword.length > 0) {
              SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
                .fontSize(16)
                .fontColor([$r('app.color.text_secondary')])
                .opacity(0.6)
                .accessibilityText('清除搜索关键词')
                .onClick(() => { this.keyword = ''; })
            }
          }
          .width('100%')
          .height(44)
          .borderRadius(12)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.border_color') })
          .padding({ left: 12, right: 12 })
          .alignItems(VerticalAlign.Center)

          // 消费地点（账单中记录过地点时展示）
          if (this.getLocationOptions().length > 0) {
            this.sectionLabel('消费地点')
            Flex({ wrap: FlexWrap.Wrap }) {
              FilterChip({ label: '不限', selected: this.selLocation === '', brandMain: this.brandMain,
                onTap: () => { this.selLocation = ''; } })
              ForEach(this.getLocationOptions(), (loc: string) => {
                FilterChip({ label: loc, selected: this.selLocation === loc, brandMain: this.brandMain,
                  onTap: () => { this.selLocation = loc; } })
              }, (loc: string) => loc)
            }
            .width('100%')
          }

          // 金额区间
          this.sectionLabel('金额区间')
          Row({ space: 10 }) {
            TextInput({ placeholder: '最低金额', text: this.amountMin })
              .type(InputType.Number)
              .layoutWeight(1)
              .height(40)
              .fontSize(14)
              .borderRadius(12)
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 1, color: $r('app.color.border_color') })
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => { this.amountMin = v; })

            Text('至')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))

            TextInput({ placeholder: '最高金额', text: this.amountMax })
              .type(InputType.Number)
              .layoutWeight(1)
              .height(40)
              .fontSize(14)
              .borderRadius(12)
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 1, color: $r('app.color.border_color') })
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => { this.amountMax = v; })
          }
          .width('100%')

          // 日期范围（可跨月，优先于浏览月份）
          this.sectionLabel('日期范围')
          Row({ space: 8 }) {
            Button(this.rangeReady() ?
              this.shortDate(this.dateStart) + ' - ' + this.shortDate(this.dateEnd) : '选择日期范围')
              .fontSize(13)
              .fontColor(this.rangeReady() ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
              .backgroundColor($r('app.color.card_bg'))
              .border({ width: 1, color: this.rangeReady() ? this.brandMain : $r('app.color.border_color') })
              .borderRadius(16)
              .height(36)
              .padding({ left: 14, right: 14 })
              .onClick(() => { this.pickRange(); })

            if (this.rangeReady()) {
              Button() {
                SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
                  .fontSize(16)
                  .fontColor([$r('app.color.text_secondary')])
              }
              .backgroundColor(Color.Transparent)
              .height(36)
              .padding({ left: 6, right: 6 })
              .accessibilityText('清除日期范围')
              .onClick(() => {
                this.dateStart = 0;
                this.dateEnd = 0;
              })
            }

            Text('设置后可跨月筛选')
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .opacity(0.7)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          // 其他条件：只看有退款 / 只看有凭证
          this.sectionLabel('其他条件')
          Row({ space: 8 }) {
            FilterChip({ label: '有退款', selected: this.refundOnly, brandMain: this.brandMain,
              onTap: () => { this.refundOnly = !this.refundOnly; } })
            FilterChip({ label: '有凭证图片', selected: this.voucherOnly, brandMain: this.brandMain,
              onTap: () => { this.voucherOnly = !this.voucherOnly; } })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 4, right: 4, bottom: 12 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)

      // 底部按钮：重置 / 应用
      Row({ space: 12 }) {
        Button('重置')
          .fontSize(15)
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.border_color') })
          .borderRadius(24)
          .height(44)
          .padding({ left: 24, right: 24 })
          .onClick(() => { this.resetAll(); })

        Button('应用')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .backgroundColor(this.brandMain)
          .borderRadius(24)
          .height(44)
          .layoutWeight(1)
          .onClick(() => {
            this.onApply({
              type: this.selType,
              categories: this.selCategories,
              source: this.selSource,
              amountMin: this.amountMin,
              amountMax: this.amountMax,
              dateStart: this.dateStart,
              dateEnd: this.dateEnd,
              keyword: this.keyword,
              location: this.selLocation,
              refundOnly: this.refundOnly,
              voucherOnly: this.voucherOnly
            });
            this.onClose();
          })
      }
      .width('100%')
      .padding({ top: 12, bottom: 30 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20 })
  }
}

// 账单详情由系统半模态面板承载，关闭按钮、拖动和返回交给系统。
@Component
struct BillDetailSheet {
  @StorageProp('brand_deep') brandDeep: string = '#304BC7';
  bill: BillItem = {
    id: 0,
    name: '',
    amount: 0,
    type: '支出',
    date: Date.now(),
    category: '其他',
    source: '现金'
  };
  onEdit: () => void = () => {};
  @State previewUri: string = '';
  // 独立显隐状态：侧滑返回关闭全屏预览时由 $$ 双向绑定自动复位，避免条件卡死无法再次打开
  @State previewShow: boolean = false;

  formatDate(timestamp: number): string {
    const d = new Date(timestamp);
    return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日';
  }

  closePhotoPreview(): void {
    this.previewShow = false;
    this.previewUri = '';
  }

  // 全屏预览小票图片
  @Builder
  PhotoPreviewBuilder() {
    Column() {
      Image(this.previewUri)
        .objectFit(ImageFit.Contain)
        .accessibilityText('账单图片预览')
        .width('100%')
        .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0,0,0,0.92)')
    .justifyContent(FlexAlign.Center)
    .onClick(() => { this.closePhotoPreview(); })
  }

  build() {
    Column() {
      Text('账单详情').fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary')).alignSelf(ItemAlign.Start)
        .padding({ right: 44 }).constraintSize({ minHeight: 36 }).margin({ bottom: 18 })

      Text(this.bill.name)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 4 })

      Row() {
        Row() {
          Column()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(getCategoryColor(this.bill.category))
            .margin({ right: 6 })
          Text(this.bill.category)
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
        }

        Text('·')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .margin({ left: 8, right: 8 })

        Text(txnLabel(this.bill.type, this.bill.txnType))
          .fontSize(14)
          .fontColor(countsAsIncome(this.bill.type, this.bill.txnType) ? $r('app.color.income_gold') : $r('app.color.expense_red'))

        Text('·')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .margin({ left: 8, right: 8 })

        Text((this.bill.source || '未指定') + (this.bill.transferTo ? ' → ' + this.bill.transferTo : '') +
          (this.bill.counterparty ? ' · ' + this.bill.counterparty : ''))
          .layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(14)
          .fontColor($r('app.color.text_secondary'))
      }
      .alignSelf(ItemAlign.Start)
      .margin({ bottom: 16 })

      Text(txnSign(this.bill.type, this.bill.txnType) + '¥' + this.bill.amount.toFixed(2))
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor(countsAsIncome(this.bill.type, this.bill.txnType) ? $r('app.color.income_gold') : $r('app.color.expense_red'))
        .alignSelf(ItemAlign.End)
        .margin({ bottom: 4 })

      // 消费地点（记一笔时「记地点」记录的逆地理编码地名）
      if (this.bill.locationName !== undefined && this.bill.locationName.length > 0) {
        Row() {
          SymbolGlyph($r('sys.symbol.mappin_and_rectangle'))
            .fontSize(13)
            .fontColor([$r('app.color.text_secondary')])
          Text(this.bill.locationName)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: '70%' })
            .margin({ left: 4 })
        }
        .alignSelf(ItemAlign.End)
        .margin({ bottom: 4 })
      }

      if (this.bill.refundAmount !== undefined && this.bill.refundAmount > 0) {
        Text('原支付 ¥' + (this.bill.originalAmount !== undefined ? this.bill.originalAmount : this.bill.amount + this.bill.refundAmount).toFixed(2) +
          ' · 已退款 ¥' + this.bill.refundAmount.toFixed(2))
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .alignSelf(ItemAlign.End)
          .margin({ bottom: 4 })
      }

      Text(this.formatDate(this.bill.date))
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .alignSelf(ItemAlign.End)
        .margin({ bottom: 20 })

      // 小票图片
      if (this.bill.photoUris && this.bill.photoUris.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.bill.photoUris, (uri: string) => {
            Image(uri)
              .width(72)
              .height(72)
              .borderRadius(12)
              .objectFit(ImageFit.Cover)
              .accessibilityText('查看账单图片')
              .margin({ right: 8, bottom: 8 })
              .onClick(() => { this.previewUri = uri; this.previewShow = true; })
          }, (uri: string) => uri)
        }
        .width('100%')
        .margin({ bottom: 12 })
      }

      Button('编辑')
        .width('100%')
        .height(48)
        .backgroundColor(this.brandDeep)
        .fontColor($r('app.color.text_white'))
        .borderRadius(22)
        .fontSize(15)
        .onClick(() => { this.onEdit(); })
    }
    .width('100%')
    .padding({ left: 22, right: 22, top: 20, bottom: 24 })
    .bindContentCover($$this.previewShow, this.PhotoPreviewBuilder(), {
      // 侧滑返回/点击关闭后复位状态，保证可以再次点开预览
      onDisappear: () => { this.closePhotoPreview(); }
    })
  }
}

// ========== 每日支出详情弹窗 ==========
@CustomDialog
struct DayDetailDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  day: number = 1;
  month: number = 1;
  year: number = 2026;
  bills: BillItem[] = [];
  total: number = 0;
  onClose?: () => void;

  build() {
    Column() {
      Text(`${this.year}年${this.month}月${this.day}日 支出明细`)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 12 })

      Text(`合计：¥${this.total.toFixed(2)}`)
        .fontSize(16)
        .fontColor($r('app.color.expense_red'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 16 })

      List() {
        ForEach(this.bills, (item: BillItem) => {
          ListItem() {
            Row() {
              Column() { }
              .width(6)
              .height(6)
              .borderRadius(3)
              .backgroundColor(getCategoryColor(item.category))
              .margin({ right: 10 })

              Text(item.category)
                .fontSize(14)
                .fontColor($r('app.color.text_secondary'))
                .margin({ right: 10 })

              Text(item.name)
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)

              Text('¥' + item.amount.toFixed(2))
                .fontSize(16)
                .fontColor($r('app.color.expense_red'))
            }
            .width('100%')
            .padding({ top: 8, bottom: 8 })
            .borderRadius(8)
          }
        }, (item: BillItem) => item.id.toString())
      }
      .width('100%')
      .height(200)
      .backgroundColor(Color.Transparent)

      Button('关闭')
        .width('100%')
        .height(44)
        .backgroundColor(this.brandMain)
        .fontColor($r('app.color.text_white'))
        .borderRadius(22)
        .fontSize(15)
        .margin({ top: 12 })
        .onClick(() => {
          if (this.controller) {
            this.controller.close();
          } else if (this.onClose) {
            this.onClose();
          }
        })
    }
    .width('85%')
    .padding(20)
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(24)
  }
}


// ========== 多日支出详情弹窗 ==========
@CustomDialog
struct MultiDayDetailDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  dateRange: string = '';
  bills: BillItem[] = [];
  total: number = 0;
  onClose?: () => void;

  @State groupedDays: number[] = [];
  @State groupedBills: Record<string, BillItem[]> = {};

  aboutToAppear() {
    const grouped: Record<string, BillItem[]> = {};
    this.bills.forEach((bill: BillItem) => {
      const d = new Date(bill.date);
      const day = d.setHours(0, 0, 0, 0).toString();
      if (!grouped[day]) {
        grouped[day] = [];
      }
      grouped[day].push(bill);
    });
    this.groupedBills = grouped;
    const keys: string[] = Object.keys(grouped);
    keys.sort((a: string, b: string) => parseInt(a) - parseInt(b));
    this.groupedDays = keys.map((k: string) => parseInt(k));
  }

  build() {
    Column() {
      Text(`${this.dateRange} 支出明细`)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 8 })

      Text(`合计：¥${this.total.toFixed(2)}`)
        .fontSize(16)
        .fontColor($r('app.color.expense_red'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 16 })

      List() {
        ForEach(this.groupedDays, (day: number) => {
          ListItem() {
            Column() {
              Row() {
                Text((new Date(day).getMonth() + 1) + '月' + new Date(day).getDate() + '日')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ bottom: 6 })
              }
              .width('100%')
              .alignSelf(ItemAlign.Start)

              ForEach(this.groupedBills[day.toString()] || [], (item: BillItem) => {
                Row() {
                  Column() { }
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor(getCategoryColor(item.category))
                  .margin({ right: 10 })

                  Text(item.category)
                    .fontSize(14)
                    .fontColor($r('app.color.text_secondary'))
                    .margin({ right: 10 })

                  Text(item.name)
                    .fontSize(16)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)

                  Text('¥' + item.amount.toFixed(2))
                    .fontSize(16)
                    .fontColor($r('app.color.expense_red'))
                }
                .width('100%')
                .padding({ top: 6, bottom: 6 })
                .borderRadius(8)
              }, (item: BillItem) => item.id.toString())
            }
            .width('100%')
            .padding({ top: 8, bottom: 8 })
          }
        }, (day: number) => day.toString())
      }
      .width('100%')
      .height(220)
      .backgroundColor(Color.Transparent)

      Button('关闭')
        .width('100%')
        .height(44)
        .backgroundColor(this.brandMain)
        .fontColor($r('app.color.text_white'))
        .borderRadius(22)
        .fontSize(15)
        .margin({ top: 12 })
        .onClick(() => {
          try {
            if (this.controller) {
              this.controller.close();
            }
          } catch (e) {
            console.error('controller.close 失败', e);
          }
          if (this.onClose) {
            this.onClose();
          }
        })
    }
    .width('85%')
    .padding(20)
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(24)
  }
}

// ========== 报销包导出弹层（多选支出账单，清单 CSV + 小票图片打包 zip 分享，构建器见 Index.ExpensePackSheetBuilder） ==========
// 账单懒加载数据源：配合 List + LazyForEach 只创建可见行，
// 避免账单多时 ForEach 全量渲染导致弹层打开卡顿
class ExpensePackDataSource implements IDataSource {
  private items: BillItem[] = [];
  private listeners: DataChangeListener[] = [];

  setItems(items: BillItem[]): void {
    this.items = items;
    this.listeners.forEach((listener: DataChangeListener) => {
      listener.onDataReloaded();
    });
  }

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): BillItem {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) === -1) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const pos: number = this.listeners.indexOf(listener);
    if (pos !== -1) {
      this.listeners.splice(pos, 1);
    }
  }
}

// V2 状态管理：@Local 内部多选状态 + @Param 父组件数据/回调 + @Computed 全局信号
@ComponentV2
struct ExpensePackSheetContent {
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Param onClose: () => void = () => {};
  // 待选的支出账单（父组件传入，已按日期倒序）
  @Param bills: BillItem[] = [];
  @Param onExport: (ids: number[], format: string) => void = () => {};
  @Local selectedIds: number[] = [];  // 已勾选的账单 id
  @Local dataSource: ExpensePackDataSource = new ExpensePackDataSource();  // 列表懒加载数据源
  @Local exportFormat: string = 'zip';  // 导出格式：zip 压缩包 / png 长图 / pdf 报销单

  aboutToAppear(): void {
    this.dataSource.setItems(this.bills);
  }

  isSelected(id: number): boolean {
    return this.selectedIds.indexOf(id) !== -1;
  }

  toggleSelect(id: number): void {
    if (this.isSelected(id)) {
      this.selectedIds = this.selectedIds.filter((v: number): boolean => v !== id);
    } else {
      this.selectedIds = [...this.selectedIds, id];
    }
    hapticTick();
  }

  isAllSelected(): boolean {
    return this.bills.length > 0 && this.selectedIds.length === this.bills.length;
  }

  toggleSelectAll(): void {
    if (this.isAllSelected()) {
      this.selectedIds = [];
    } else {
      this.selectedIds = this.bills.map((b: BillItem): number => b.id);
    }
    hapticTick();
  }

  // 已勾选账单的合计金额
  getSelectedTotal(): number {
    let total: number = 0;
    this.bills.forEach((b: BillItem) => {
      if (this.isSelected(b.id)) {
        total += b.amount;
      }
    });
    return total;
  }

  formatDate(timestamp: number): string {
    const d = new Date(timestamp);
    return d.getFullYear() + '-' +
      String(d.getMonth() + 1).padStart(2, '0') + '-' +
      String(d.getDate()).padStart(2, '0');
  }

  confirmExport(): void {
    if (this.selectedIds.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请先勾选要报销的账单', duration: 1500 });
      return;
    }
    this.onExport([...this.selectedIds], this.exportFormat);
  }

  // 格式说明文案
  getFormatHint(): string {
    if (this.exportFormat === 'png') {
      return '生成一张报销明细长图，方便直接发到聊天里';
    }
    if (this.exportFormat === 'pdf') {
      return '生成 PDF 报销单：明细清单 + 小票附件页';
    }
    return 'CSV 明细清单 + 小票原图，打包 zip 压缩包';
  }

  // 导出格式选择 chip
  @Builder
  FormatChip(format: string, label: string) {
    AppChip({ label: label, selected: this.exportFormat === format, brandMain: this.brandMain,
      chipHeight: 28, chipRadius: 14, marginBottom: 0, onTap: () => {
        this.exportFormat = format;
        hapticTick();
      } })
  }

  build() {
    Column() {
      Text('报销包导出')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 24, bottom: 4 })
        .alignSelf(ItemAlign.Start)

      Text('勾选需要报销的账单，选择导出格式打包分享')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .margin({ bottom: 14 })
        .alignSelf(ItemAlign.Start)

      // 全选 / 合计行
      Row() {
        Row() {
          SymbolGlyph(this.isAllSelected() ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.circle'))
            .fontSize(20)
            .fontColor([this.isAllSelected() ? this.brandMain : $r('app.color.text_secondary')])
          Text('全选（' + this.bills.length + ' 笔支出）')
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
            .margin({ left: 6 })
        }
        .onClick(() => { this.toggleSelectAll(); })

        Blank()

        Column() {
          Text('已选 ' + this.selectedIds.length + ' 笔')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
          Text('¥' + this.getSelectedTotal().toFixed(2))
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.expense_red'))
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .margin({ bottom: 10 })

      Divider()
        .color($r('app.color.border_color'))
        .margin({ bottom: 4 })

      // 账单多选列表（LazyForEach 懒加载：只渲染可见行，账单再多也不卡）
      List() {
        LazyForEach(this.dataSource, (item: BillItem) => {
          ListItem() {
            Row() {
              SymbolGlyph(this.isSelected(item.id) ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.circle'))
                .fontSize(20)
                .fontColor([this.isSelected(item.id) ? this.brandMain : $r('app.color.text_secondary')])

              Column() {
                Row() {
                  Text(item.name)
                    .fontSize(15)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  if (item.photoUris !== undefined && item.photoUris.length > 0) {
                    SymbolGlyph($r('sys.symbol.paperclip'))
                      .fontSize(13)
                      .fontColor([$r('app.color.text_secondary')])
                      .margin({ left: 6 })
                  }
                }
                .width('100%')

                Row() {
                  Text(this.formatDate(item.date) + ' · ' + item.category + ' · ' + item.source)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')
                .margin({ top: 2 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 10 })

              Text('¥' + item.amount.toFixed(2))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.expense_red'))
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
            .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
            .onClick(() => { this.toggleSelect(item.id); })
          }
        }, (item: BillItem) => item.id.toString() + (this.isSelected(item.id) ? '_1' : '_0'))
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)

      // 底部固定操作区：导出格式选择 + 操作按钮
      Column() {
        Row() {
          this.FormatChip('zip', '压缩包')
          this.FormatChip('png', '长图')
          this.FormatChip('pdf', 'PDF')
        }
        .width('100%')

        Text(this.getFormatHint())
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6, bottom: 10 })
          .alignSelf(ItemAlign.Start)

        Row() {
          Button('取消')
            .backgroundColor($r('app.color.card_bg'))
            .fontColor($r('app.color.text_secondary'))
            .border({ width: 1, color: $r('app.color.border_color') })
            .borderRadius(21)
            .height(42)
            .fontSize(15)
            .layoutWeight(1)
            .onClick(() => { this.onClose(); })

          Blank()
            .width(12)

          Button('导出报销包')
            .backgroundColor(this.brandMain)
            .fontColor($r('app.color.text_white'))
            .borderRadius(21)
            .height(42)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .layoutWeight(2)
            .onClick(() => { this.confirmExport(); })
        }
        .width('100%')
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, bottom: 24 })
  }
}

// ========== 隐私锁 PIN 设置弹窗（两步：输入 + 确认） ==========
@CustomDialog
struct PinSetupDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  @State step: number = 1;
  @State firstPin: string = '';
  @State input: string = '';
  @State visible: boolean = false;
  @State errorText: string = '';
  @State shakeX: number = 0;
  @State pressedKey: string = '';
  @State backupInput: string = '';
  @State backupErrorText: string = '';
  @State hintInput: string = '';
  // 步骤左右切换：前进时新页从右滑入(slideInX)、旧页向左滑出(slideOutX)，后退相反
  @State slideInX: number = 96;
  @State slideOutX: number = -96;
  onDone: (pin: string, backup: string, hint: string) => void = () => {};

  private pressKey(key: string) {
    if (this.input.length >= 6) {
      return;
    }
    this.input += key;
    this.errorText = '';
    if (this.input.length === 6) {
      this.handleFull();
    }
  }

  private deleteKey() {
    if (this.input.length === 0) {
      return;
    }
    this.input = this.input.substring(0, this.input.length - 1);
    this.errorText = '';
  }

  private handleFull() {
    if (this.step === 1) {
      this.firstPin = this.input;
      this.input = '';
      this.errorText = '';
      this.goStep(2);
    } else {
      if (this.input !== this.firstPin) {
        this.errorText = '两次输入不一致，请重新设置';
        this.shake();
        // 后退回第 1 步：旧页向右滑出、新页从左滑入
        this.slideInX = -96;
        this.slideOutX = 96;
        setTimeout(() => {
          this.input = '';
          this.firstPin = '';
          animateTo({ duration: 320, curve: AnimationConfig.SPRING_SOFT }, () => {
            this.step = 1;
          });
        }, 350);
        return;
      }
      // 数字密码确认完成，进入备用密码步骤
      this.input = '';
      this.errorText = '';
      this.goStep(3);
    }
  }

  // 前进到下一步：先更新滑入/滑出方向并渲染一帧，再切换步骤触发左右滑动转场
  private goStep(next: number) {
    this.slideInX = 96;
    this.slideOutX = -96;
    setTimeout(() => {
      animateTo({ duration: 320, curve: AnimationConfig.SPRING_SOFT }, () => {
        this.step = next;
      });
    }, 40);
  }

  // 步骤页转场：出现时从 slideInX 一侧滑入，消失时向 slideOutX 一侧滑出
  private stepSlideEffect(): TransitionEffect {
    return TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.animation({ duration: 320, curve: AnimationConfig.SPRING_SOFT })
        .combine(TransitionEffect.translate({ x: this.slideInX })),
      TransitionEffect.OPACITY.animation({ duration: 320, curve: AnimationConfig.SPRING_SOFT })
        .combine(TransitionEffect.translate({ x: this.slideOutX }))
    );
  }

  private finishBackup() {
    const backup = this.backupInput.trim();
    if (backup.length === 0) {
      this.backupErrorText = '请输入备用密码';
      return;
    }
    this.controller.close();
    this.onDone(this.firstPin, backup, this.hintInput.trim());
  }

  private shake() {
    animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
      this.shakeX = -12;
    });
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.shakeX = 12;
      });
    }, 70);
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.shakeX = -6;
      });
    }, 140);
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.shakeX = 0;
      });
    }, 210);
  }

  @Builder
  PinKeyBuilder(key: string) {
    Text(key)
      .fontSize(24)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.text_primary'))
      .width(64)
      .height(64)
      .textAlign(TextAlign.Center)
      .backgroundColor(this.pressedKey === key ? this.brandMain : $r('app.color.bg_main'))
      .fontColor(this.pressedKey === key ? $r('app.color.text_white') : $r('app.color.text_primary'))
      .borderRadius(32)
      .scale({
        x: this.pressedKey === key ? 0.88 : 1,
        y: this.pressedKey === key ? 0.88 : 1
      })
      .animation({ duration: 120, curve: Curve.Friction })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) {
          this.pressedKey = key;
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.pressedKey = '';
          if (event.type === TouchType.Up) {
            this.pressKey(key);
          }
        }
      })
  }

  @Builder
  PinKeyRow(keys: string[]) {
    Row({ space: 14 }) {
      ForEach(keys, (k: string) => {
        this.PinKeyBuilder(k)
      }, (k: string) => k)
    }
  }

  @Builder
  SetupStepHeaderBuilder(title: string, subtitle: string) {
    Column() {
      Text(title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))

      Row({ space: 6 }) {
        Row()
          .width(20)
          .height(4)
          .borderRadius(2)
          .backgroundColor(this.step === 1 ? this.brandMain : $r('app.color.border_color'))
        Row()
          .width(20)
          .height(4)
          .borderRadius(2)
          .backgroundColor(this.step === 2 ? this.brandMain : $r('app.color.border_color'))
        Row()
          .width(20)
          .height(4)
          .borderRadius(2)
          .backgroundColor(this.step === 3 ? this.brandMain : $r('app.color.border_color'))
      }
      .margin({ top: 10 })

      Text(subtitle)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 6 })
    }
  }

  // 步骤 1/2 共用的密码键盘内容
  @Builder
  PinKeypadContentBuilder() {
      Row({ space: 10 }) {
        ForEach([0, 1, 2, 3, 4, 5], (i: number) => {
          Column() {
            if (i < this.input.length) {
              Text(this.visible ? this.input.substring(i, i + 1) : '●')
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .transition(TransitionEffect.OPACITY
                  .animation({ duration: 180, curve: Curve.Friction })
                  .combine(TransitionEffect.scale({ x: 0.4, y: 0.4 })))
            }
          }
          .width(36)
          .height(42)
          .justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.bg_main'))
          .borderRadius(10)
          .border({
            width: 1.5,
            color: i < this.input.length ? this.brandMain : $r('app.color.border_color')
          })
        }, (i: number) => i.toString())
      }
      .margin({ top: 20 })
      .translate({ x: this.shakeX })

      Row() {
        SymbolGlyph(this.visible ? $r('sys.symbol.eye_slash') : $r('sys.symbol.eye'))
          .fontSize(16)
          .fontColor([$r('app.color.text_secondary')])
        Text(this.visible ? '隐藏密码' : '显示密码')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .margin({ left: 4 })
      }
      .margin({ top: 14 })
      .onClick(() => {
        this.visible = !this.visible;
      })

      if (this.errorText.length > 0) {
        Text(this.errorText)
          .fontSize(13)
          .fontColor($r('app.color.expense_red'))
          .margin({ top: 10 })
          .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
      }

      Column({ space: 12 }) {
        this.PinKeyRow(['1', '2', '3'])
        this.PinKeyRow(['4', '5', '6'])
        this.PinKeyRow(['7', '8', '9'])
        Row({ space: 14 }) {
          Column() {
          }
          .width(64)
          .height(64)

          this.PinKeyBuilder('0')

          Column() {
            SymbolGlyph($r('sys.symbol.delete_left_fill'))
              .fontSize(24)
              .fontColor([$r('app.color.text_secondary')])
              .accessibilityText('退格')
          }
          .width(64)
          .height(64)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.deleteKey();
          })
        }
      }
      .margin({ top: 20 })

      Text('取消')
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 14 })
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .onClick(() => {
          this.controller.close();
        })
  }

  // 步骤 3 的备用密码 + 密码提示内容
  @Builder
  BackupContentBuilder() {
        TextInput({ placeholder: '请输入备用密码', text: this.backupInput })
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .height(48)
          .fontSize(16)
          .backgroundColor($r('app.color.bg_main'))
          .borderRadius(12)
          .border({ width: 1, color: $r('app.color.border_color') })
          .padding({ left: 16, right: 16 })
          .margin({ top: 20 })
          .onChange((val: string) => {
            this.backupInput = val;
            this.backupErrorText = '';
          })
          .onSubmit(() => {
            this.finishBackup();
          })

        Text('密码提示（选填，忘记密码时显示）')
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .alignSelf(ItemAlign.Start)
          .margin({ top: 16 })

        TextInput({ placeholder: '例如：我的生日', text: this.hintInput })
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .height(44)
          .fontSize(14)
          .backgroundColor($r('app.color.bg_main'))
          .borderRadius(12)
          .border({ width: 1, color: $r('app.color.border_color') })
          .padding({ left: 16, right: 16 })
          .margin({ top: 8 })
          .maxLength(30)
          .onChange((val: string) => {
            this.hintInput = val;
          })

        if (this.backupErrorText.length > 0) {
          Text(this.backupErrorText)
            .fontSize(13)
            .fontColor($r('app.color.expense_red'))
            .margin({ top: 10 })
            .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
        }

        Button('完成')
          .width('100%')
          .height(44)
          .fontSize(16)
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(22)
          .margin({ top: 20 })
          .onClick(() => {
            this.finishBackup();
          })

        Text('取消')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 14 })
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .onClick(() => {
            this.controller.close();
          })
  }

  build() {
    Column() {
      if (this.step === 1) {
        Column() {
          SymbolGlyph($r('sys.symbol.lock'))
            .fontSize(40)
            .fontColor([this.brandMain])
            .margin({ bottom: 10 })
          this.SetupStepHeaderBuilder('设置隐私密码', '请输入 6 位数字密码')
          this.PinKeypadContentBuilder()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .transition(this.stepSlideEffect())
      } else if (this.step === 2) {
        Column() {
          SymbolGlyph($r('sys.symbol.lock'))
            .fontSize(40)
            .fontColor([this.brandMain])
            .margin({ bottom: 10 })
          this.SetupStepHeaderBuilder('确认隐私密码', '请再次输入刚才的密码')
          this.PinKeypadContentBuilder()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .transition(this.stepSlideEffect())
      } else {
        Column() {
          SymbolGlyph($r('sys.symbol.key'))
            .fontSize(40)
            .fontColor([this.brandMain])
            .margin({ bottom: 10 })
          this.SetupStepHeaderBuilder('设置备用密码', '忘记数字密码时可用它解锁，无位数限制')
          this.BackupContentBuilder()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .transition(this.stepSlideEffect())
      }
    }
    .alignItems(HorizontalAlign.Center)
    .width('88%')
    .padding({ top: 28, bottom: 18, left: 20, right: 20 })
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(28)
    .clip(true)
  }
}

// ========== 验证隐私锁密码弹窗（关闭/敏感操作前验证） ==========
@CustomDialog
struct PinVerifyDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  @State input: string = '';
  @State errorText: string = '';
  @State shakeX: number = 0;
  @State dotsError: boolean = false;
  @State pressedKey: string = '';
  @State mode: number = 0;
  @State backupInput: string = '';
  @State hintText: string = '';
  @State hasBackup: boolean = false;
  title: string = '验证密码';
  contextProvider: () => common.UIAbilityContext | undefined = () => undefined;
  onVerified: () => void = () => {};

  aboutToAppear() {
    this.init();
  }

  async init(): Promise<void> {
    const context = this.contextProvider();
    if (!context) {
      return;
    }
    this.hintText = await getLockHint(context);
    this.hasBackup = await isBackupSet(context);
  }

  private pressKey(key: string) {
    if (this.input.length >= 6) {
      return;
    }
    this.input += key;
    this.errorText = '';
    if (this.input.length === 6) {
      this.tryVerifyPin();
    }
  }

  private deleteKey() {
    if (this.input.length > 0) {
      this.input = this.input.substring(0, this.input.length - 1);
      this.errorText = '';
    }
  }

  private shake() {
    animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
      this.shakeX = -12;
    });
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.shakeX = 12;
      });
    }, 70);
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.shakeX = -6;
      });
    }, 140);
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.shakeX = 0;
      });
    }, 210);
  }

  async tryVerifyPin(): Promise<void> {
    const context = this.contextProvider();
    if (!context) {
      return;
    }
    const ok = await verifyPin(context, this.input);
    if (ok) {
      this.controller.close();
      this.onVerified();
    } else {
      this.input = '';
      this.errorText = '密码错误，请重试';
      this.dotsError = true;
      this.shake();
      setTimeout(() => {
        this.dotsError = false;
      }, 600);
    }
  }

  async tryVerifyBackup(): Promise<void> {
    const pwd = this.backupInput.trim();
    if (pwd.length === 0) {
      this.errorText = '请输入备用密码';
      return;
    }
    const context = this.contextProvider();
    if (!context) {
      return;
    }
    const ok = await verifyBackupPassword(context, pwd);
    if (ok) {
      this.controller.close();
      this.onVerified();
    } else {
      this.backupInput = '';
      this.errorText = '备用密码错误，请重试';
    }
  }

  @Builder
  VerifyKeyBuilder(key: string) {
    Text(key)
      .fontSize(24)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.pressedKey === key ? $r('app.color.text_white') : $r('app.color.text_primary'))
      .width(64)
      .height(64)
      .textAlign(TextAlign.Center)
      .backgroundColor(this.pressedKey === key ? this.brandMain : $r('app.color.bg_main'))
      .borderRadius(32)
      .scale({
        x: this.pressedKey === key ? 0.88 : 1,
        y: this.pressedKey === key ? 0.88 : 1
      })
      .animation({ duration: 120, curve: Curve.Friction })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) {
          this.pressedKey = key;
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.pressedKey = '';
          if (event.type === TouchType.Up) {
            this.pressKey(key);
          }
        }
      })
  }

  @Builder
  VerifyKeyRow(keys: string[]) {
    Row({ space: 14 }) {
      ForEach(keys, (k: string) => {
        this.VerifyKeyBuilder(k)
      }, (k: string) => k)
    }
  }

  build() {
    Column() {
      SymbolGlyph(this.mode === 0 ? $r('sys.symbol.lock') : $r('sys.symbol.key'))
        .fontSize(40)
        .fontColor([this.brandMain])
        .margin({ bottom: 10 })

      Text(this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))

      if (this.mode === 0) {
        Text('请输入数字密码以继续')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6 })

        Row({ space: 10 }) {
          ForEach([0, 1, 2, 3, 4, 5], (i: number) => {
            Column() {
              if (i < this.input.length) {
                Column() {
                }
                .width(12)
                .height(12)
                .borderRadius(6)
                .backgroundColor(this.dotsError ? $r('app.color.expense_red') : this.brandMain)
                .transition(TransitionEffect.OPACITY
                  .animation({ duration: 200, curve: AnimationConfig.SPRING })
                  .combine(TransitionEffect.scale({ x: 0.2, y: 0.2 })))
              }
            }
            .width(18)
            .height(18)
            .borderRadius(9)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .border({
              width: 1.5,
              color: i < this.input.length
                ? (this.dotsError ? $r('app.color.expense_red') : this.brandMain)
                : $r('app.color.border_color')
            })
          }, (i: number) => i.toString() + (this.dotsError ? '_e' : ''))
        }
        .margin({ top: 20 })
        .translate({ x: this.shakeX })

        if (this.errorText.length > 0) {
          Text(this.errorText)
            .fontSize(13)
            .fontColor($r('app.color.expense_red'))
            .margin({ top: 10 })
            .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
        }

        Column({ space: 12 }) {
          this.VerifyKeyRow(['1', '2', '3'])
          this.VerifyKeyRow(['4', '5', '6'])
          this.VerifyKeyRow(['7', '8', '9'])
          Row({ space: 14 }) {
            Column() {
            }
            .width(64)
            .height(64)

            this.VerifyKeyBuilder('0')

            Column() {
              SymbolGlyph($r('sys.symbol.delete_left_fill'))
                .fontSize(24)
                .fontColor([$r('app.color.text_secondary')])
            }
            .width(64)
            .height(64)
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              this.deleteKey();
            })
          }
        }
        .margin({ top: 20 })

        Row({ space: 28 }) {
          if (this.hasBackup) {
            Text('使用备用密码')
              .fontSize(13)
              .fontColor(this.brandMain)
              .onClick(() => {
                this.mode = 1;
                this.errorText = '';
              })
          }
          Text('取消')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => {
              this.controller.close();
            })
        }
        .margin({ top: 14 })
      } else {
        if (this.hintText.length > 0) {
          Text(`提示：${this.hintText}`)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor($r('app.color.bg_main'))
            .borderRadius(14)
            .margin({ top: 14 })
        } else {
          Text('请输入设置时填写的备用密码')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 14 })
        }

        TextInput({ placeholder: '请输入备用密码', text: this.backupInput })
          .type(InputType.Normal)
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .height(48)
          .fontSize(16)
          .backgroundColor($r('app.color.bg_main'))
          .borderRadius(12)
          .border({ width: 1, color: $r('app.color.border_color') })
          .padding({ left: 16, right: 16 })
          .margin({ top: 20 })
          .onChange((val: string) => {
            this.backupInput = val;
            this.errorText = '';
          })
          .onSubmit(() => {
            this.tryVerifyBackup();
          })

        if (this.errorText.length > 0) {
          Text(this.errorText)
            .fontSize(13)
            .fontColor($r('app.color.expense_red'))
            .margin({ top: 10 })
            .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
        }

        Button('验证')
          .width('100%')
          .height(44)
          .fontSize(16)
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(22)
          .margin({ top: 20 })
          .onClick(() => {
            this.tryVerifyBackup();
          })

        Row({ space: 28 }) {
          Text('返回数字密码')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => {
              this.mode = 0;
              this.errorText = '';
            })
          Text('取消')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => {
              this.controller.close();
            })
        }
        .margin({ top: 14 })
      }
    }
    .alignItems(HorizontalAlign.Center)
    .width('88%')
    .padding({ top: 28, bottom: 18, left: 20, right: 20 })
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(28)
  }
}

// ========== 设置预算弹窗 ==========
@CustomDialog
struct SetBudgetDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  @State inputAmount: string = '';
  @State reserve: string = '';
  @State saving: boolean = false;
  currentBudget: number = 0;
  periodLabel: string = '';
  onConfirm: (amount: number) => Promise<boolean> = async (): Promise<boolean> => false;

  aboutToAppear(): void {
    if (this.currentBudget > 0) this.inputAmount = String(this.currentBudget);
  }

  private async submit(): Promise<void> {
    if (this.saving) return;
    const amount = budgetAfterReserve(this.inputAmount, this.reserve);
    if (amount <= 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请检查金额，扣除预留后需大于 0，最多两位小数' });
      return;
    }
    this.saving = true;
    const saved = await this.onConfirm(amount);
    this.saving = false;
    if (saved) this.controller.close();
  }

  build() {
    Scroll() {
    Column({ space: 14 }) {
      Text('规划生活费')
        .fontSize(22).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
      Text(this.periodLabel)
        .fontSize(14).fontColor($r('app.color.text_secondary')).maxLines(2)
      Text('本月可用金额（元）')
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
      TextInput({ placeholder: '输入生活费或支出预算', text: this.inputAmount })
        .type(InputType.NUMBER_DECIMAL).height(48).fontSize(20)
        .fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_main')).borderRadius(14)
        .accessibilityText('本月可用金额，元').onChange((value: string) => { this.inputAmount = value; })
      Text('先留出一笔（选填，元）')
        .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
      TextInput({ placeholder: '例如想存下的钱', text: this.reserve })
        .type(InputType.NUMBER_DECIMAL).height(46)
        .fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.bg_main')).borderRadius(14)
        .accessibilityText('预留金额，元').onChange((value: string) => { this.reserve = value; })
      Text('支出预算  ¥' + budgetAfterReserve(this.inputAmount, this.reserve).toFixed(2))
        .fontSize(19).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
      Text('只保存扣除预留后的预算，不会转账或记账。每天开始时，将剩余预算按剩余天数平分，再扣掉今天已花的钱。')
        .fontSize(13).fontColor($r('app.color.text_secondary'))
      Row({ space: 12 }) {
        Button('取消').layoutWeight(1).height(44)
          .backgroundColor($r('app.color.bg_main')).fontColor($r('app.color.text_secondary'))
          .onClick(() => { this.controller.close(); })
        Button(this.saving ? '保存中…' : '保存预算').layoutWeight(2).height(44)
          .backgroundColor(this.brandMain).fontColor(Color.White)
          .onClick(() => { this.submit(); })
      }
    }
    .enabled(!this.saving)
    .alignItems(HorizontalAlign.Start).width('100%').padding(22)
    }
    .width('90%').constraintSize({ maxWidth: 420, maxHeight: '88%' })
    .backgroundColor($r('app.color.card_bg')).borderRadius(26)
  }
}

// ========== 加载弹窗 ==========
@CustomDialog
struct LoadingDialog {
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  @State message: string = '正在导入...';

  build() {
    Column() {
      LoadingProgress()
        .width(48)
        .height(48)
        .color($r('app.color.text_primary'))
      Text(this.message)
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 16 })
    }
    .width('70%')
    .padding(32)
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(26)
    .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
  }
}

// ========== 记账提醒频率弹窗 ==========
@CustomDialog
struct WeekPickerDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  selectedDays: number[] = [1, 2, 3, 4, 5, 6, 7];
  @State chosenDays: number[] = [];
  onConfirm: (days: number[]) => void = () => {};
  private dayNames: string[] = ['一', '二', '三', '四', '五', '六', '日'];

  aboutToAppear() {
    this.chosenDays = [...this.selectedDays];
  }

  isDayChosen(day: number): boolean {
    return this.chosenDays.indexOf(day) >= 0;
  }

  toggleDay(day: number) {
    const idx = this.chosenDays.indexOf(day);
    if (idx >= 0) {
      this.chosenDays.splice(idx, 1);
    } else {
      this.chosenDays.push(day);
    }
  }

  setQuickPick(days: number[]) {
    this.chosenDays = [...days];
  }

  build() {
    Column() {
      Text('提醒频率')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 16 })

      // 快捷选项
      Row({ space: 8 }) {
        Text('每天')
          .fontSize(14)
          .fontColor(this.brandMain)
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.border_color') })
          .onClick(() => { this.setQuickPick([1, 2, 3, 4, 5, 6, 7]); })

        Text('工作日')
          .fontSize(14)
          .fontColor(this.brandMain)
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.border_color') })
          .onClick(() => { this.setQuickPick([1, 2, 3, 4, 5]); })

        Text('周末')
          .fontSize(14)
          .fontColor(this.brandMain)
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.border_color') })
          .onClick(() => { this.setQuickPick([6, 7]); })
      }
      .width('100%')
      .margin({ bottom: 16 })

      // 星期选择（周一~周日 = 1~7）
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
        ForEach(this.dayNames, (name: string, index: number) => {
          Text(name)
            .fontSize(15)
            .fontWeight(this.isDayChosen(index + 1) ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.isDayChosen(index + 1) ? $r('app.color.text_white') : $r('app.color.text_secondary'))
            .width(44)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(22)
            .backgroundColor(this.isDayChosen(index + 1) ? this.brandMain : $r('app.color.card_bg'))
            .border({ width: 1, color: $r('app.color.border_color') })
            .margin(6)
            .onClick(() => { this.toggleDay(index + 1); })
        }, (name: string) => name)
      }
      .width('100%')
      .margin({ bottom: 24 })

      Row() {
        Button('取消')
          .backgroundColor('transparent')
          .fontColor($r('app.color.text_secondary'))
          .borderRadius(20)
          .height(40)
          .layoutWeight(1)
          .onClick(() => { this.controller.close(); })

        Blank()
          .width(16)

        Button('保存')
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(22)
          .height(44)
          .layoutWeight(1)
          .onClick(() => {
            if (this.chosenDays.length === 0) {
              this.getUIContext().getPromptAction().showToast({ message: '请至少选择一天', duration: 1500 });
              return;
            }
            this.controller.close();
            const sorted = [...this.chosenDays].sort((a: number, b: number) => a - b);
            this.onConfirm(sorted);
          })
      }
      .width('100%')
    }
    .width('85%')
    .padding(20)
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(24)
  }
}

// ====================================================================
// 主页面
// ====================================================================
export interface BillItem extends FlowBill {
  category: string;
  tags?: string[];
  recurringKey?: string;  // 周期账单生成标记（r{规则id}_{yyyy-MM-dd}），用于幂等去重
  photoUris?: string[];  // 小票/凭证图片（应用沙箱 file:// URI）
  refundAmount?: number;   // 累计退款金额（有退款抵扣时存在）
  originalAmount?: number; // 原始支付金额（有退款抵扣时存在）
  orderNo?: string;        // 商户单号/商家订单号（微信/支付宝导入时存在，用于退款精确匹配）
  locationName?: string;   // 消费地点（记一笔时「记地点」获取的逆地理编码地名）
  linkedBillId?: number;   // 关联原账单 id（退款/报销/还款）
}

// 回收站条目：被删除的账单 + 删除时间
export interface RecycleBillItem {
  bill: BillItem;
  deletedAt: number;  // 删除时间戳
}

const RECYCLE_BIN_KEY: string = 'recycle_bills';
const RECYCLE_RETENTION_DAYS: number = 30;
const RECYCLE_RETENTION_MS: number = RECYCLE_RETENTION_DAYS * 24 * 60 * 60 * 1000;

// 周期/重复账单规则
export interface RecurringBill {
  id: number;
  name: string;
  amount: number;
  type: '收入' | '支出';
  category: string;
  source: string;
  freqType: 'weekly' | 'monthly' | 'yearly';
  dayOfWeek: number;   // 1-7（周一~周日），weekly 用
  dayOfMonth: number;  // 1-31，monthly/yearly 用
  monthOfYear: number; // 1-12，yearly 用
  startDate: number;   // 生效日（含当天）
  endDate: number;     // 0 = 无限期
  enabled: boolean;
  ledgerId: number;
  createdAt: number;
}

// 账单页：按日期分组的账单
export interface DayBillGroup {
  date: number;        // 当日零点时间戳
  dayExpense: number;  // 当日支出合计
  dayIncome: number;   // 当日收入合计
  bills: BillItem[];
}

interface ParsedBillData {
  timeStr: string;
  transType: string;
  counterparty: string;
  name: string;
  typeStr: string;
  amount: number;
  refundAmount: number; // 文件内退款已抵扣的金额
  orderNo: string; // 商户单号（用于退款按订单精确匹配）
}

// 本应用导出 CSV 中的一行账单
interface CsvBillRow {
  date: number;
  type: '收入' | '支出';
  category: string;
  name: string;
  amount: number;
  ledgerName: string;
  refundAmount: number; // 文件内退款已抵扣的金额
  orderNo: string; // 商家订单号（支付宝导入用，本应用导出为空）
  source: string;  // 资金来源账户（本应用导出列；支付宝账单无此列，留空后回退）
  tags: string[];  // 标签（本应用导出列），分号分隔
  txnType?: string;    // 业务类型（本应用导出第 11 列，旧文件无此列）
  transferTo?: string; // 转账目标账户（本应用导出第 12 列）
  counterparty?: string;
  noBalanceEffect?: boolean;
  splitId?: number;
}

// 导入微信/支付宝账单时识别到的一笔退款
interface ParsedRefund {
  date: number;          // 退款交易时间
  amount: number;        // 退款金额
  counterparty: string;  // 微信交易对方（支付宝为空）
  product: string;       // 商品/商品说明
  source: string;        // '微信' | '支付宝'
  orderNo: string;       // 商户单号/商家订单号（退款行的原始订单号）
}

// 已应用的退款记录（持久化，用于重复导入幂等与原账单净额判断）
interface RefundRecord {
  refundDate: number;  // 退款交易时间
  amount: number;      // 退款金额
  key: string;         // 匹配键（来源|交易对方或商品说明）
  billDate: number;    // 被抵扣的原账单日期
  billName: string;    // 被抵扣的原账单名称
  billId: number;      // 被抵扣的原账单 id
  orderNo?: string;    // 退款行的商户单号/商家订单号（旧记录可能没有）
}

// 被退款抵扣的既有账单（主线程同步界面用）
interface ExistingBillUpdate {
  id: number;
  amount: number;          // 抵扣后的净金额
  refundAmount: number;    // 累计退款金额
  originalAmount: number;  // 原始支付金额
}

interface ExpenseStat {
  category: string;
  total: number;
  color: string;
}

interface DailyExpenseData {
  day: number;
  amount: number;
}

// 统计页趋势图数据点（天级或月级聚合）
interface StatTrendPoint {
  label: string;  // x 轴标签，如 "8日" / "3月" / "周一"
  amount: number;
  dayStart?: number;  // 按天统计时保留完整日期，周视图可能跨月或跨年
}

// 统计页时间范围（含首尾，零点时间戳）
interface StatDateRange {
  start: number;
  end: number;
}

// 统计页周期滑条
const STAT_PERIOD_KEYS: string[] = ['week', 'month', 'year', 'all', 'range'];

export interface Padding {
  top: number;
  bottom: number;
  left: number;
  right: number;
}
interface BillWindow {
  start: number;
  end: number;
  bills: BillItem[];
  expense: number;
  income: number;
  balance: number;
}

interface CubicPoint {
  x: number;
  y: number;
  cp1x: number;
  cp1y: number;
  cp2x: number;
  cp2y: number;
}
interface Point {
  x: number;
  y: number;
}

interface BezierPoint {
  x: number;
  y: number;
  cp1x: number;
  cp1y: number;
  cp2x: number;
  cp2y: number;
}

interface DialogResult {
  index: number;
}


interface BackupData {
  version: string;
  exportTime: string;
  bills: BillItem[];
  assets: AssetCategory[];
  campusBudget?: CampusBudget;
  monthlyBudgets?: Record<string, number>;
  expected?: ExpectedIncome[];
  reimbursements?: ReimburseItem[];
  splits?: SplitRecord[];
  goals?: SavingGoal[];
  credits?: CreditAccount[];
  ledgers?: LedgerItem[];  // 旧版本备份无此字段
  recurring?: RecurringBill[];  // 旧版本备份无此字段
}

interface DialogButton {
  text: string;
  color: string;
}
// ========== 选择月份弹窗 ==========
@CustomDialog
struct MonthPickerDialog {
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  @State selectedDate: Date = new Date();
  onConfirm?: (year: number, month: number) => void;

  build() {
    Column() {
      Text('选择月份')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 4, bottom: 16 })
        .alignSelf(ItemAlign.Start)

      DatePicker({
        selected: this.selectedDate,
        start: new Date(2000, 0, 1),
        end: new Date(2099, 11, 31)
      })
        .onChange((value: DatePickerResult) => {
          const year = value.year ?? new Date().getFullYear();
          const month = value.month ?? new Date().getMonth();
          const day = value.day ?? 1;
          this.selectedDate = new Date(year, month, day);
        })
        .margin({ bottom: 16 })

      Row() {
        Button('取消')
          .backgroundColor('transparent')
          .fontColor($r('app.color.text_secondary'))
          .borderRadius(20)
          .height(40)
          .layoutWeight(1)
          .onClick(() => { this.controller.close(); })

        Blank().width(16)

        Button('确定')
          .backgroundColor(this.brandMain)
          .fontColor($r('app.color.text_white'))
          .borderRadius(22)
          .height(44)
          .layoutWeight(1)
          .onClick(() => {
            if (this.onConfirm) {
              const year = this.selectedDate.getFullYear();
              const month = this.selectedDate.getMonth() + 1;
              this.onConfirm(year, month);
            }
            this.controller.close();
          })
      }
      .width('100%')
    }
    .width('85%')
    .padding(20)
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(26)
    .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
  }
}

// ========== 主题颜色选择弹窗 ==========
@CustomDialog
struct BrandThemePickerDialog {
  controller: CustomDialogController = new CustomDialogController({
    builder: () => {}
  });
  @StorageProp('brand_theme_index') currentIndex: number = 0;
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  onSelect?: (index: number) => void = () => {};

  build() {
    Column() {
      Text('主题颜色')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 4, bottom: 20 })

      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(BRAND_THEMES, (preset: BrandThemePreset, index: number) => {
          Column() {
            Column() {
              if (this.currentIndex === index) {
                Text('✓')
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
              }
            }
            .width(44)
            .height(44)
            .borderRadius(22)
            .backgroundColor(preset.light.main)
            .border({
              width: this.currentIndex === index ? 3 : 1,
              color: this.currentIndex === index ? this.brandMain : $r('app.color.border_color')
            })
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              if (this.onSelect) {
                this.onSelect(index);
              }
            })

            Text(preset.name)
              .fontSize(12)
              .fontColor(this.currentIndex === index ? this.brandMain : $r('app.color.text_secondary'))
              .margin({ top: 8 })
          }
          .width('33.33%')
          .margin({ bottom: 16 })
        }, (preset: BrandThemePreset) => preset.name)
      }
      .width('100%')

      Button('完成')
        .width('100%')
        .height(44)
        .backgroundColor(this.brandMain)
        .fontColor($r('app.color.text_white'))
        .borderRadius(22)
        .fontSize(15)
        .margin({ top: 4 })
        .onClick(() => {
          this.controller.close();
        })
    }
    .width('85%')
    .padding(20)
    .backgroundColor($r('app.color.glass_bg'))
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .borderRadius(24)
  }
}

// ========== 账本切换弹层（原生半模态 bindSheet，构建器见 Index.LedgerSheetBuilder） ==========

@ComponentV2
struct PlanMetric {
  @Param label: string = '';
  @Param value: number = 0;

  build() {
    Column({ space: 4 }) {
      Text(this.label).fontSize(12).fontColor($r('app.color.text_secondary'))
      Text('¥' + this.value.toFixed(2))
        .fontSize(17).minFontSize(10).maxFontSize(17).maxLines(1)
        .fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
    }.alignItems(HorizontalAlign.Start).width('100%')
  }
}

@Entry
@Component
struct Index {
  // 主导航栈（router→Navigation 重构）：子页面/引导页均为栈内 NavDestination（系统路由表 router_map.json）
  pathStack: NavPathStack = new NavPathStack();
  @StorageProp('brand_main') brandMain: string = '#4E6EF2';
  @StorageProp('brand_light') brandLight: string = '#7B93FF';
  @StorageProp('brand_deep') brandDeep: string = '#3A55E0';
  @StorageProp('brand_tint') brandTint: string = '#EEF1FE';
  @StorageLink('bills') @Watch('onBillsChanged') bills: BillItem[] = [];
  // 鸿蒙 7 使用 ArkUI 原生悬浮页签，较早支持悬浮栏的系统用 HdsTabs。
  private readonly useHdsTabs: boolean = deviceInfo.sdkApiVersion >= 23 &&
    !(deviceInfo.sdkApiVersion >= 26 && deviceInfo.apiAvailable('26.0.0'));
  private readonly mainTabs: TabsController = this.useHdsTabs
    ? new HdsTabsController() : new TabsController();
  @State currentTabIndex: number = 0;
  // 点按统一用短距离弹簧回位。整屏拖动保留系统的跟手与惯性。
  private readonly tabCurve: curves.ICurve = curves.interpolatingSpring(-1, 1, 380, 26);
  private tabInMotion: boolean = false;
  private pendingTabClick: number = -1;
  private tabClickTask: number = -1;
  @State private enteringTab: number = -1;
  private tabOffset: number = 0;
  private readonly tabStartOpacity: number = 0.48;
  private readonly headerMenu: MenuOptions = rightMenuOptions(true);
  private readonly activityMenu: MenuOptions = rightMenuOptions(false);
  private ledgerMenuVisible: boolean = false;
  private readonly ledgerMenu: MenuOptions = this.ledgerMenuOptions();
  // 统计页图表入场揭示进度（0→1）：变化时逐帧重绘三个 Canvas 图表
  private statRevealProgress: number = 1;
  private statTrendPoints: StatTrendPoint[] = [];
  @State periodRecords: number = 0;
  @State periodDays: number = 0;
  @State periodFlows: number = 0;
  @State periodLatest: BillItem[] = [];
  @State statYearAmounts: number[] = new Array(12).fill(0);
  // ---------- 多账本状态 ----------
  @State ledgers: LedgerItem[] = [];
  @State currentLedgerId: number = DEFAULT_LEDGER_ID;
  @State ledgerBills: BillItem[] = [];  // 当前账本过滤后的账单（供日历 Tab 绑定）
  @State currentYear: number = new Date().getFullYear();
  @State currentMonth: number = new Date().getMonth() + 1;
  @State billViewYear: number = new Date().getFullYear();
  @State billViewMonth: number = new Date().getMonth() + 1;
  @State refreshKey: number = 0;
  @State firstLoadDone: boolean = false;  // 首屏账单数据加载完成（未完成时列表区显示骨架屏）
  @State budget: number = 0;
  @State budgetRevision: number = 0;
  @State hasBudget: boolean = false;
  @State billFilterCategories: string[] = [];  // 筛选的分类（多选，空数组 = 全部）
  @State billSummaryMode: 'expense' | 'income' = 'expense';
  @State billViewMode: string = 'list';  // 账单页视图：'list' 列表 | 'calendar' 日历
  @State billSummaryPinned: boolean = true;  // 账单页汇总卡固定开关（true=常驻顶部，false=随账单滚动）
  // ---------- 月份切换内容过渡动画 ----------
  @State homeContentShiftX: number = 0;  // 记账页内容横移量（方向性滑动）
  @State homeContentAlpha: number = 1;   // 记账页内容透明度
  @State billContentShiftX: number = 0;  // 账单页内容横移量（方向性滑动）
  @State billContentAlpha: number = 1;   // 账单页内容透明度
  @State billSummaryOpacity: number = 1; // 账单页汇总卡弹出过渡透明度
  @State billSummaryScale: number = 1;   // 账单页汇总卡弹出过渡缩放
  @State planDirection: number = 1;
  @State receiptBeat: number = 0;
  @State amountPop: number = 1;
  private savedInSheet: boolean = false;
  @State statYear: number = new Date().getFullYear();
  // 统计页周期：'week' | 'month' | 'year' | 'all' | 'range'
  @State statPeriod: string = 'month';
  @State statAnchorTime: number = new Date().getTime();
  @State statRangeStart: number = 0;  // 自定义范围起始日（零点），0=未设置
  @State statRangeEnd: number = 0;  // 自定义范围结束日（零点），0=未设置
  // 统计页汇总缓存（避免每次渲染全量过滤账单）
  @State statSummaryExpense: number = 0;
  @State statSummaryIncome: number = 0;
  @State statSummaryBalance: number = 0;
  @State statSummaryAvgDaily: number = 0;
  @State statRangeLabelText: string = '';
  @State statLegendStats: ExpenseStat[] = [];
  // 周期切换时下方内容的过渡动画
  @State statContentOpacity: number = 1;
  @State statReady: boolean = false;
  @State statContentScale: number = 1;
  @State yearCanvasWidth: number = 400;
  @State planDay: number = new Date().setHours(0, 0, 0, 0);
  private midnightTimer: number = -1;
  private recentHome: BillItem[] = [];
  private calendarCache: Map<number, number[]> = new Map();
  private calendarTotals(year: number, month: number): number[] {
    const start = new Date(year, month - 1, 1).getTime();
    const bills = this.ledgerBills;
    const cached = this.calendarCache.get(start);
    if (cached) return cached;
    const end = new Date(year, month, 1).getTime();
    const totals = new Array<number>(32).fill(-1);
    for (const bill of bills) {
      if (bill.date < start || bill.date >= end) continue;
      const day = new Date(bill.date).getDate();
      if (totals[day] < 0) totals[day] = 0;
      if (countsAsExpense(bill.type, bill.txnType)) totals[day] += Math.round(bill.amount * 100);
    }
    // 只留首页、账单页和邻月，切换筛选条件不重复遍历整个账本。
    if (this.calendarCache.size >= 4) this.calendarCache.clear();
    this.calendarCache.set(start, totals);
    return totals;
  }

  private selectDeskDay(day: number, fromHome: boolean): void {
    if (!fromHome) hapticTick();
    const clear = !fromHome && this.billFilterDateStart === day && this.billFilterDateEnd === day;
    const direction = clear || day < this.billFilterDateStart ? -1 : 1;
    if (fromHome) this.clearBillFilters();
    const target = new Date(day);
    this.billViewYear = target.getFullYear();
    this.billViewMonth = target.getMonth() + 1;
    this.billFilterDateStart = clear ? 0 : day;
    this.billFilterDateEnd = clear ? 0 : day;
    this.billViewMode = 'list';
    if (fromHome) this.switchMainTab(2);
    else this.slideBillContent(direction);
  }

  private homeDay: number = -1;
  private todaySpent: number = 0;
  @State totalAsset: number = 0;
  @State accountRevision: number = 0;
  @State planAccounts: PlanAccount[] = [];
  @State pendingIn: number = 0;
  @State pendingOut: number = 0;
  @State expectedIn: number = 0;
  @State reimburseIn: number = 0;
  private openingTool: boolean = false;
  @State planMoneyVisible: boolean = false;
  @State campus: CampusBudget = emptyBudget();
  @State planStats: PlanActivity = planActivity([], emptyBudget(), DEFAULT_LEDGER_ID, DEFAULT_LEDGER_ID, Date.now());
  @State planView: string = 'month';
  @State showPlanner: boolean = false;
  @State editingWeekly: boolean = false;
  private initialPlanLoaded: boolean = false;
  private writingPlan: boolean = false;
  private planReadVersion: number = 0;
  // 成就系统：累计经验与已解锁勋章数（我的页展示）
  @State userXp: number = 0;
  @State unlockedCount: number = 0;
  // 我的页等级进度条填充动画显示值
  @State userProgressDisplay: number = 0;
  @State isDarkMode: boolean = false;
  @State isReminderOn: boolean = false;
  @State reminderHour: number = 20;
  @State reminderMinute: number = 30;
  @State reminderDays: number[] = [1, 2, 3, 4, 5, 6, 7];
  @StorageLink('currentColorMode')
  @Watch('onColorModeChanged')
  currentColorMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
  @State userTheme: string = 'system';  // 'light' | 'dark' | 'system'
  // 自定义主题颜色：选中的品牌色预设索引（弹窗与各页通过 AppStorage 联动）
  @StorageLink('brand_theme_index') brandThemeIndex: number = 0;
  // 触感反馈开关（点击/切换时的轻微振动，各处通过 hapticTick() 读取 AppStorage）
  @StorageLink('haptic_enabled') hapticEnabled: boolean = true;
  @StorageLink('haptic_intensity') hapticIntensity: number = 100;
  // 资产明细页「资产管理」入口：返回时跳转到财富页资产界面
  @StorageLink('jump_to_wealth_asset') @Watch('onJumpToWealthAsset') jumpToWealthAsset: boolean = false;
  @State billFilterTag: string = '';  // 筛选的标签，空字符串表示全部
  // 账单页筛选面板（类型/分类/来源/金额区间/自定义日期范围，支持跨月）
  @State billFilterType: string = '全部';       // '全部' | '支出' | '收入'
  @State billFilterSource: string = '全部';     // 来源账户，'全部' 表示不限
  @State billFilterAmountMin: string = '';      // 金额区间下限（空 = 不限）
  @State billFilterAmountMax: string = '';      // 金额区间上限（空 = 不限）
  @State billFilterDateStart: number = 0;       // 自定义范围起点（当日零点，0 = 不启用）
  @State billFilterDateEnd: number = 0;         // 自定义范围终点（当日零点，含当日，0 = 不启用）
  @State billFilterKeyword: string = '';        // 账单名关键词（空 = 不限，模糊匹配）
  @State billFilterLocation: string = '';       // 消费地点，空 = 不限
  @State billFilterRefundOnly: boolean = false; // 只看有退款抵扣的账单
  @State billFilterVoucherOnly: boolean = false;// 只看有凭证图片的账单
  @State showBillFilterSheet: boolean = false;  // 筛选面板显隐
  // ---------- 字号调节（适老模式）：应用内字体缩放比例 ----------
  // 1.0 标准 / 1.15 大 / 1.3 特大，通过 ApplicationContext.setFontSizeScale 全局生效
  @State fontScaleValue: number = 1.0;
  // ---------- 摇一摇快捷记账 ----------
  @State shakeQuickAddEnabled: boolean = false;  // 设置开关（默认关闭，首次开启弹引导确认）
  private shakeHelper: ShakeHelper = new ShakeHelper();
  private lastClipText: string = '';  // 上次读取的剪贴板内容（去重：同一内容只提示一次）

  private billListScroller: Scroller = new Scroller();
  private statsScrollScroller: Scroller = new Scroller();
  private profileScrollScroller: Scroller = new Scroller();
  // 账本切换半模态弹层显隐
  @State showLedgerSheet: boolean = false;
  // 记一笔半模态弹层显隐（搜索已迁移至全屏搜索页 SearchPage）
  @State showActionSheet: boolean = false;
  @State entryPressed: boolean = false;
  // 打开记一笔时预填的金额（剪贴板识别场景），空串表示不预填
  @State addPresetDay: number = 0;
  @State addPresetAmount: string = '';
  @State addScene: string = '';
  @State addSceneCategory: string = '';
  // 编辑账单半模态弹层（与记一笔一致的弹出效果）
  @State showEditSheet: boolean = false;
  @State editSheetBill: BillItem | null = null;
  // 报销包导出：多选支出账单半模态弹层
  @State showExpensePackSheet: boolean = false;
  // 应用内提醒中心（标题栏铃铛入口 + 半模态列表）
  @State showReminderSheet: boolean = false;
  private reminderDestination: ReminderItem | null = null;
  @State reminderItems: ReminderItem[] = [];
  @State unreadCount: number = 0;  // 未读提醒数（铃铛角标只统计未读）
  // 提醒中心动画状态：铃铛摆动 / 角标弹跳 / 未读圆点呼吸 / 加载占位
  @State bellRotate: number = 0;
  @State badgeScale: number = 1;
  @State reminderDotPulse: number = 1;
  private reminderPulseRunning: boolean = false;  // 圆点呼吸仅在页面处于前台时运行
  @State reminderLoading: boolean = false;
  private reminderBudgetMap: Record<string, number> = {};
  @State reminderCredits: ReminderCreditAccount[] = [];
  private reminderGoals: ReminderSavingGoal[] = [];
  private reminderDismissed: Record<string, number> = {};
  private reminderReadMap: Record<string, number> = {};

  @State showDetailSheet: boolean = false;
  @State detailSheetBill: BillItem | null = null;
  private editAfterDetail: boolean = false;
  @State showExportSheet: boolean = false;
  private exportScope: 'currentMonth' | 'all' | null = null;
  private setBudgetDialogController: CustomDialogController | null = null;
  private colorPalette: string[] = ASSET_PALETTE;
  private canvasCtx: CanvasRenderingContext2D | null = null;
  private trendCanvasCtx: CanvasRenderingContext2D | null = null;
  private yearCanvasCtx: CanvasRenderingContext2D | null = null;
  private trendCanvasWidth: number = 400;
  private pieCanvasWidth: number = 0;
  private monthPickerController: CustomDialogController | null = null;
  private loadingDialogController: CustomDialogController | null = null;
  private reminderWeekDialogController: CustomDialogController | null = null;
  private reminderBusy: boolean = false;
  private isLoading: boolean = false;
  // 日分组跟随列表的数据动效，首次挂载不再给每一组单独启动缩放。
  private readonly itemTransitionEffect: TransitionEffect =
    TransitionEffect.opacity(0.8).combine(TransitionEffect.translate({ y: 6 }));
  private dialogOpenAnimation: AnimateParam = {
    duration: 400,
    curve: AnimationConfig.SPRING_SOFT,
  };
  private dialogCloseAnimation: AnimateParam = {
    duration: 280,
    curve: AnimationConfig.SPRING_SOFT,
  };
  // 账本切换弹窗：原生底部上滑动画（短时长）
  private lastRefreshFlag: number = 0;
  private lastLedgerRefreshFlag: number = 0;
  private lastRecurringRefreshFlag: number = 0;
  // 已分配的最大账单 id（水位），保证新 id 始终大于历史上任何已用 id
  private billIdWatermark: number = 0;
  // 周期账单兜底补算的执行日标记（YYYY-MM-DD），避免每次页面显露都全量重扫
  private lastRecurringCheckDay: string = '';
  // 周期账单生成进行中标记，防止多处并发调用重复生成同一批账单
  private recurringGenerating: boolean = false;
  @State recurringBills: RecurringBill[] = [];

  // ---------- 隐私锁状态 ----------
  @State isPrivacyLocked: boolean = false;
  @State privacyLockEnabled: boolean = false;
  @State lockInput: string = '';
  @State lockErrorText: string = '';
  @State lockoutRemainSec: number = 0;
  @State lockUnlockSuccess: boolean = false;
  @State lockShakeX: number = 0;
  @State lockDotsError: boolean = false;
  @State pressedLockKey: string = '';
  @State lockBackupMode: boolean = false;
  @State lockBackupInput: string = '';
  @State lockBackupErrorText: string = '';
  @State lockHintText: string = '';
  privacyLockFailedCount: number = 0;
  lockoutTimer: number = -1;
  fingerprintAuthRunning: boolean = false;
  @State fingerprintAvailable: boolean = false;
  @State pressedFingerprint: boolean = false;
  @State fingerprintUnlockEnabled: boolean = false;
  // 设备是否具备指纹识别硬件（与是否已录入指纹无关；无指纹模块的设备如部分平板不显示指纹解锁开关）
  @State fingerprintSupported: boolean = true;
  fingerprintToggleBusy: boolean = false;
  @State huaweiAccount: HuaweiAccountInfo | undefined = undefined;
  pinSetupDialogController: CustomDialogController = new CustomDialogController({
    builder: PinSetupDialog({
      onDone: (pin: string, backup: string, hint: string) => { this.handlePinSaved(pin, backup, hint); }
    }),
    autoCancel: false,
    alignment: DialogAlignment.Center,
    customStyle: true,
    maskColor: 'rgba(0, 0, 0, 0.4)'
  });
  pinVerifyDialogController: CustomDialogController = new CustomDialogController({
    builder: PinVerifyDialog({
      title: '关闭隐私锁',
      contextProvider: (): common.UIAbilityContext | undefined => {
        return this.getUIContext().getHostContext() as common.UIAbilityContext;
      },
      onVerified: () => { this.doDisablePrivacyLock(); }
    }),
    autoCancel: true,
    alignment: DialogAlignment.Center,
    customStyle: true,
    maskColor: 'rgba(0, 0, 0, 0.4)'
  });
  // 修改密码前先验证原密码
  pinVerifyForModifyController: CustomDialogController = new CustomDialogController({
    builder: PinVerifyDialog({
      title: '验证密码',
      contextProvider: (): common.UIAbilityContext | undefined => {
        return this.getUIContext().getHostContext() as common.UIAbilityContext;
      },
      onVerified: () => { this.pinSetupDialogController.open(); }
    }),
    autoCancel: true,
    alignment: DialogAlignment.Center,
    customStyle: true,
    maskColor: 'rgba(0, 0, 0, 0.4)'
  });
  // 主题颜色选择弹窗
  brandThemeDialogController: CustomDialogController = new CustomDialogController({
    builder: BrandThemePickerDialog({
      onSelect: (index: number) => { this.switchBrandTheme(index); }
    }),
    autoCancel: true,
    alignment: DialogAlignment.Center,
    customStyle: true,
    maskColor: 'rgba(0, 0, 0, 0.4)'
  });

  // 验证通过后执行关闭隐私锁
  async doDisablePrivacyLock(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (context) {
        await clearPin(context);
      }
      this.privacyLockEnabled = false;
      this.fingerprintUnlockEnabled = false;
      this.fingerprintAvailable = false;
      this.lockHintText = '';
      this.getUIContext().getPromptAction().showToast({ message: '隐私锁已关闭', duration: 1500 });
    } catch (e) {
      console.error('关闭隐私锁失败: ' + JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: '关闭失败', duration: 1500 });
    }
  }


  // ---------- 隐私锁逻辑 ----------
  async initPrivacyLockState(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const enabled = await isPinSet(context);
      this.privacyLockEnabled = enabled;
      // 探测设备指纹硬件能力（无指纹模块的设备不显示设置页指纹解锁开关）
      this.checkFingerprintSupported();
      this.lockInput = '';
      this.lockErrorText = '';
      this.lockUnlockSuccess = false;
      this.lockDotsError = false;
      this.lockBackupMode = false;
      this.lockBackupInput = '';
      this.lockBackupErrorText = '';
      this.lockHintText = await getLockHint(context);
      this.fingerprintUnlockEnabled = enabled && await getFingerprintUnlockEnabled(context);
      if (enabled && this.fingerprintUnlockEnabled) {
        this.checkFingerprintAvailable();
      } else {
        this.fingerprintAvailable = false;
      }
      this.isPrivacyLocked = enabled;
      if (enabled && this.fingerprintUnlockEnabled) {
        // 锁屏出现后自动尝试指纹解锁（仅当用户开启了指纹解锁）
        setTimeout(() => {
          this.tryFingerprintUnlock();
        }, 400);
      }
      this.huaweiAccount = await loadHuaweiAccountInfo(context);
    } catch (e) {
      console.error('初始化隐私锁失败: ' + JSON.stringify(e));
    }
  }

  consumePrivacyRelockSignal() {
    const relockFlag = AppStorage.get<boolean>('privacy_should_relock') || false;
    if (relockFlag) {
      AppStorage.setOrCreate('privacy_should_relock', false);
      if (this.privacyLockEnabled) {
        this.lockInput = '';
        this.lockErrorText = '';
        this.lockUnlockSuccess = false;
        this.lockDotsError = false;
        this.lockBackupMode = false;
        this.lockBackupInput = '';
        this.lockBackupErrorText = '';
        this.isPrivacyLocked = true;
        this.editAfterDetail = false;
        this.exportScope = null;
        this.showDetailSheet = false;
        this.showExportSheet = false;
        // 锁屏出现后自动尝试指纹解锁（仅当用户开启了指纹解锁）
        if (this.fingerprintUnlockEnabled) {
          setTimeout(() => {
            this.tryFingerprintUnlock();
          }, 400);
        }
      }
    }
  }

  // 指纹能力可用性检查：设备支持且已录入指纹时返回 true
  checkFingerprintAvailable(): boolean {
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.FINGERPRINT, userAuth.AuthTrustLevel.ATL1);
      this.fingerprintAvailable = true;
    } catch (e) {
      this.fingerprintAvailable = false;
    }
    return this.fingerprintAvailable;
  }

  // 设备指纹硬件能力检查：仅 12500005（设备不支持指纹认证，如无指纹模块的平板）视为不支持；
  // 未录入指纹（12500010）等仍视为硬件支持，保留开关引导用户去系统设置录入
  checkFingerprintSupported(): boolean {
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.FINGERPRINT, userAuth.AuthTrustLevel.ATL1);
      // 查询通过说明已录入指纹，硬件必然支持
      this.fingerprintSupported = true;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      this.fingerprintSupported = err.code !== 12500005;
      console.info('指纹硬件能力检查: code=' + err.code + ' supported=' + this.fingerprintSupported);
    }
    return this.fingerprintSupported;
  }

  // 指纹解锁：用户开启后，设备已录入指纹时自动拉起系统指纹认证，成功即解锁；失败/取消则停留锁屏由用户输密码
  tryFingerprintUnlock() {
    if (!this.fingerprintUnlockEnabled) {
      return;
    }
    if (!this.isPrivacyLocked || this.lockBackupMode || this.lockoutRemainSec > 0) {
      return;
    }
    if (this.fingerprintAuthRunning) {
      return;
    }
    if (!this.checkFingerprintAvailable()) {
      return;
    }
    this.fingerprintAuthRunning = true;
    this.startFingerprintAuth('验证指纹以解锁', (ok: boolean) => {
      if (ok) {
        this.performUnlockSuccess();
      }
      // 认证失败或取消：保持锁屏，由用户输入密码解锁
    });
  }

  // 发起系统指纹认证，认证结果通过回调返回
  startFingerprintAuth(title: string, onResult: (ok: boolean) => void) {
    try {
      const challenge = new Uint8Array(16);
      for (let i = 0; i < challenge.length; i++) {
        challenge[i] = Math.floor(Math.random() * 256);
      }
      const authParam: userAuth.AuthParam = {
        challenge: challenge,
        authType: [userAuth.UserAuthType.FINGERPRINT],
        authTrustLevel: userAuth.AuthTrustLevel.ATL1
      };
      const widgetParam: userAuth.WidgetParam = {
        title: title
      };
      const authInstance = userAuth.getUserAuthInstance(authParam, widgetParam);
      const resultCallback: userAuth.IAuthCallback = {
        onResult: (result: userAuth.UserAuthResult) => {
          this.fingerprintAuthRunning = false;
          onResult(result.result === userAuth.UserAuthResultCode.SUCCESS);
        }
      };
      authInstance.on('result', resultCallback);
      authInstance.start();
    } catch (e) {
      this.fingerprintAuthRunning = false;
      console.error('启动指纹认证失败: ' + JSON.stringify(e));
      onResult(false);
    }
  }

  // 设置页指纹解锁开关：开启前需先通过一次指纹验证，验证通过才保存开启
  async onFingerprintToggleChange(isOn: boolean): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context) {
      return;
    }
    hapticTick();
    if (!isOn) {
      this.fingerprintUnlockEnabled = false;
      await saveFingerprintUnlockEnabled(context, false);
      this.getUIContext().getPromptAction().showToast({ message: '已关闭指纹解锁', duration: 1500 });
      return;
    }
    if (!this.privacyLockEnabled) {
      return;
    }
    if (this.fingerprintToggleBusy) {
      return;
    }
    if (!this.checkFingerprintAvailable()) {
      this.fingerprintUnlockEnabled = false;
      this.getUIContext().getPromptAction().showToast({ message: '设备未录入指纹，请先在系统设置中录入', duration: 2000 });
      return;
    }
    this.fingerprintToggleBusy = true;
    this.fingerprintUnlockEnabled = true;
    this.startFingerprintAuth('验证指纹以开启指纹解锁', async (ok: boolean): Promise<void> => {
      this.fingerprintToggleBusy = false;
      if (ok) {
        await saveFingerprintUnlockEnabled(context, true);
        this.fingerprintUnlockEnabled = true;
        this.getUIContext().getPromptAction().showToast({ message: '指纹解锁已开启', duration: 1500 });
      } else {
        this.fingerprintUnlockEnabled = false;
        this.getUIContext().getPromptAction().showToast({ message: '指纹验证未通过，未开启指纹解锁', duration: 2000 });
      }
    });
  }

  onLockKeyPress(key: string) {
    if (this.lockoutRemainSec > 0) {
      return;
    }
    if (this.lockInput.length >= 6) {
      return;
    }
    this.lockInput += key;
    if (this.lockInput.length === 6) {
      this.tryPrivacyUnlock();
    }
  }

  onLockKeyDelete() {
    if (this.lockoutRemainSec > 0) {
      return;
    }
    if (this.lockInput.length > 0) {
      this.lockInput = this.lockInput.substring(0, this.lockInput.length - 1);
    }
  }

  performUnlockSuccess() {
    // 解锁成功后清除重锁信号：指纹弹窗等临时系统界面可能残留过期的后台切换信号，
    // 不清除会导致解锁后进入子页面再返回时被误要求重新输入密码
    AppStorage.setOrCreate('privacy_should_relock', false);
    this.lockErrorText = '';
    this.privacyLockFailedCount = 0;
    this.lockUnlockSuccess = true;
    setTimeout(() => {
      animateTo({ curve: AnimationConfig.SPRING_SOFT }, () => {
        this.isPrivacyLocked = false;
      });
      setTimeout(() => {
        this.lockUnlockSuccess = false;
        this.lockInput = '';
        this.lockBackupInput = '';
      }, 400);
    }, 320);
  }

  async tryPrivacyUnlock(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context) {
      return;
    }
    const ok = await verifyPin(context, this.lockInput);
    if (ok) {
      this.performUnlockSuccess();
    } else {
      this.privacyLockFailedCount++;
      const left = 5 - this.privacyLockFailedCount;
      this.lockInput = '';
      if (left <= 0) {
        this.startPrivacyLockout(30);
      } else {
        this.lockErrorText = `密码错误，还可尝试 ${left} 次`;
        this.lockDotsError = true;
        this.shakeLock();
        setTimeout(() => {
          this.lockDotsError = false;
        }, 600);
      }
    }
  }

  // 忘记密码：有备用密码则切换到备用密码解锁，否则走重置流程
  async onForgotPinClick(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (context && await isBackupSet(context)) {
      this.lockBackupMode = true;
      this.lockBackupInput = '';
      this.lockBackupErrorText = '';
      return;
    }
    this.clearAllDataAndResetLock();
  }

  async tryBackupUnlock(): Promise<void> {
    if (this.lockoutRemainSec > 0) {
      return;
    }
    const pwd = this.lockBackupInput.trim();
    if (pwd.length === 0) {
      this.lockBackupErrorText = '请输入备用密码';
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context) {
      return;
    }
    const ok = await verifyBackupPassword(context, pwd);
    if (ok) {
      this.lockBackupMode = false;
      this.performUnlockSuccess();
      this.getUIContext().getPromptAction().showToast({ message: '已通过备用密码解锁', duration: 1500 });
    } else {
      this.privacyLockFailedCount++;
      const left = 5 - this.privacyLockFailedCount;
      this.lockBackupInput = '';
      if (left <= 0) {
        this.lockBackupErrorText = '';
        this.startPrivacyLockout(30);
      } else {
        this.lockBackupErrorText = `备用密码错误，还可尝试 ${left} 次`;
      }
    }
  }

  shakeLock() {
    animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
      this.lockShakeX = -14;
    });
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.lockShakeX = 14;
      });
    }, 70);
    setTimeout(() => {
      animateTo({ duration: 70, curve: Curve.EaseInOut }, () => {
        this.lockShakeX = -8;
      });
    }, 140);
    setTimeout(() => {
      animateTo({ duration: 90, curve: Curve.EaseInOut }, () => {
        this.lockShakeX = 0;
      });
    }, 210);
  }

  startPrivacyLockout(seconds: number) {
    this.lockoutRemainSec = seconds;
    this.lockInput = '';
    this.lockErrorText = '';
    this.privacyLockFailedCount = 0;
    if (this.lockoutTimer >= 0) {
      clearInterval(this.lockoutTimer);
    }
    this.lockoutTimer = setInterval(() => {
      this.lockoutRemainSec--;
      if (this.lockoutRemainSec <= 0) {
        this.lockoutRemainSec = 0;
        if (this.lockoutTimer >= 0) {
          clearInterval(this.lockoutTimer);
          this.lockoutTimer = -1;
        }
      }
    }, 1000);
  }

  // 密码与备用密码均忘记：清除应用内全部数据并关闭隐私锁
  async clearAllDataAndResetLock(): Promise<void> {
    const result = await this.getUIContext().getPromptAction().showDialog({
      title: '清除数据',
      message: '密码与备用密码均无法找回。为关闭隐私锁，将清除应用内所有数据（账单、账本、预算、资产、标签等），清除后无法恢复。确定清除吗？',
      buttons: [
        { text: '取消', color: $r('app.color.text_secondary') },
        { text: '清除数据', color: $r('app.color.expense_red') }
      ]
    });
    if (result.index !== 1) {
      return;
    }
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (context) {
        const prefs = await dataPreferences.getPreferences(context, 'bill_data');
        await prefs.clear();
        await prefs.flush();
        clearAllBillPhotos(context);
      }
      // 清空持久化存储与内存中的账单/账本等数据
      this.bills = [];
      this.ledgers = [];
      this.updateLedgerBills();
      this.recurringBills = [];
      this.currentLedgerId = DEFAULT_LEDGER_ID;
      this.budget = 0;
      this.hasBudget = false;
      this.campus = emptyBudget();
      this.reminderCredits = [];
      this.planAccounts = [];
      this.planReadVersion++;
      this.planView = 'cash';
      this.refreshPlanStats();
      this.userXp = 0;
      // 关闭隐私锁并复位锁屏状态
      this.privacyLockEnabled = false;
      this.isPrivacyLocked = false;
      this.fingerprintUnlockEnabled = false;
      this.fingerprintAvailable = false;
      this.huaweiAccount = undefined;
      this.lockBackupMode = false;
      this.lockBackupInput = '';
      this.lockBackupErrorText = '';
      this.lockHintText = '';
      this.lockInput = '';
      this.lockErrorText = '';
      this.privacyLockFailedCount = 0;
      // 重建默认账本并刷新各页汇总
      await this.initLedgerData();
      await this.loadLedgerState();
      await this.loadUserProgress();
      await this.loadTotalAsset();
      this.updateLedgerBills();
      this.refreshWidgetCards();
      this.getUIContext().getPromptAction().showToast({ message: '数据已清除，隐私锁已关闭', duration: 1500 });
    } catch (e) {
      console.error('清除数据失败: ' + JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: '清除失败', duration: 1500 });
    }
  }

  async handlePinSaved(pin: string, backup: string, hint: string): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      await savePin(context, pin);
      await saveBackupPassword(context, backup);
      await saveLockHint(context, hint);
      this.privacyLockEnabled = true;
      this.lockHintText = hint;
      this.getUIContext().getPromptAction().showToast({ message: '隐私锁已开启', duration: 1500 });
    } catch (e) {
      console.error('保存隐私锁密码失败: ' + JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: '设置失败', duration: 1500 });
    }
  }

  async onPrivacyLockRowClick(): Promise<void> {
    if (!this.privacyLockEnabled) {
      this.pinSetupDialogController.open();
      return;
    }
    const result = await this.getUIContext().getPromptAction().showDialog({
      title: '隐私锁',
      message: '隐私锁已开启，可选择修改密码或关闭。',
      buttons: [
        { text: '修改密码', color: this.brandMain },
        { text: '关闭', color: $r('app.color.expense_red') },
        { text: '取消', color: $r('app.color.text_secondary') }
      ]
    });
    if (result.index === 0) {
      // 修改密码前需先验证原密码
      this.pinVerifyForModifyController.open();
    } else if (result.index === 1) {
      // 关闭前需先验证密码
      this.pinVerifyDialogController.open();
    }
  }

  // ---------- 华为账号登录（仅本地标识 + 头像昵称展示，无后端） ----------
  // 用户卡片头像文字：已登录取昵称首字，未登录显示默认"乌"
  getAvatarChar(): string {
    if (this.huaweiAccount && this.huaweiAccount.nickname.length > 0) {
      return this.huaweiAccount.nickname.substring(0, 1);
    }
    return '乌';
  }

  async onHuaweiAccountRowClick(): Promise<void> {
    if (!this.huaweiAccount) {
      await this.startHuaweiLogin();
      return;
    }
    const displayName = this.huaweiAccount.nickname.length > 0 ? this.huaweiAccount.nickname : '已登录';
    const result = await this.getUIContext().getPromptAction().showDialog({
      title: '华为账号',
      message: `当前登录：${displayName}`,
      buttons: [
        { text: '退出登录', color: $r('app.color.expense_red') },
        { text: '取消', color: $r('app.color.text_secondary') }
      ]
    });
    if (result.index === 0) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (context) {
        await clearHuaweiAccountInfo(context);
      }
      this.huaweiAccount = undefined;
      this.getUIContext().getPromptAction().showToast({ message: '已退出华为账号', duration: 1500 });
    }
  }

  async startHuaweiLogin(): Promise<void> {
    const authRequest = new authentication.HuaweiIDProvider().createAuthorizationWithHuaweiIDRequest();
    // openid 用于获取用户标识，profile 用于获取头像昵称（该场景无需申请账号权限）
    authRequest.scopes = ['openid', 'profile'];
    authRequest.forceAuthorization = true;
    // state 一致性比对，防跨站攻击
    authRequest.state = util.generateRandomUUID();
    try {
      const controller = new authentication.AuthenticationController(this.getUIContext().getHostContext());
      const data = await controller.executeRequest(authRequest);
      const resp = data as authentication.AuthorizationWithHuaweiIDResponse;
      const respState = resp.state ?? '';
      if (respState !== authRequest.state) {
        this.getUIContext().getPromptAction().showToast({ message: '登录异常，请重试', duration: 1500 });
        return;
      }
      const credential = resp.data;
      const info = new HuaweiAccountInfo();
      info.openId = credential?.openID ?? '';
      info.unionId = credential?.unionID ?? '';
      info.nickname = credential?.nickName ?? '';
      info.avatarUri = credential?.avatarUri ?? '';
      if (info.openId.length === 0) {
        this.getUIContext().getPromptAction().showToast({ message: '登录失败，未获取到账号标识', duration: 1500 });
        return;
      }
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (context) {
        await saveHuaweiAccountInfo(context, info);
      }
      this.huaweiAccount = info;
      this.getUIContext().getPromptAction().showToast({ message: '华为账号登录成功', duration: 1500 });
    } catch (e) {
      const err = e as BusinessError;
      console.error('华为账号登录失败: ' + JSON.stringify(err));
      if (err.code === 1001502001) {
        this.getUIContext().getPromptAction().showToast({ message: '未登录华为账号，请先在系统设置中登录华为账号后重试', duration: 2000 });
      } else if (err.code === 1001502005) {
        this.getUIContext().getPromptAction().showToast({ message: '网络异常，请检查网络后重试', duration: 2000 });
      } else if (err.code === 1001502012) {
        // 用户取消授权，无需提示
      } else {
        this.getUIContext().getPromptAction().showToast({ message: '登录失败，请稍后重试', duration: 1500 });
      }
    }
  }

  aboutToDisappear() {
    if (this.lockoutTimer >= 0) {
      clearInterval(this.lockoutTimer);
      this.lockoutTimer = -1;
    }
    // 释放摇一摇的加速度传感器订阅
    this.cancelTabClick();
    this.pageVisible = false;
    this.stopDayClock();
    this.stopShakeListener();
    // 释放统计页入场动画的 animator，避免回调持有组件导致内存泄漏
    this.stopStatReveal();
  }

  // 桌面卡片数据有变时刷新所有已添加的卡片
  refreshWidgetCards() {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (context) {
      updateAllWidgetCards(context, this.bills);
    }
  }

  // ---------- 账单主键 ----------
  // 账单 id 必须全局唯一：删除、批量删除、退款抵扣都靠 id 精确定位某一笔。
  // 原先直接用 Date.now()，同一毫秒内连续记账会重号，删一笔会连带删掉同号的另一笔；
  // 而回收站恢复是原样把旧账单 push 回去，旧号一旦被新账单占用又会冲突。
  // 这里改成「严格递增水位」：新号永远大于历史上任何一个已用过的 id。
  refreshBillIdWatermark(): void {
    let maxId: number = 0;
    for (const bill of this.bills) {
      if (bill.id > maxId) {
        maxId = bill.id;
      }
    }
    if (maxId > this.billIdWatermark) {
      this.billIdWatermark = maxId;
    }
  }

  nextBillId(): number {
    const next: number = Math.max(this.billIdWatermark, Date.now()) + 1;
    this.billIdWatermark = next;
    return next;
  }

  // 从 Preferences 加载账单数据
  async loadBillsFromPreferences() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        console.error('❌ context 为空，无法加载账单');
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('bills_key', '') as string;
      if (data.length > 0) {
        const parsed = JSON.parse(data) as BillItem[];
        if (!Array.isArray(parsed)) throw new Error('账单格式无效');
        if (parsed.some((b: BillItem) => b.txnType === TXN_LEND && b.splitId === undefined &&
          b.name?.startsWith('AA·')) && prefs.getSync('bills_key', '') === data) {
          try {
            const records = JSON.parse(prefs.getSync(SPLIT_KEY, '[]') as string) as SplitRecord[];
            if (linkLegacySplits(parsed, records)) {
              await commitStrings(prefs, [
                { key: SPLIT_KEY, value: JSON.stringify(records) },
                { key: 'bills_key', value: JSON.stringify(parsed) }
              ]);
            }
          } catch (e) {
            console.error('旧分账关联未保存', e);
          }
        }
        this.bills = parsed;
        console.info('✅ 从 Preferences 加载了 ' + parsed.length + ' 条账单');
      } else {
        console.info('📭 Preferences 中没有账单数据');
      }
      this.refreshBillIdWatermark();
      this.refreshWidgetCards();
    } catch (e) {
      console.error('❌ 从 Preferences 加载失败: ' + JSON.stringify(e));
    }
  }

  // 保存账单数据到 Preferences
  async saveBillsToPreferences(): Promise<boolean> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        console.error('❌ context 为空，无法保存账单');
        return false;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      prefs.putSync('bills_key', JSON.stringify(this.bills));
      await prefs.flush();
      this.refreshWidgetCards();
      console.info('✅ 账单已保存到 Preferences，共 ' + this.bills.length + ' 条');
      return true;
    } catch (e) {
      console.error('❌ 保存到 Preferences 失败: ' + JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: '账单保存失败，请检查存储空间', duration: 2000 });
      return false;
    }
  }

  // ---------- 周期账单：加载规则 ----------
  async loadRecurringBills(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('recurring_bills', '[]') as string;
      this.recurringBills = JSON.parse(data) as RecurringBill[];
    } catch (e) {
      console.error('加载周期账单规则失败: ' + JSON.stringify(e));
    }
  }

  // 重新加载周期账单规则并补生成：必须串行 awaited，
  // 否则刚改完规则立刻返回首页时，生成的还是旧规则下的账单
  private async reloadRecurringBills(): Promise<void> {
    await this.loadRecurringBills();
    await this.generateRecurringBills();
  }

  // ---------- 周期账单：幂等生成引擎 ----------
  async generateRecurringBills(): Promise<void> {
    // 防重入：aboutToAppear 与 onPageShow 可能在短时间内各触发一次，
    // 两次调用会各自基于同一份账单快照判断"还未生成"，从而插入重复账单
    if (this.recurringGenerating) {
      return;
    }
    this.recurringGenerating = true;
    try {
      const today = new Date();
      // 记录本次扫描所属日期，供 onPageShow 判断是否需要再次兜底补算
      this.lastRecurringCheckDay = `${today.getFullYear()}-${today.getMonth() + 1}-${today.getDate()}`;
      if (this.recurringBills.length === 0) return;
      const todayStart = new Date(today.getFullYear(), today.getMonth(), today.getDate()).getTime();

      // 已生成的周期账单键集合（幂等去重）
      const existingKeys = new Set<string>();
      this.bills.forEach((item: BillItem) => {
        if (item.recurringKey !== undefined && item.recurringKey.length > 0) {
          existingKeys.add(item.recurringKey);
        }
      });

      const newBills: BillItem[] = [];

      this.recurringBills.forEach((rule: RecurringBill) => {
        if (!rule.enabled) {
          return;
        }
        // 回填起点：max(生效日, 今天-366天)
        const earliest = todayStart - 366 * 24 * 60 * 60 * 1000;
        let cursor = rule.startDate < earliest ? earliest : rule.startDate;
        const start = new Date(cursor);
        let d = new Date(start.getFullYear(), start.getMonth(), start.getDate());
        // 起点对齐到本地零点后，若提前于规则生效日的零点则推进
        const ruleStart = new Date(rule.startDate);
        const ruleStartDay = new Date(ruleStart.getFullYear(), ruleStart.getMonth(), ruleStart.getDate()).getTime();

        while (d.getTime() <= todayStart) {
          const t = d.getTime();
          if (t >= ruleStartDay && (rule.endDate === 0 || t <= rule.endDate)) {
            let matched = false;
            if (rule.freqType === 'weekly') {
              // JS getDay(): 0=周日..6=周六 → 转为 1=周一..7=周日
              const dow = d.getDay() === 0 ? 7 : d.getDay();
              matched = dow === rule.dayOfWeek;
            } else if (rule.freqType === 'monthly') {
              const daysInMonth = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
              const target = rule.dayOfMonth > daysInMonth ? daysInMonth : rule.dayOfMonth;
              matched = d.getDate() === target;
            } else {
              const daysInMonth = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
              const target = rule.dayOfMonth > daysInMonth ? daysInMonth : rule.dayOfMonth;
              matched = (d.getMonth() + 1) === rule.monthOfYear && d.getDate() === target;
            }
            if (matched) {
              const mm = String(d.getMonth() + 1).padStart(2, '0');
              const dd = String(d.getDate()).padStart(2, '0');
              const key = `r${rule.id}_${d.getFullYear()}-${mm}-${dd}`;
              if (!existingKeys.has(key)) {
                existingKeys.add(key);
                newBills.push({
                  id: this.nextBillId(),
                  name: rule.name,
                  amount: rule.amount,
                  type: rule.type,
                  date: t,
                  category: rule.category,
                  source: rule.source,
                  ledgerId: rule.ledgerId,
                  recurringKey: key
                });
              }
            }
          }
          d.setDate(d.getDate() + 1);
        }
      });

      if (newBills.length > 0) await this.saveBillChange([], newBills);
    } catch (e) {
      console.error('生成周期账单失败: ' + JSON.stringify(e));
    } finally {
      this.recurringGenerating = false;
    }
  }

  // ---------- 多账本：数据初始化 ----------
  async initLedgerData(): Promise<void> {
    await this.loadBillsFromPreferences();
    await this.loadRecurringBills();
    await this.generateRecurringBills();
    await this.ensureLedgerMigration();
    await this.loadLedgerState();
    this.updateLedgerBills();
    await this.loadBudget();
  }

  // 账本数据迁移（幂等）：初始化默认账本 / 旧账单补 ledgerId / 旧预算键加前缀
  async ensureLedgerMigration(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');

      // 1. 账本列表初始化：确保存在默认账本
      const ledgersData = await prefs.get('ledgers_key', '') as string;
      let ledgers: LedgerItem[] = [];
      if (ledgersData) {
        ledgers = JSON.parse(ledgersData) as LedgerItem[];
      }
      const hasDefault = ledgers.some((item: LedgerItem) => item.isDefault);
      if (!hasDefault) {
        const defaultLedger: LedgerItem = {
          id: DEFAULT_LEDGER_ID,
          name: '默认账本',
          icon: 'book',
          color: '#45B7D1',
          categories: [...CATEGORIES],
          createdAt: Date.now(),
          isDefault: true
        };
        ledgers = [defaultLedger, ...ledgers];
        await prefs.put('ledgers_key', JSON.stringify(ledgers));
      }

      // 2. 旧账单补 ledgerId
      let billsChanged = false;
      this.bills.forEach((item: BillItem) => {
        if (item.ledgerId === undefined) {
          item.ledgerId = DEFAULT_LEDGER_ID;
          billsChanged = true;
        }
      });
      if (billsChanged) {
        await prefs.put('bills_key', JSON.stringify(this.bills));
      }

      // 3. 旧预算键迁移：'YYYY-MM' -> '1:YYYY-MM'
      const budgetData = await prefs.get('budget', '') as string;
      if (budgetData) {
        const parsed = JSON.parse(budgetData) as Record<string, number>;
        const migrated: Record<string, number> = {};
        let changed = false;
        Object.keys(parsed).forEach((key: string) => {
          if (key.indexOf(':') === -1) {
            changed = true;
            migrated[`${DEFAULT_LEDGER_ID}:${key}`] = parsed[key];
          } else {
            migrated[key] = parsed[key];
          }
        });
        if (changed) {
          await prefs.put('budget', JSON.stringify(migrated));
        }
      }
      await prefs.flush();
    } catch (e) {
      console.error('账本数据迁移失败: ' + JSON.stringify(e));
    }
  }

  // 加载账本列表与当前选中账本
  async loadLedgerState(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const ledgersData = await prefs.get('ledgers_key', '[]') as string;
      const parsed = JSON.parse(ledgersData) as LedgerItem[];
      if (parsed.length > 0) {
        this.ledgers = parsed;
      }
      const currentIdStr = await prefs.get('current_ledger_id', '') as string;
      let targetId: number = DEFAULT_LEDGER_ID;
      if (currentIdStr) {
        const id = Number(currentIdStr);
        if (!isNaN(id) && this.ledgers.some((item: LedgerItem) => item.id === id)) {
          targetId = id;
        }
      }
      if (!this.ledgers.some((item: LedgerItem) => item.id === targetId)) {
        targetId = DEFAULT_LEDGER_ID;
      }
      this.currentLedgerId = targetId;
    } catch (e) {
      console.error('加载账本状态失败: ' + JSON.stringify(e));
    }
  }

  async saveCurrentLedgerId(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('current_ledger_id', this.currentLedgerId.toString());
      await prefs.flush();
      this.refreshWidgetCards();
    } catch (e) {
      console.error('保存当前账本失败: ' + JSON.stringify(e));
    }
  }

  getCurrentLedger(): LedgerItem {
    const found = this.ledgers.find((item: LedgerItem) => item.id === this.currentLedgerId);
    if (found !== undefined) {
      return found;
    }
    const fallback: LedgerItem = {
      id: DEFAULT_LEDGER_ID,
      name: '默认账本',
      icon: 'book',
      color: '#45B7D1',
      categories: [...CATEGORIES],
      createdAt: 0,
      isDefault: true
    };
    return fallback;
  }

  getCurrentLedgerCategories(): string[] {
    const ledger = this.getCurrentLedger();
    if (ledger.categories.length > 0) {
      return ledger.categories;
    }
    return [...CATEGORIES];
  }

  getLedgerCategoriesById(id: number): string[] {
    const found = this.ledgers.find((item: LedgerItem) => item.id === id);
    if (found !== undefined && found.categories.length > 0) {
      return found.categories;
    }
    return [...CATEGORIES];
  }

  getLedgerNameById(id: number | undefined): string {
    const lid = id ?? DEFAULT_LEDGER_ID;
    const found = this.ledgers.find((item: LedgerItem) => item.id === lid);
    if (found !== undefined) {
      return found.name;
    }
    return '默认账本';
  }

  // 重算当前账本的账单集合
  updateLedgerBills(): void {
    this.calendarCache.clear();
    this.homeWindow = undefined;
    this.viewWindow = undefined;
    this.filteredWindow = undefined;
    this.ledgerTags = undefined;
    const pending = pendingTotals(this.bills, false);
    this.pendingIn = pending.receivable;
    this.pendingOut = pending.payable;
    this.ledgerBills = this.bills.filter((item: BillItem) =>
      (item.ledgerId ?? DEFAULT_LEDGER_ID) === this.currentLedgerId);
    this.refreshPlanStats();
    this.refreshStatCharts();
  }

  onBillsChanged(): void {
    this.updateLedgerBills();
    this.computeReminderItems();
  }

  // ---------- 应用内提醒中心 ----------
  // 已删除/已读记录的保留期：30天内同一条不重复出现（下月/下一个还款日为新提醒，会正常出现）
  static readonly REMINDER_DISMISS_MS: number = 30 * 24 * 60 * 60 * 1000;

  // 加载提醒所需的预算/信用账户/存钱目标数据并重算提醒
  async loadReminderData(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const budgetRaw = await prefs.get('budget', '') as string;
      this.reminderBudgetMap = budgetRaw.length > 0 ? JSON.parse(budgetRaw) as Record<string, number> : {};
      const creditRaw = await prefs.get('credit_accounts', '[]') as string;
      this.reminderCredits = JSON.parse(creditRaw) as ReminderCreditAccount[];
      const goalRaw = await prefs.get('saving_goals', '[]') as string;
      const parsedGoals = JSON.parse(goalRaw) as ReminderSavingGoal[];
      // 旧数据无 deadline / 挑战字段，解析时补默认值
      this.reminderGoals = parsedGoals.map((g: ReminderSavingGoal): ReminderSavingGoal => {
        return {
          id: g.id,
          name: g.name,
          target: g.target,
          saved: g.saved,
          deadline: g.deadline ? g.deadline : 0,
          challengeType: g.challengeType ? g.challengeType : undefined,
          challengeStart: g.challengeStart ? g.challengeStart : undefined,
          remindChallenge: g.remindChallenge ? g.remindChallenge : undefined
        };
      });
      // 加载已删除/已读记录并清理过期条目
      const nowMs = Date.now();
      const dismissedRaw = await prefs.get('dismissed_reminders', '{}') as string;
      let dismissed: Record<string, number> = {};
      if (dismissedRaw.length > 0) {
        dismissed = JSON.parse(dismissedRaw) as Record<string, number>;
      }
      const readRaw = await prefs.get('read_reminders', '{}') as string;
      let readMap: Record<string, number> = {};
      if (readRaw.length > 0) {
        readMap = JSON.parse(readRaw) as Record<string, number>;
      }
      const cleanedDismissed: Record<string, number> = {};
      let dismissedChanged = false;
      const dismissedKeys = Object.keys(dismissed);
      for (const k of dismissedKeys) {
        const exp = dismissed[k];
        if (exp !== undefined && exp > nowMs) {
          cleanedDismissed[k] = exp;
        } else {
          dismissedChanged = true;
        }
      }
      const cleanedRead: Record<string, number> = {};
      let readChanged = false;
      const readKeys = Object.keys(readMap);
      for (const k of readKeys) {
        const exp = readMap[k];
        if (exp !== undefined && exp > nowMs) {
          cleanedRead[k] = exp;
        } else {
          readChanged = true;
        }
      }
      this.reminderDismissed = cleanedDismissed;
      this.reminderReadMap = cleanedRead;
      if (dismissedChanged || readChanged) {
        await prefs.put('dismissed_reminders', JSON.stringify(cleanedDismissed));
        await prefs.put('read_reminders', JSON.stringify(cleanedRead));
        await prefs.flush();
      }
    } catch (e) {
      console.error('加载提醒数据失败: ' + JSON.stringify(e));
    }
    this.computeReminderItems();
  }

  // 从当前账单汇总本月各账本支出、近3个月结余，生成提醒列表
  computeReminderItems(): void {
    const now = new Date();
    const monthExpense: Record<string, number> = {};
    let income3 = 0;
    let expense3 = 0;
    for (let i = 0; i < 3; i++) {
      const m = new Date(now.getFullYear(), now.getMonth() - i, 1);
      for (const b of this.bills) {
        const d = new Date(b.date);
        if (d.getFullYear() !== m.getFullYear() || d.getMonth() !== m.getMonth()) {
          continue;
        }
        if (countsAsExpense(b.type, b.txnType)) {
          const lid = (b.ledgerId ?? DEFAULT_LEDGER_ID).toString();
          if (i === 0) {
            const cur = monthExpense[lid];
            monthExpense[lid] = (cur !== undefined ? cur : 0) + b.amount;
          }
          expense3 += b.amount;
        } else if (countsAsIncome(b.type, b.txnType)) {
          income3 += b.amount;
        }
      }
    }
    const input: ReminderInput = {
      monthExpenseByLedger: monthExpense,
      ledgerNames: this.getReminderLedgerNames(),
      budgetMap: this.reminderBudgetMap,
      defaultLedgerId: DEFAULT_LEDGER_ID,
      creditAccounts: this.reminderCredits,
      savingGoals: this.reminderGoals,
      recentMonthlyBalance: (income3 - expense3) / 3,
      dismissedKeys: this.reminderDismissed,
      readKeys: this.reminderReadMap,
      now: now
    };
    this.reminderItems = buildReminders(input);
    this.updateUnreadReminderCount();
  }

  // 未读数：已读的提醒不再计入铃铛角标；新增未读时铃铛摆动 + 角标弹跳
  updateUnreadReminderCount(): void {
    let n = 0;
    for (const r of this.reminderItems) {
      if (r.read !== true) {
        n++;
      }
    }
    if (n > this.unreadCount) {
      this.playBellSwing();
      this.bounceBadge();
    }
    this.unreadCount = n;
  }

  // 铃铛摆动：左右衰减摇摆后回正（旋转轴在顶部，模拟真实铃铛）
  playBellSwing(): void {
    animateTo({ duration: 130, curve: Curve.EaseInOut }, () => { this.bellRotate = -16; });
    setTimeout(() => {
      animateTo({ duration: 130, curve: Curve.EaseInOut }, () => { this.bellRotate = 15; });
    }, 140);
    setTimeout(() => {
      animateTo({ duration: 130, curve: Curve.EaseInOut }, () => { this.bellRotate = -8; });
    }, 280);
    setTimeout(() => {
      animateTo({ duration: 260, curve: AnimationConfig.SPRING }, () => { this.bellRotate = 0; });
    }, 420);
  }

  // 角标弹跳：放大后弹簧回缩
  bounceBadge(): void {
    animateTo({ duration: 180, curve: AnimationConfig.SPRING }, () => { this.badgeScale = 1.45; });
    setTimeout(() => {
      animateTo({ duration: 300, curve: AnimationConfig.SPRING }, () => { this.badgeScale = 1; });
    }, 160);
  }

  getReminderLedgerNames(): Record<string, string> {
    const names: Record<string, string> = {};
    if (this.ledgers.length === 0) {
      names[DEFAULT_LEDGER_ID.toString()] = '默认账本';
      return names;
    }
    for (const l of this.ledgers) {
      names[l.id.toString()] = l.name;
    }
    return names;
  }

  // 打开提醒中心前先刷新数据（信用账户/存钱目标可能在财富页刚被修改）
  // 先清空并显示加载占位，待数据就绪后条目重新插入，触发逐条交错入场动画
  async openReminderCenter(): Promise<void> {
    this.reminderItems = [];
    this.reminderLoading = true;
    this.showReminderSheet = true;
    await this.loadReminderData();
    this.reminderLoading = false;
  }

  // 删除单条提醒：30天内同一条不再出现
  async dismissReminder(item: ReminderItem): Promise<void> {
    this.reminderItems = this.reminderItems.filter((r: ReminderItem): boolean => r.key !== item.key);
    this.reminderDismissed[item.key] = Date.now() + Index.REMINDER_DISMISS_MS;
    this.updateUnreadReminderCount();
    hapticTick();
    await this.persistReminderDismissed();
  }

  // 清空全部提醒
  async clearAllReminders(): Promise<void> {
    const nowMs = Date.now();
    for (const item of this.reminderItems) {
      this.reminderDismissed[item.key] = nowMs + Index.REMINDER_DISMISS_MS;
    }
    this.reminderItems = [];
    this.updateUnreadReminderCount();
    hapticTick();
    await this.persistReminderDismissed();
  }

  // 左滑/点击操作区标记为已读（已读后铃铛角标不再计入该条）
  markReminderRead(item: ReminderItem): void {
    if (item.read === true) {
      return;
    }
    this.reminderReadMap[item.key] = Date.now() + Index.REMINDER_DISMISS_MS;
    this.reminderItems = this.reminderItems.map((r: ReminderItem): ReminderItem => {
      if (r.key === item.key) {
        return { key: r.key, kind: r.kind, title: r.title, detail: r.detail, level: r.level, read: true };
      }
      return r;
    });
    this.updateUnreadReminderCount();
    hapticTick();
    this.persistReminderRead();
  }

  async persistReminderRead(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('read_reminders', JSON.stringify(this.reminderReadMap));
      await prefs.flush();
    } catch (e) {
      console.error('保存已读提醒失败: ' + JSON.stringify(e));
    }
  }

  // 点击提醒条目：标记已读并跳转对应页面
  // 还款日 → 财富页资产模式；存钱目标 → 财富页存钱模式；预算 → 切到对应账本并打开账单页
  handleReminderTap(item: ReminderItem): void {
    if (this.reminderDestination !== null) return;
    this.markReminderRead(item);
    this.reminderDestination = item;
    this.showReminderSheet = false;
  }

  // 等原生面板实际收起再换页，避免两段动画并行或受系统动画速度影响。
  private onReminderSheetGone(): void {
    this.stopReminderPulse();
    const item = this.reminderDestination;
    this.reminderDestination = null;
    if (!item || this.isPrivacyLocked) return;
    if (item.kind === 'credit' || item.kind === 'goal') {
      this.openWallet(item.kind === 'credit' ? 'asset' : 'saving');
      return;
    }
    if (item.targetLedgerId !== undefined && item.targetLedgerId > 0) {
      this.switchLedger(item.targetLedgerId);
    }
    this.switchMainTab(2);
  }

  async persistReminderDismissed(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('dismissed_reminders', JSON.stringify(this.reminderDismissed));
      await prefs.flush();
    } catch (e) {
      console.error('保存已删除提醒失败: ' + JSON.stringify(e));
    }
  }

  @Builder
  ReminderSheetBuilder() {
    Column() {
      Text('提醒中心')
        .fontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 40, bottom: 6 })

      Text('基于还款日、预算执行与存钱目标自动生成，点击可跳转')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .margin({ bottom: 16 })

      if (this.reminderLoading) {
        // 加载占位：数据就绪后淡出，让位于逐条入场的提醒列表
        Column() {
          LoadingProgress()
            .width(30)
            .height(30)
            .color(this.brandMain)
        }
        .width('100%')
        .padding({ top: 44, bottom: 44 })
        .justifyContent(FlexAlign.Center)
        .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
      } else if (this.reminderItems.length === 0) {
        Column() {
          SymbolGlyph($r('sys.symbol.bell'))
            .fontSize(40)
            .fontColor([$r('app.color.text_secondary')])
            .margin({ bottom: 10 })
          Text('暂无提醒，收支都在掌控中')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .padding({ top: 44, bottom: 44 })
        .justifyContent(FlexAlign.Center)
        .transition(TransitionEffect.OPACITY
          .animation({ curve: AnimationConfig.SPRING_SOFT })
          .combine(TransitionEffect.scale({ x: 0.9, y: 0.9 })))
      } else {
        List({ space: 0 }) {
          ForEach(this.reminderItems, (item: ReminderItem, index: number) => {
            ListItem() {
              this.ReminderRow(item)
            }
            .transition(TransitionEffect.asymmetric(
              // 入场：上滑淡入，按序号交错
              TransitionEffect.OPACITY
                .animation({ delay: staggerDelay(index, 55), curve: AnimationConfig.SPRING_SOFT })
                .combine(TransitionEffect.translate({ y: 18 })),
              // 退场（删除/清空）：右滑淡出
              TransitionEffect.OPACITY
                .animation({ duration: 220, curve: Curve.EaseIn })
                .combine(TransitionEffect.translate({ x: 90 }))
            ))
            .swipeAction({
              // 左滑仅展开「已读」按钮，不自动标记；点击按钮后才确认已读
              end: {
                builder: () => { this.ReminderReadSwipeAction(item); }
              }
            })
          }, (item: ReminderItem) => item.key + (item.read === true ? '_r' : '_u'))
        }
        .scrollBar(BarState.Off)
        .width('100%')

        // 操作按钮放底部，避开半模态弹窗右上角的关闭按钮；颜色跟随自定义品牌主题
        Row() {
          Text('点击跳转 · 左滑后点击「已读」确认')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
          Blank()
          Text('清空全部')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.brandMain)
            .padding({ top: 6, bottom: 6, left: 10, right: 10 })
            .onClick(() => { this.clearAllReminders(); })
        }
        .width('100%')
        .margin({ top: 4 })
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, bottom: 30 })
  }

  // 左滑露出的“已读”操作区：仅展示不自动触发，点击按钮确认已读
  @Builder
  ReminderReadSwipeAction(item: ReminderItem) {
    if (item.read !== true) {
      Row() {
        Text('已读')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_white'))
      }
      .width(72)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.brandMain)
      .borderRadius(14)
      .onClick(() => { this.markReminderRead(item); })
    }
  }

  @Builder
  ReminderRow(item: ReminderItem) {
    Row() {
      // 未读：红色圆点呼吸放大突出待处理；已读：灰色圆点静止
      Circle({ width: 8, height: 8 })
        .fill(item.read === true ? $r('app.color.border_color') : $r('app.color.expense_red'))
        .scale({
          x: item.read === true ? 1 : this.reminderDotPulse,
          y: item.read === true ? 1 : this.reminderDotPulse
        })
        .margin({ right: 10 })
      Column() {
        Text(item.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(item.detail)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text(item.kind === 'credit' ? '还款日' : (item.kind === 'budget' ? '预算' : '存钱'))
        .fontSize(11)
        .fontColor($r('app.color.text_secondary'))
        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
        .backgroundColor($r('app.color.category_btn_bg'))
        .borderRadius(10)

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(12)
        .fontColor([$r('app.color.border_color')])
        .margin({ left: 4 })

      SymbolGlyph($r('sys.symbol.xmark'))
        .fontSize(13)
        .fontColor([$r('app.color.text_secondary')])
        .padding(8)
        .margin({ right: -8 })
        .accessibilityText('忽略此提醒')
        .onClick(() => { this.dismissReminder(item); })
    }
    .width('100%')
    .padding(14)
    .borderRadius(14)
    .backgroundColor($r('app.color.card_bg'))
    .margin({ bottom: 10 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.handleReminderTap(item); })
  }

  switchLedger(id: number): void {
    if (id === this.currentLedgerId) {
      return;
    }
    animateTo({ curve: AnimationConfig.SPRING_SOFT }, () => {
      this.currentLedgerId = id;
    });
    hapticTick();
    this.saveCurrentLedgerId();
    this.billFilterTag = '';
    if (this.billFilterCategories.length > 0) {
      const cats: string[] = this.getCurrentLedgerCategories();
      this.billFilterCategories = this.billFilterCategories.filter((c: string): boolean => cats.indexOf(c) !== -1);
    }
    this.updateLedgerBills();
    this.loadBudget();
    this.refreshKey++;
  }

  openLedgerSwitchDialog() {
    // 使用原生半模态弹层（底部上滑动画）
    this.showLedgerSheet = true;
  }

  // 加载预算
  private loadedBudgetKey: string = '';

  async loadBudget() {
    const target = this.budgetKey();
    if (target !== this.loadedBudgetKey) {
      this.loadedBudgetKey = target;
      this.hasBudget = false;
      this.budget = 0;
    }
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        console.error('❌ context 为空，无法加载预算');
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('budget', '') as string;
      if (target !== this.budgetKey()) return;
      if (data) {
        const parsed = JSON.parse(data) as Record<string, number>;
        const ym = `${this.currentYear}-${String(this.currentMonth).padStart(2, '0')}`;
        const key = `${this.currentLedgerId}:${ym}`;
        const legacyKey = `${ym}`;
        let value: number | undefined = parsed[key];
        if (value === undefined && this.currentLedgerId === DEFAULT_LEDGER_ID) {
          value = parsed[legacyKey];
        }
        if (value !== undefined && value > 0) {
          this.budget = value;
          this.hasBudget = true;
        } else {
          this.budget = 0;
          this.hasBudget = false;
        }
      } else {
        this.budget = 0;
        this.hasBudget = false;
      }
    } catch (e) {
      if (target !== this.budgetKey()) return;
      console.error('加载预算失败: ' + JSON.stringify(e));
      this.budget = 0;
      this.hasBudget = false;
    }
  }

  private loadIncoming(prefs: dataPreferences.Preferences): void {
    try {
      const expected = JSON.parse(prefs.getSync(EXPECTED_KEY, '[]') as string) as ExpectedIncome[];
      const reimburse = JSON.parse(prefs.getSync(REIMBURSE_KEY, '[]') as string) as ReimburseItem[];
      let income = 0;
      let refunds = 0;
      for (const row of expected) income += Math.round(row.amount * 100);
      for (const item of reimburse) {
        if (item.status === 'pending') refunds += Math.round(item.amount * 100);
      }
      this.expectedIn = income / 100;
      this.reimburseIn = refunds / 100;
    } catch (e) {
      console.error('读取校园待办失败', e);
    }
  }

  // 加载总资产
  async loadTotalAsset() {
    try {
      await this.pendingAssets;
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('asset_categories', '[]') as string;
      const parsed = JSON.parse(data) as AssetCategory[];
      this.totalAsset = totalBalance(parsed);
      if (parsed.length !== this.planAccounts.length || parsed.some((a: AssetCategory, index: number) =>
        a.name !== this.planAccounts[index].name || a.amount !== this.planAccounts[index].amount)) {
        this.planAccounts = parsed;
        this.accountRevision++;
      }
      this.planMoneyVisible = prefs.getSync('wealth_amount_visible', true) as boolean;
      this.loadIncoming(prefs);
    } catch (e) {
      console.error('加载总资产失败', e);
      this.totalAsset = 0;
      this.planAccounts = [];
    }
  }

  // 加载成就进度（经验值 + 已解锁勋章数）
  async loadUserProgress() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      this.userXp = await loadXp(context);
      const unlocked = await loadUnlocked(context);
      this.unlockedCount = unlocked.length;
      // 等级进度条平滑填充到最新进度
      animateTo({ duration: 800, curve: Curve.EaseOut }, () => {
        this.userProgressDisplay = this.getUserLevelProgress();
      });
    } catch (e) {
      console.error('加载成就进度失败', e);
    }
  }

  // ---------- 等级展示辅助 ----------
  getUserLevel(): number {
    return getLevelInfo(this.userXp).level;
  }

  isUserMaxLevel(): boolean {
    return getLevelInfo(this.userXp).maxed;
  }

  getUserLevelProgress(): number {
    const info = getLevelInfo(this.userXp);
    if (info.maxed) {
      return 100;
    }
    const span = info.nextLevelXp - info.curLevelXp;
    if (span <= 0) {
      return 0;
    }
    return Math.min(100, Math.max(0, (info.totalXp - info.curLevelXp) / span * 100));
  }

  // 记账 +5 经验（连续记账有连击加成），并检查成就解锁（含解锁提示）
  async grantBillXpAndCheck(bill?: BillItem) {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      // 连击加成：按连续记账天数放大本笔经验
      const criteria = await buildCriteriaFromPrefs(context);
      const multiplier = getStreakMultiplier(criteria.streakDays);
      const gained = Math.round(5 * multiplier);
      await addXp(context, gained);
      // 记一笔账 = 完成今日任务
      await markDailyTask(context, 'bill');
      // 幸运存钱罐：每笔记账随机掉金币入罐
      await dropCoinsIntoPiggy(context);
      // 小鸡旅行：旅途中记账提前归来
      await boostTravel(context);
      // 每日鸡运签：推进今日签上任务
      await trackFortuneBill(context);
      // 新玩法：摇钱树浇水 / 签到打卡 / 守护战 / 无消费日结算
      if (bill) {
        const playground = await trackPlaygroundOnBill(context,
          bill.ledgerId ?? DEFAULT_LEDGER_ID, bill.amount, bill.type);
        if (playground.guardian === 'defeated') {
          this.getUIContext().getPromptAction().showToast({ message: '吞金兽被击败！去小鸡页-玩法乐园领奖吧', duration: 2500 });
        } else if (playground.treeWithered) {
          this.getUIContext().getPromptAction().showToast({ message: '摇钱树因断签枯萎了…重新种一棵吧', duration: 2500 });
        }
      }
      const fresh = await checkAndUnlock(context, criteria);
      if (fresh.length > 0) {
        const names: string[] = fresh.map((d: AchievementDef): string => d.name);
        this.getUIContext().getPromptAction().showToast({ message: `小鸡捡到新宝贝：${names.join('、')}！`, duration: 2500 });
      } else if (multiplier > 1) {
        this.getUIContext().getPromptAction().showToast({
          message: `连续记账 ${criteria.streakDays} 天，成长值 +${gained}`,
          duration: 1800
        });
      }
      this.loadUserProgress();
    } catch (e) {
      console.error('记账经验/成就检查失败', e);
    }
  }

  // ---------- 新手引导 ----------
  // 引导介绍页（GuideIntroPage）负责新手引导；设置页提供重新体验入口

  async loadUserTheme() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const theme = await prefs.get('user_theme', 'system') as string;
      this.userTheme = theme;
    } catch (e) {
      console.error('加载主题偏好失败', e);
    }
  }

  async saveUserTheme(theme: string) {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('user_theme', theme);
      await prefs.flush();
    } catch (e) {
      console.error('保存主题偏好失败', e);
    }
  }
  onColorModeChanged(): void {
    // 应用生效颜色模式变化（系统切换或 setColorMode 生效）时，同步状态栏
    this.updateSystemBarColor(this.currentColorMode);
    // 深浅切换后品牌色取值切换（浅色/深色预设），同步全局组件
    this.applyBrandThemeColors();
    // 深浅切换后重绘统计图表（Canvas 颜色按模式选取）
    if (this.currentTabIndex === 1) {
      setTimeout(() => {
        this.drawPieChart();
        this.drawTrendChart();
        this.drawYearlyTrendChart();
      }, 50);
    }
  }

  // ---------- 自定义主题颜色 ----------
  applyBrandThemeColors(): void {
    AppStorage.setOrCreate(BRAND_THEME_INDEX_KEY, this.brandThemeIndex);
    applyBrandTheme(this.brandThemeIndex,
      this.currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  switchBrandTheme(index: number): void {
    this.brandThemeIndex = index;
    this.applyBrandThemeColors();
    this.saveBrandThemeIndex();
    hapticTick();
  }

  // 资产明细页点击「资产管理」后返回主页，切换到财富 tab（wealth_mode 已由来源页设为 'asset'）
  onJumpToWealthAsset(): void {
    if (!this.jumpToWealthAsset) {
      return;
    }
    this.jumpToWealthAsset = false;
    this.switchMainTab(3);
  }

  // 触感反馈开关/强度持久化
  async loadHapticEnabled(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      this.hapticEnabled = (await prefs.get('haptic_enabled', true)) as boolean;
      const intensity = (await prefs.get('haptic_intensity', 100)) as number;
      this.hapticIntensity = isNaN(intensity) ? 100 : Math.min(100, Math.max(1, intensity));
    } catch (e) {
      console.error('加载触感反馈设置失败', e);
    }
  }

  async saveHapticIntensity(value: number): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('haptic_intensity', value);
      await prefs.flush();
    } catch (e) {
      console.error('保存触感强度设置失败', e);
    }
  }

  async saveHapticEnabled(value: boolean): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('haptic_enabled', value);
      await prefs.flush();
    } catch (e) {
      console.error('保存触感反馈设置失败', e);
    }
  }

  // ---------- 字号调节（适老模式） ----------
  // 应用全局字体缩放：ApplicationContext.setFontSizeScale 缩放所有 fp 字号，仅主线程可调
  applyFontScale(value: number): void {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (context) {
        context.getApplicationContext().setFontSizeScale(value);
      }
    } catch (e) {
      console.error('应用字号缩放失败', e);
    }
  }

  async loadFontScale(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const saved = await prefs.get('font_scale', 1.0) as number;
      this.fontScaleValue = isNaN(saved) ? 1.0 : saved;
      this.applyFontScale(this.fontScaleValue);
    } catch (e) {
      console.error('加载字号设置失败', e);
    }
  }

  async saveFontScale(value: number): Promise<void> {
    this.fontScaleValue = value;
    this.applyFontScale(value);
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('font_scale', value);
      await prefs.flush();
    } catch (e) {
      console.error('保存字号设置失败', e);
    }
  }

  // 选中状态立即同步，连续点击不锁死，也不再把整个页面淡出。
  switchFontScale(value: number): void {
    if (this.fontScaleValue === value) return;
    hapticTick();
    this.saveFontScale(value);
  }

  // ---------- 摇一摇快捷记账 ----------
  async loadShakeQuickAdd(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      this.shakeQuickAddEnabled = (await prefs.get('shake_quick_add', false)) as boolean;
    } catch (e) {
      console.error('加载摇一摇设置失败', e);
      return;
    }
    this.startShakeListener();
  }

  async saveShakeQuickAdd(enabled: boolean): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('shake_quick_add', enabled);
      await prefs.flush();
    } catch (e) {
      console.error('保存摇一摇设置失败', e);
    }
  }

  // 首次开启引导：向用户说明功能效果，确认后才真正开启
  confirmEnableShakeQuickAdd(): void {
    this.getUIContext().getPromptAction().showDialog({
      title: '开启摇一摇快捷记账',
      message: '开启后，摇一摇手机即可快速打开「记一笔」。需要设备支持加速度传感器。',
      buttons: [
        { text: '取消', color: $r('app.color.text_secondary') },
        { text: '开启', color: this.brandMain }
      ]
    }).then((result: DialogResult) => {
      if (result.index === 1) {
        this.applyShakeQuickAdd(true);
      }
    }).catch(() => {});
  }

  applyShakeQuickAdd(enabled: boolean): void {
    this.shakeQuickAddEnabled = enabled;
    this.saveShakeQuickAdd(enabled);
    if (enabled) {
      this.startShakeListener();
      hapticTick();
    } else {
      this.stopShakeListener();
    }
  }

  startShakeListener(): void {
    if (!this.shakeQuickAddEnabled) {
      return;
    }
    this.shakeHelper.start(() => {
      this.onShakeDetected();
    });
  }

  stopShakeListener(): void {
    this.shakeHelper.stop();
  }

  // 摇动触发：轻震反馈并打开记一笔（弹层已打开或隐私锁锁定时不打扰）
  onShakeDetected(): void {
    if (this.isPrivacyLocked || this.showActionSheet || this.showEditSheet || this.showDetailSheet ||
      this.showExportSheet || this.showLedgerSheet || this.ledgerMenuVisible || this.showPlanner) {
      return;
    }
    hapticTick();
    this.openAddDialog();
  }

  // ---------- 剪贴板金额识别 ----------
  // 页面显露时读取剪贴板：内容变化且包含金额时提示"去记账"，同一内容只提示一次
  async checkClipboardAmount(): Promise<void> {
    if (this.isPrivacyLocked || this.showActionSheet || this.showEditSheet || this.showDetailSheet ||
      this.showExportSheet || this.showLedgerSheet || this.ledgerMenuVisible || this.showPlanner) {
      return;
    }
    try {
      const clipData: pasteboard.PasteData = await pasteboard.getSystemPasteboard().getData();
      const text: string = clipData.getPrimaryText();
      if (text === undefined || text === null) {
        return;
      }
      const trimmed: string = text.trim();
      if (trimmed.length === 0 || trimmed.length > 200) {
        return;
      }
      if (trimmed === this.lastClipText) {
        return;
      }
      this.lastClipText = trimmed;
      const amount: number | null = extractClipAmount(trimmed);
      if (amount === null) {
        return;
      }
      this.getUIContext().getPromptAction().showDialog({
        title: '检测到金额',
        message: `剪贴板中包含金额 ¥${amount.toFixed(2)}，要去记一笔吗？`,
        buttons: [
          { text: '忽略', color: $r('app.color.text_secondary') },
          { text: '去记账', color: this.brandMain }
        ]
      }).then((result: DialogResult) => {
        if (result.index === 1) {
          this.openAddDialog(amount.toFixed(2));
        }
      }).catch(() => {});
    } catch (e) {
      console.error('读取剪贴板失败', e);
    }
  }

  async loadBrandThemeIndex(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const idx = await prefs.get('brand_theme_index', 0) as number;
      this.brandThemeIndex = Math.max(0, Math.min(BRAND_THEMES.length - 1, idx));
    } catch (e) {
      console.error('加载主题颜色失败', e);
    }
    this.applyBrandThemeColors();
  }

  async saveBrandThemeIndex(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('brand_theme_index', this.brandThemeIndex);
      await prefs.flush();
    } catch (e) {
      console.error('保存主题颜色失败', e);
    }
  }

  applyTheme(theme: string) {
    let targetMode: ConfigurationConstant.ColorMode;

    if (theme === 'system') {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      // 将 config 转为 Record<string, string> 以访问原始键值
      const config = context.config as Record<string, string> | undefined;
      const systemModeStr = config ? config['0#ohos.system.colorMode'] : '';
      targetMode = systemModeStr === 'dark'
        ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
        : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
      console.info('🌓 系统模式字符串: ' + systemModeStr + ', targetMode: ' + targetMode);
    } else if (theme === 'dark') {
      targetMode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } else { // 'light' 或默认
      targetMode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    }

    this.updateSystemBarColor(targetMode);
  }

  switchTheme(theme: string) {
    this.userTheme = theme;
    this.saveUserTheme(theme);

    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const appContext = context.getApplicationContext();

    let mode: ConfigurationConstant.ColorMode;
    if (theme === 'dark') {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } else if (theme === 'light') {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    } else {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    }
    appContext.setColorMode(mode);

    if (mode === ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
      // 跟随系统：setColorMode 异步生效，立即读 config 会拿到旧值。
      // 延迟读取生效后的模式作为兜底；主同步依赖 onColorModeChanged（由 onConfigurationUpdate 驱动）
      setTimeout(() => {
        const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const targetMode = (ctx.config && ctx.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK)
          ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
          : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
        this.updateSystemBarColor(targetMode);
        // 模式确定后按新模式重设品牌色（onColorModeChanged 也会兜底触发）
        applyBrandTheme(this.brandThemeIndex,
          targetMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      }, 200);
    } else {
      this.updateSystemBarColor(mode);
      applyBrandTheme(this.brandThemeIndex,
        mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    }
  }


  async updateSystemBarColor(mode: ConfigurationConstant.ColorMode) {
    const isDark = mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const win = await window.getLastWindow(context);
      // 窗口背景色与 bg_main 同步，避免页面未铺满的避让区露出异色底
      win.setWindowBackgroundColor(isDark ? '#101116' : '#F6F7FB');
      win.setWindowSystemBarProperties({
        statusBarContentColor: isDark ? '#FFFFFF' : '#000000',
        navigationBarContentColor: isDark ? '#FFFFFF' : '#000000'
      });
    } catch (e) {
      console.error('更新系统栏颜色失败', e);
    }
  }
  // 新增、编辑、删除和周期记账共用串行队列。每次写入只刷新一次，成功后再更新页面。
  private pendingAssets: Promise<void> = Promise.resolve();

  private saveBillChange(remove: BillItem[], add: BillItem[], recycle: boolean = false): Promise<boolean> {
    const result = this.pendingAssets.then(() => this.writeBillChange(remove, add, recycle));
    this.pendingAssets = result.then(() => {}).catch(() => {});
    return result;
  }

  private async writeBillChange(remove: BillItem[], add: BillItem[], recycle: boolean): Promise<boolean> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const ids = new Set<number>(remove.map((item: BillItem) => item.id));
      const removed = ids.size > 0 ? this.bills.filter((item: BillItem) => ids.has(item.id)) : [];
      if (ids.size > 0 && removed.length === 0) return false;
      const rest = ids.size > 0 ? this.bills.filter((item: BillItem) => !ids.has(item.id)) : this.bills;
      const next = add.concat(rest);
      const writes: StoreChange[] = [{ key: 'bills_key', value: JSON.stringify(next) }];
      const expired: RecycleBillItem[] = [];
      if (recycle) {
        const now = Date.now();
        const history = JSON.parse(prefs.getSync(RECYCLE_BIN_KEY, '[]') as string) as RecycleBillItem[];
        const bin = removed.map((bill: BillItem): RecycleBillItem => { return { bill, deletedAt: now }; });
        for (const item of history) {
          if (now - item.deletedAt < RECYCLE_RETENTION_MS) bin.push(item);
          else expired.push(item);
        }
        writes.push({ key: RECYCLE_BIN_KEY, value: JSON.stringify(bin) });
      }
      const changesCash = removed.some((b: BillItem) => !b.noBalanceEffect) || add.some((b: BillItem) => !b.noBalanceEffect);
      const accounts = JSON.parse(prefs.getSync('asset_categories', '[]') as string) as AssetCategory[];
      if (changesCash) {
        if (!accounts.length) {
          accounts.push({ name: '现金', amount: 0, initial: 0 }, { name: '微信', amount: 0, initial: 0 },
            { name: '支付宝', amount: 0, initial: 0 }, { name: '银行卡', amount: 0, initial: 0 });
        }
        for (const bill of removed) applyBalance(accounts, bill, -1);
        for (const bill of add) applyBalance(accounts, bill, 1);
        writes.push({ key: 'asset_categories', value: JSON.stringify(accounts) });
      }
      await commitStrings(prefs, writes);
      this.getUIContext().animateTo({ curve: MotionCurves.SOFT }, () => {
        this.bills = next;
        if (changesCash) {
          this.planAccounts = accounts;
          this.accountRevision++;
          this.totalAsset = totalBalance(accounts);
        }
      });
      this.refreshKey++;
      this.refreshWidgetCards();
      for (const item of expired) {
        if (item.bill.photoUris?.length) deleteBillPhotos(item.bill.photoUris);
      }
      return true;
    } catch (e) {
      console.error('账单与余额更新失败', e);
      this.getUIContext().getPromptAction().showToast({ message: '未能保存账单，请检查存储空间后重试' });
      return false;
    }
  }

  // 数据迁移：为旧账单添加 source 字段
  migrateOldBills() {
    let needUpdate = false;
    this.bills.forEach(item => {
      if (!item.source) {
        needUpdate = true;
        item.source = '现金';
      }
      if (!item.tags) {
        needUpdate = true;
        item.tags = [];
      }
    });
    if (needUpdate) {
      this.updateLedgerBills();
      this.saveBillsToPreferences();
    }
  }

  // 保存预算
  private budgetKey(): string {
    return this.currentLedgerId + ':' + this.currentYear + '-' + String(this.currentMonth).padStart(2, '0');
  }

  async saveBudget(amount: number, key: string): Promise<boolean> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const data = await prefs.get('budget', '') as string;
      const parsed: Record<string, number> = data ? JSON.parse(data) as Record<string, number> : {};
      parsed[key] = amount;
      await prefs.put('budget', JSON.stringify(parsed));
      await prefs.flush();
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '预算保存失败，请重试' });
      return false;
    }
    if (key === this.budgetKey()) {
      this.budget = amount;
      this.hasBudget = true;
    }
    this.refreshWidgetCards();
    this.loadReminderData();
    this.budgetRevision++;
    this.getUIContext().getPromptAction().showToast({ message: '支出预算已保存' });
    return true;
  }

  // ==================== 平板/折叠屏宽屏适配 ====================
  // 宽屏断点（由 EntryAbility 统一检测并写入 AppStorage）：窗口宽度 >= 840vp 时横排页签图文，内容限宽
  @StorageProp('isWideScreen') isWideScreen: boolean = false;
  @StorageProp('fitsSixActions') fitsSixActions: boolean = true;

  // 全屏沉浸式布局：状态栏避让高度（vp），由 EntryAbility 发布到 AppStorage，主内容列据此留白避让
  @StorageProp('statusBarVp') statusBarVp: number = 46;
  // 底部手势条避让高度（vp）：悬浮页签栏整体抬到手势条上方
  @StorageProp('navBarVp') navBarVp: number = 28;

  private readonly supportsLight: boolean = deviceInfo.sdkApiVersion >= 26 &&
    deviceInfo.apiAvailable('26.0.0') && uiMaterial.isImmersiveMaterialSupported();

  // 页签栏统一为底部悬浮页签（手机与平板横屏一致）：
  // 平板宽屏下 HdsTabs 会按 HdsTabsFloatingStyle 的宽度分档收成居中的胶囊，不再是左侧竖栏
  private getTabBarFloatingStyle(): HdsTabsFloatingStyle | undefined {
    if (deviceInfo.sdkApiVersion < 23) return undefined;
    return {
      // 页签栏悬浮于底部手势条上方：barBottomMargin 取手势条避让高度，
      // 小横杠不再叠在栏体上，栏体与屏幕底边留出手势条空间
      barBottomMargin: this.navBarVp,
      systemMaterialEffect: {
        materialType: hdsMaterial.MaterialType.IMMERSIVE,
        materialLevel: hdsMaterial.MaterialLevel.EXQUISITE
      }
    };
  }


  async aboutToAppear() {
    console.info('📌 aboutToAppear 开始');
    // 导航栈发布到 AppStorage：EntryAbility 隐私重锁时从全局取栈并 clear() 回主页
    AppStorage.setOrCreate('navPathStack', this.pathStack);
    // 首启引导（重构前由 EntryAbility 按引导标记直接加载引导页）：同步读 guide_intro_done，
    // 未完成则压入引导页 NavDestination，同步读避免首页内容闪现
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined) {
        const prefs = dataPreferences.getPreferencesSync(hostContext, { name: 'bill_data' });
        const introDone = prefs.getSync('guide_intro_done', false) as boolean;
        if (!introDone) {
          this.pathStack.pushPathByName('GuideIntroPage', undefined);
        }
      }
    } catch (e) {
      console.error('读取引导状态失败: ' + JSON.stringify(e));
    }
    this.loadUserProgress();
    this.initPrivacyLockState();
    this.loadHapticEnabled();
    this.loadCampusBudget();
    this.loadReminderData();
    // 字号调节（适老模式）：加载并应用保存的字体缩放比例
    this.loadFontScale();
    // 摇一摇快捷记账：加载开关（开启时自动订阅加速度传感器）
    this.loadShakeQuickAdd();

    // 账单以 Preferences（bills_key）为唯一持久化来源，启动时由 initLedgerData 全量加载。
    // 不再用 PersistentStorage 二次持久化整份账单，避免每次增删改双倍序列化落盘。
    if (!AppStorage.has('bills')) {
      AppStorage.setOrCreate<BillItem[]>('bills', []);
    }

    // ✅ 账本/账单/预算数据初始化（含旧数据迁移到默认账本）
    try {
      this.initLedgerData().then(() => {
        this.migrateOldBills();
        // 首屏数据就绪：骨架屏切换为真实列表
        this.firstLoadDone = true;
      }).catch((e: Error) => {
        this.firstLoadDone = true;
        console.error('初始化账本失败: ' + e.message);
      });
    } catch (e) {
      this.firstLoadDone = true;
      console.error('❌ initLedgerData 失败: ' + JSON.stringify(e));
    }

    try {
      this.canvasCtx = new CanvasRenderingContext2D();
      this.trendCanvasCtx = new CanvasRenderingContext2D();
      this.yearCanvasCtx = new CanvasRenderingContext2D();
    } catch (e) {
      console.error('❌ Canvas 初始化失败: ' + JSON.stringify(e));
    }

    try {
      this.monthPickerController = new CustomDialogController({
        builder: MonthPickerDialog({
          selectedDate: new Date(this.billViewYear, this.billViewMonth - 1, 1),
          onConfirm: (year: number, month: number) => {
            const delta: number = (year * 12 + month) - (this.billViewYear * 12 + this.billViewMonth);
            this.switchBillMonth(delta, year, month);
          }
        }),
        autoCancel: true,
        alignment: DialogAlignment.Center,
        customStyle: true,
        maskColor: 'rgba(0, 0, 0, 0.4)',
        openAnimation: this.dialogOpenAnimation,
        closeAnimation: this.dialogCloseAnimation
      });
    } catch (e) {
      console.error('❌ monthPickerController 初始化失败: ' + JSON.stringify(e));
    }

    try {
      console.info('📌 开始初始化 loadingDialogController');
      this.loadingDialogController = new CustomDialogController({
        builder: LoadingDialog({
          message: '正在导入账单...'
        }),
        autoCancel: false,
        alignment: DialogAlignment.Center,
        customStyle: true,
        maskColor: 'rgba(0, 0, 0, 0.5)',
        openAnimation: this.dialogOpenAnimation,
        closeAnimation: this.dialogCloseAnimation
      });
      console.info('✅ loadingDialogController 初始化成功');
    } catch (e) {
      console.error('❌ loadingDialogController 初始化失败: ' + JSON.stringify(e));
    }

    // ✅ 加载总资产
    this.loadTotalAsset();

    // ✅ 加载用户主题偏好，并通过 setColorMode 应用保存的主题，
    // 保证冷启动时 UI 颜色模式与状态栏一致
    await this.loadUserTheme();
    this.switchTheme(this.userTheme);

    // ✅ 加载记账提醒设置（开关/时间/频率）
    await this.loadReminderSettings();

    // ✅ 加载账单页视图偏好（列表/日历）
    this.loadBillViewMode();

    // ✅ 加载账单页汇总卡固定偏好
    this.loadBillSummaryPinned();

    // ✅ 加载自定义主题颜色并应用到全局
    this.loadBrandThemeIndex();
  }

  // ---------- 工具 ----------
  private homeWindow?: BillWindow;
  private viewWindow?: BillWindow;

  // 只保留两个当前窗口。账单或账本变化时由 updateLedgerBills 一起清空。
  private collectWindow(bills: BillItem[], start: number, end: number): BillWindow {
    const items: BillItem[] = [];
    let expense = 0;
    let income = 0;
    let balance = 0;
    for (const bill of bills) {
      if (!(bill.date >= start && bill.date < end)) continue;
      items.push(bill);
      if (countsAsIncome(bill.type, bill.txnType)) {
        income += bill.amount;
        balance += bill.amount;
      } else if (countsAsExpense(bill.type, bill.txnType)) {
        expense += bill.amount;
        balance -= bill.amount;
      }
    }
    return { start, end, bills: items, expense, income, balance };
  }

  private homeBills(): BillWindow {
    const bills = this.ledgerBills;
    const start = new Date(this.currentYear, this.currentMonth - 1, 1).getTime();
    const day = this.planDay;
    if (!this.homeWindow || this.homeWindow.start !== start || this.homeDay !== day) {
      const end = new Date(this.currentYear, this.currentMonth, 1).getTime();
      this.homeWindow = this.collectWindow(bills, start, end);
      this.homeDay = day;
      const tomorrow = this.nextDayStart(day);
      this.todaySpent = 0;
      this.recentHome = [];
      // 仅维护最近五笔，同一时间保留原顺序，无需复制和排序整月账单。
      for (const item of this.homeWindow.bills) {
        if (countsAsExpense(item.type, item.txnType) && item.date >= day && item.date < tomorrow) this.todaySpent += item.amount;
        let index = 0;
        while (index < this.recentHome.length && this.recentHome[index].date >= item.date) index++;
        if (index < 5) {
          this.recentHome.splice(index, 0, item);
          if (this.recentHome.length > 5) this.recentHome.pop();
        }
      }
    }
    return this.homeWindow;
  }

  private recentBills(): BillItem[] {
    this.homeBills();
    return this.recentHome;
  }

  private billViewWindow(): BillWindow {
    const bills = this.ledgerBills;
    const range = this.billFilterRangeActive();
    const start = range ? this.billFilterDateStart : new Date(this.billViewYear, this.billViewMonth - 1, 1).getTime();
    const end = range ? this.nextDayStart(this.billFilterDateEnd) : new Date(this.billViewYear, this.billViewMonth, 1).getTime();
    if (!this.viewWindow || this.viewWindow.start !== start || this.viewWindow.end !== end) {
      this.viewWindow = this.collectWindow(bills, start, end);
    }
    return this.viewWindow;
  }

  private nextDayStart(timestamp: number): number {
    const date = new Date(timestamp);
    return new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1).getTime();
  }

  // 筛选日期范围是否生效（起止都设置才启用，支持跨月）
  billFilterRangeActive(): boolean {
    return this.billFilterDateStart > 0 && this.billFilterDateEnd > 0;
  }

  // 账单筛选是否有生效中的条件（筛选按钮高亮标记）
  hasActiveBillFilters(): boolean {
    return this.billFilterTag !== '' || this.billFilterType !== '全部' || this.billFilterCategories.length > 0 ||
      this.billFilterSource !== '全部' || this.billFilterAmountMin.length > 0 ||
      this.billFilterAmountMax.length > 0 || this.billFilterRangeActive() ||
      this.billFilterKeyword.length > 0 || this.billFilterLocation !== '' ||
      this.billFilterRefundOnly || this.billFilterVoucherOnly;
  }

  private clearBillFilters(): void {
    this.billFilterType = '全部';
    this.billFilterCategories = [];
    this.billFilterTag = '';
    this.billFilterSource = '全部';
    this.billFilterAmountMin = '';
    this.billFilterAmountMax = '';
    this.billFilterDateStart = 0;
    this.billFilterDateEnd = 0;
    this.billFilterKeyword = '';
    this.billFilterLocation = '';
    this.billFilterRefundOnly = false;
    this.billFilterVoucherOnly = false;
  }

  // 账单页：消费地点候选列表（当前账本中去重、非空的地点）
  getDistinctBillLocations(): string[] {
    const locations = new Set<string>();
    for (const bill of this.ledgerBills) {
      if (bill.locationName) locations.add(bill.locationName);
    }
    return Array.from(locations);
  }

  // 账单页标题文案：自定义范围生效时显示起止短格式
  getBillViewRangeLabel(): string {
    if (this.billFilterRangeActive()) {
      const s: Date = new Date(this.billFilterDateStart);
      const e: Date = new Date(this.billFilterDateEnd);
      const fmt = (d: Date): string =>
        (s.getFullYear() !== e.getFullYear() ? d.getFullYear() + '.' : '') + (d.getMonth() + 1) + '.' + d.getDate();
      if (this.billFilterDateStart === this.billFilterDateEnd) return (s.getMonth() + 1) + '月' + s.getDate() + '日';
      return fmt(s) + ' - ' + fmt(e);
    }
    return this.billViewYear + '年' + this.billViewMonth + '月';
  }

  private filteredWindow?: BillWindow;
  private filterSignature: string = '';

  getBillViewBills(): BillItem[] {
    return this.filteredBills().bills;
  }

  private filteredBills(): BillWindow {
    const window = this.billViewWindow();
    if (!this.hasActiveBillFilters()) return window;
    const signature = JSON.stringify([this.billFilterType, this.billFilterSource,
      JSON.stringify(this.billFilterCategories), this.billFilterAmountMin, this.billFilterAmountMax,
      this.billFilterKeyword, this.billFilterLocation, String(this.billFilterRefundOnly),
      String(this.billFilterVoucherOnly), this.billFilterTag]);
    if (this.filteredWindow && signature === this.filterSignature && this.filteredWindow.start === window.start &&
      this.filteredWindow.end === window.end) return this.filteredWindow;
    const bills = window.bills;
    const type = this.billFilterType;
    const source = this.billFilterSource;
    const categories = new Set<string>(this.billFilterCategories);
    const min = parseFloat(this.billFilterAmountMin);
    const max = parseFloat(this.billFilterAmountMax);
    const keyword = this.billFilterKeyword;
    const location = this.billFilterLocation;
    const refundOnly = this.billFilterRefundOnly;
    const voucherOnly = this.billFilterVoucherOnly;
    const tag = this.billFilterTag;
    const matches = bills.filter((bill: BillItem): boolean => {
      if (type === '支出' && !countsAsExpense(bill.type, bill.txnType)) return false;
      if (type === '收入' && !countsAsIncome(bill.type, bill.txnType)) return false;
      if (type === '往来' && !isFundFlow(bill.type, bill.txnType)) return false;
      if (source !== '全部' && bill.source !== source && bill.transferTo !== source) return false;
      if (categories.size > 0 && !categories.has(bill.category || '其他')) return false;
      if (bill.amount < min || bill.amount > max) return false;
      if (keyword && !bill.name.includes(keyword)) return false;
      if (location && bill.locationName !== location) return false;
      if (refundOnly && !(bill.refundAmount && bill.refundAmount > 0)) return false;
      if (voucherOnly && !bill.photoUris?.length) return false;
      return !tag || !!bill.tags?.includes(tag);
    });
    this.filterSignature = signature;
    this.filteredWindow = this.collectWindow(matches, window.start, window.end);
    return this.filteredWindow;
  }

  private billWeekLabels: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

  getBillViewMonthBalance(): number {
    return this.filteredBills().balance;
  }

  // 账单页：按日期分组（日期倒序，组内按时间倒序）
  getBillDayGroups(): DayBillGroup[] {
    const bills = this.getBillViewBills();
    const map = new Map<number, BillItem[]>();
    bills.forEach((item: BillItem) => {
      const d = new Date(item.date);
      const key = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
      const existing = map.get(key);
      if (existing !== undefined) {
        existing.push(item);
      } else {
        map.set(key, [item]);
      }
    });

    const groups: DayBillGroup[] = [];
    map.forEach((list: BillItem[], key: number) => {
      const sorted = list.sort((a: BillItem, b: BillItem) => b.date - a.date);
      let expense = 0;
      let income = 0;
      sorted.forEach((b: BillItem) => {
        if (countsAsIncome(b.type, b.txnType)) {
          income += b.amount;
        } else if (countsAsExpense(b.type, b.txnType)) {
          expense += b.amount;
        }
      });
      groups.push({
        date: key,
        dayExpense: expense,
        dayIncome: income,
        bills: sorted
      });
    });

    groups.sort((a: DayBillGroup, b: DayBillGroup) => b.date - a.date);
    return groups;
  }

  // 账单页：日期卡片标题（今天/昨天/M月d日 周X/跨年含年份）
  formatBillDayHeader(ts: number): string {
    const d = new Date(ts);
    const now = new Date();
    const startToday = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    if (ts === startToday) {
      return '今天';
    }
    if (ts === startToday - 24 * 60 * 60 * 1000) {
      return '昨天';
    }
    const week = this.billWeekLabels[d.getDay()];
    if (d.getFullYear() === now.getFullYear()) {
      return `${d.getMonth() + 1}月${d.getDate()}日 ${week}`;
    }
    return `${d.getFullYear()}年${d.getMonth() + 1}月${d.getDate()}日`;
  }

  // 账单页：日期卡片右上角当日收支摘要
  getBillDaySummaryText(group: DayBillGroup): string {
    const parts: string[] = [];
    if (group.dayExpense > 0) {
      parts.push('支 ¥' + group.dayExpense.toFixed(2));
    }
    if (group.dayIncome > 0) {
      parts.push('收 ¥' + group.dayIncome.toFixed(2));
    }
    return parts.join(' · ');
  }

  private ledgerTags?: string[];

  getAllTags(): string[] {
    const bills = this.ledgerBills;
    if (this.ledgerTags) return this.ledgerTags;
    const tagSet = new Set<string>();
    bills.forEach((bill: BillItem) => {
      if (bill.tags) {
        bill.tags.forEach((tag: string) => tagSet.add(tag));
      }
    });
    this.ledgerTags = Array.from(tagSet).sort();
    return this.ledgerTags;
  }

  getTotalAllTime(): number {
    let total = 0;
    for (let bill of this.bills) {
      if (countsAsIncome(bill.type, bill.txnType)) total += bill.amount;
      else if (countsAsExpense(bill.type, bill.txnType)) total -= bill.amount;
    }
    return total;
  }

  // 显示多日支出详情弹窗
  showMultiDayDetailDialog(days: number[]) {
    const selected = new Set<number>(days);
    const dayBills = this.ledgerBills.filter((bill: BillItem) =>
      countsAsExpense(bill.type, bill.txnType) && selected.has(this.dayStartOf(bill.date)));
    if (dayBills.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '这些天无支出', duration: 1500 });
      return;
    }
    const total = dayBills.reduce((sum: number, bill: BillItem) => sum + bill.amount, 0);
    const first = new Date(Math.min(...days));
    const last = new Date(Math.max(...days));
    let dateRange = first.getFullYear() + '年' + (first.getMonth() + 1) + '月' + first.getDate() + '日';
    if (selected.size > 1) {
      dateRange += ' ~ ';
      if (last.getFullYear() !== first.getFullYear()) dateRange += last.getFullYear() + '年';
      if (last.getMonth() !== first.getMonth()) dateRange += (last.getMonth() + 1) + '月';
      dateRange += last.getDate() + '日';
    }

    const dialogController = new CustomDialogController({
      builder: MultiDayDetailDialog({
        dateRange: dateRange,
        bills: dayBills,
        total: total,
        onClose: () => {
          if (dialogController) {
            dialogController.close();
          }
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.4)'
    });
    dialogController.open();
  }

  buildExpenseLegend(map: Map<string, number>): ExpenseStat[] {
    const result: ExpenseStat[] = [];
    map.forEach((total, category) => {
      const color = CATEGORY_COLORS[category] || this.colorPalette[result.length % this.colorPalette.length];
      result.push({ category, total, color });
    });
    result.sort((a, b) => b.total - a.total);
    return result;
  }


  private plan(): LivingPlan {
    const window = this.homeBills();
    return livingPlan(this.currentYear, this.currentMonth, new Date(this.planDay),
      this.budget, window.expense, this.todaySpent);
  }

  private stopDayClock(): void {
    if (this.midnightTimer >= 0) clearTimeout(this.midnightTimer);
    this.midnightTimer = -1;
  }

  private refreshDay(): void {
    this.stopDayClock();
    const now = new Date();
    const previous = new Date(this.planDay);
    const today = this.dayStartOf(now.getTime());
    if (today !== this.planDay) {
      this.planDay = today;
      this.refreshPlanStats();
      if (this.currentYear === previous.getFullYear() && this.currentMonth === previous.getMonth() + 1 &&
        (this.currentYear !== now.getFullYear() || this.currentMonth !== now.getMonth() + 1)) {
        this.returnToCurrentMonth();
      }
    }
    this.midnightTimer = setTimeout(() => { this.refreshDay(); }, this.nextDayStart(today) - now.getTime() + 100);
  }

  private returnToCurrentMonth(): void {
    const now = new Date();
    this.switchHomeMonth((now.getFullYear() - this.currentYear) * 12 + now.getMonth() + 1 - this.currentMonth);
  }

  private showBillsFor(start: number, end: number, category: string = ''): void {
    this.clearBillFilters();
    const date = new Date(start);
    this.billViewYear = date.getFullYear();
    this.billViewMonth = date.getMonth() + 1;
    this.billViewMode = 'list';
    if (end > 0) {
      this.billFilterDateStart = start;
      this.billFilterDateEnd = end;
      this.billFilterType = '支出';
      if (category.length > 0) this.billFilterCategories = [category];
      this.billSummaryMode = 'expense';
    }
    this.switchMainTab(2);
  }

  private openWallet(mode: string): void {
    AppStorage.setOrCreate('wealth_mode', mode);
    WealthSignals.connect().mode = mode;
    this.switchMainTab(3);
  }

  getDailyExpenseData(): DailyExpenseData[] {
    const year = this.currentYear;
    const month = this.currentMonth;
    const daysInMonth = new Date(year, month, 0).getDate();

    const dailyData: number[] = new Array(daysInMonth).fill(0);

    for (let bill of this.bills) {
      const d = new Date(bill.date);
      if ((bill.ledgerId ?? DEFAULT_LEDGER_ID) === this.currentLedgerId &&
        d.getFullYear() === year && (d.getMonth() + 1) === month && countsAsExpense(bill.type, bill.txnType)) {
        const day = d.getDate();
        dailyData[day - 1] += bill.amount;
      }
    }

    return dailyData.map((amount, index): DailyExpenseData => ({
      day: index + 1,
      amount: amount
    }));
  }

  getYearlyExpenseData(): number[] {
    const monthlyData: number[] = new Array(12).fill(0);

    const start = new Date(this.statYear, 0, 1).getTime();
    const end = new Date(this.statYear + 1, 0, 1).getTime();
    for (const bill of this.ledgerBills) {
      if (countsAsExpense(bill.type, bill.txnType) && bill.date >= start && bill.date < end) {
        monthlyData[new Date(bill.date).getMonth()] += bill.amount;
      }
    }
    return monthlyData;
  }

  // ---------- 统计页周期 ----------
  dayStartOf(ts: number): number {
    const d = new Date(ts);
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
  }

  getStatPeriodRange(): StatDateRange {
    const anchor = new Date(this.statAnchorTime);
    if (this.statPeriod === 'week') {
      const dow = anchor.getDay() === 0 ? 7 : anchor.getDay();
      const start = new Date(anchor.getFullYear(), anchor.getMonth(), anchor.getDate() - dow + 1);
      const end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 6);
      return { start: start.getTime(), end: end.getTime() };
    }
    if (this.statPeriod === 'year') {
      return {
        start: new Date(anchor.getFullYear(), 0, 1).getTime(),
        end: new Date(anchor.getFullYear(), 11, 31).getTime()
      };
    }
    if (this.statPeriod === 'all') {
      const today = this.dayStartOf(new Date().getTime());
      let earliest = today;
      for (const bill of this.ledgerBills) {
        if (bill.date < earliest) earliest = this.dayStartOf(bill.date);
      }
      return { start: earliest, end: today };
    }
    if (this.statPeriod === 'range') {
      const today = this.dayStartOf(new Date().getTime());
      let s = this.statRangeStart > 0 ? this.dayStartOf(this.statRangeStart) : today - 29 * 86400000;
      let e = this.statRangeEnd > 0 ? this.dayStartOf(this.statRangeEnd) : today;
      if (s > e) {
        const tmp = s;
        s = e;
        e = tmp;
      }
      return { start: s, end: e };
    }
    // month（默认）
    return {
      start: new Date(anchor.getFullYear(), anchor.getMonth(), 1).getTime(),
      end: new Date(anchor.getFullYear(), anchor.getMonth() + 1, 0).getTime()
    };
  }

  getStatPeriodLabel(range: StatDateRange): string {
    const s = new Date(range.start);
    const e = new Date(range.end);
    if (this.statPeriod === 'year') {
      return `${s.getFullYear()}年`;
    }
    if (this.statPeriod === 'all') {
      return '全部账单';
    }
    if (s.getMonth() === e.getMonth() && s.getFullYear() === e.getFullYear()) {
      if (this.statPeriod === 'week' || this.statPeriod === 'range') {
        return `${s.getMonth() + 1}月${s.getDate()}日 - ${e.getDate()}日`;
      }
      return `${s.getFullYear()}年${s.getMonth() + 1}月`;
    }
    return `${s.getMonth() + 1}月${s.getDate()}日 - ${e.getMonth() + 1}月${e.getDate()}日`;
  }

  shiftStatPeriod(delta: number) {
    if (this.statPeriod === 'week') {
      const anchor = new Date(this.statAnchorTime);
      this.statAnchorTime = anchor.setDate(anchor.getDate() + delta * 7);
    } else if (this.statPeriod === 'month') {
      const a = new Date(this.statAnchorTime);
      this.statAnchorTime = new Date(a.getFullYear(), a.getMonth() + delta, 1).getTime();
    } else if (this.statPeriod === 'year') {
      const a = new Date(this.statAnchorTime);
      this.statAnchorTime = new Date(a.getFullYear() + delta, a.getMonth(), 1).getTime();
    } else {
      return;
    }
    hapticTick();
    this.playStatContentTransition();
    this.refreshStatCharts();
  }

  statPeriodIndex(): number {
    const idx: number = STAT_PERIOD_KEYS.indexOf(this.statPeriod);
    return idx >= 0 ? idx : 1;
  }

  onStatPeriodTap(key: string) {
    if (key === this.statPeriod) return;
    hapticTick();
    if (key === 'range') {
      this.pickStatRange();
      return;
    }
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.statPeriod = key;
    });
    this.statAnchorTime = new Date().getTime();
    this.playStatContentTransition();
    this.refreshStatCharts();
  }

  pickStatRange() {
    const ui = this.getUIContext();
    const today = new Date();
    ui.showDatePickerDialog({
      start: new Date(2000, 0, 1),
      end: today,
      selected: this.statRangeStart > 0 ? new Date(this.statRangeStart)
        : new Date(today.getFullYear(), today.getMonth(), today.getDate() - 29),
      onDateAccept: (value: Date) => {
        const start = this.dayStartOf(value.getTime());
        ui.showDatePickerDialog({
          start: value,
          end: today,
          selected: this.statRangeEnd > 0 ? new Date(this.statRangeEnd) : today,
          onDateAccept: (v2: Date) => {
            this.statRangeStart = start;
            this.statRangeEnd = this.dayStartOf(v2.getTime());
            animateTo({ curve: AnimationConfig.SPRING }, () => {
              this.statPeriod = 'range';
            });
            hapticTick();
            this.playStatContentTransition();
            this.refreshStatCharts();
          }
        });
      }
    });
  }

  playStatContentTransition() {
    this.statContentOpacity = 0.65;
    this.statContentScale = 0.98;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.statContentOpacity = 1;
      this.statContentScale = 1;
    });
  }

  private reviewSpending(category: string = ''): void {
    const range = this.getStatPeriodRange();
    this.showBillsFor(range.start, range.end, category);
  }

  private leadingCategory(): string {
    if (!this.statLegendStats.length || this.statSummaryExpense <= 0) return '该时段暂无支出';
    const item = this.statLegendStats[0];
    return item.category + '占支出 ' + (item.total * 100 / this.statSummaryExpense).toFixed(1) + '%';
  }

  refreshStatCharts() {
    this.statReady = false;
    this.updateStatSummary();
    this.drawStatCharts();
  }

  // 页签开始滑入时即准备数据。触摸翻页、程序跳转和无动画模式共用同一份汇总。
  private prepareStats(): void {
    if (this.statReady) return;
    this.updateStatSummary(true);
  }

  updateStatSummary(entering: boolean = false) {
    if ((!entering && this.currentTabIndex !== 1) || !this.pageVisible || !this.navBarVisible) return;
    const range = this.getStatPeriodRange();
    const endLimit = this.nextDayStart(range.end);
    let income = 0;
    let expense = 0;
    const categories = new Map<string, number>();
    const expenses: BillItem[] = [];
    const latest: BillItem[] = [];
    const recorded = new Set<number>();
    let records = 0;
    let flows = 0;
    for (const bill of this.ledgerBills) {
      if (!(bill.date >= range.start && bill.date < endLimit)) continue;
      records++;
      // 无支出时才需要记账天数和近期流水，已有消费时跳过逐笔日期转换。
      if (!expenses.length) recorded.add(this.dayStartOf(bill.date));
      if (isFundFlow(bill.type, bill.txnType)) flows++;
      if (!expenses.length && (latest.length < 3 || latest[2].date < bill.date)) {
        let pos = 0;
        while (pos < latest.length && latest[pos].date >= bill.date) pos++;
        latest.splice(pos, 0, bill);
        if (latest.length > 3) latest.pop();
      }
      if (countsAsExpense(bill.type, bill.txnType)) {
        expense += bill.amount;
        const category = bill.category || '其他';
        categories.set(category, (categories.get(category) || 0) + bill.amount);
        expenses.push(bill);
      } else if (countsAsIncome(bill.type, bill.txnType)) {
        income += bill.amount;
      }
    }
    const lastDay = Math.min(range.end, this.dayStartOf(Date.now()));
    const days = Math.max(1, Math.round((lastDay - range.start) / 86400000) + 1);
    this.periodRecords = records;
    this.periodDays = expenses.length ? 0 : recorded.size;
    this.periodFlows = flows;
    this.periodLatest = expenses.length ? [] : latest;
    this.statSummaryExpense = expense;
    this.statSummaryIncome = income;
    this.statSummaryBalance = income - expense;
    this.statSummaryAvgDaily = expense / days;
    this.statRangeLabelText = this.getStatPeriodLabel(range);
    this.statLegendStats = this.buildExpenseLegend(categories);
    this.statTrendPoints = this.getStatTrendPoints(range, expenses);
    this.statYearAmounts = this.getYearlyExpenseData();
    this.statReady = true;
  }

  getStatTrendPoints(range: StatDateRange, bills: BillItem[]): StatTrendPoint[] {
    const dayMs = 86400000;
    const dayCount = Math.round((range.end - range.start) / dayMs) + 1;
    const weekLabels: string[] = ['日', '一', '二', '三', '四', '五', '六'];

    if (this.statPeriod === 'year') {
      const monthly: number[] = new Array(12).fill(0);
      bills.forEach((b: BillItem) => {
        monthly[new Date(b.date).getMonth()] += b.amount;
      });
      const pts: StatTrendPoint[] = [];
      for (let i = 0; i < 12; i++) {
        pts.push({ label: `${i + 1}月`, amount: monthly[i] });
      }
      return pts;
    }

    if (this.statPeriod === 'all' || (this.statPeriod === 'range' && dayCount > 62)) {
      const sY = new Date(range.start).getFullYear();
      const sM = new Date(range.start).getMonth();
      const eY = new Date(range.end).getFullYear();
      const eM = new Date(range.end).getMonth();
      const totalMonths = (eY - sY) * 12 + (eM - sM) + 1;
      const amounts: number[] = new Array(totalMonths).fill(0);
      bills.forEach((b: BillItem) => {
        const d = new Date(b.date);
        const idx = (d.getFullYear() - sY) * 12 + (d.getMonth() - sM);
        if (idx >= 0 && idx < totalMonths) amounts[idx] += b.amount;
      });
      const pts: StatTrendPoint[] = [];
      for (let i = 0; i < totalMonths; i++) {
        pts.push({ label: `${((sM + i) % 12) + 1}月`, amount: amounts[i] });
      }
      return pts;
    }

    // 天级：周 / 月 / 短范围
    const pts: StatTrendPoint[] = [];
    for (let i = 0; i < dayCount; i++) {
      const d = new Date(range.start);
      d.setDate(d.getDate() + i);
      if (this.statPeriod === 'week') {
        pts.push({ label: weekLabels[d.getDay()], amount: 0, dayStart: d.getTime() });
      } else {
        pts.push({ label: `${d.getDate()}日`, amount: 0, dayStart: d.getTime() });
      }
    }
    bills.forEach((b: BillItem) => {
      const t = this.dayStartOf(b.date);
      const idx = Math.round((t - range.start) / dayMs);
      if (idx >= 0 && idx < pts.length) pts[idx].amount += b.amount;
    });
    return pts;
  }

  // 处理趋势图点击
  handleTrendClick(x: number, y: number) {
    const data = this.statTrendPoints;
    if (data.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '暂无趋势数据', duration: 1500 });
      return;
    }
    const maxAmount = Math.max(4, Math.ceil(Math.max(...data.map(d => d.amount), 0) / 4) * 4);
    const canvasWidth = this.trendCanvasWidth || 400;
    const padding: Padding = { top: 20, bottom: 36, left: 32, right: 10 };
    const chartWidth = canvasWidth - padding.left - padding.right;
    const chartHeight = 200 - padding.top - padding.bottom;

    const hitIndexes: number[] = [];
    let nearestIndex = -1;
    let minDistance = 45;
    for (let i = 0; i < data.length; i++) {
      if (data[i].amount === 0) continue;
      const px = padding.left + (data.length === 1 ? 0.5 : i / (data.length - 1)) * chartWidth;
      const py = padding.top + chartHeight - (data[i].amount / maxAmount) * chartHeight;
      const distance = Math.sqrt((x - px) ** 2 + (y - py) ** 2);
      if (distance < 45) {
        hitIndexes.push(i);
        if (distance < minDistance) {
          minDistance = distance;
          nearestIndex = i;
        }
      }
    }

    if (hitIndexes.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '没有命中数据点', duration: 1500 });
      return;
    }

    const hitDays: number[] = [];
    for (const index of hitIndexes) {
      const day = data[index].dayStart;
      if (day !== undefined) hitDays.push(day);
    }
    if (hitDays.length > 0) {
      this.showMultiDayDetailDialog(hitDays);
    } else if (nearestIndex >= 0) {
      const p = data[nearestIndex];
      this.getUIContext().getPromptAction().showToast({ message: `${p.label} 支出 ¥${p.amount.toFixed(2)}`, duration: 1500 });
    }
  }

  // 显示某天的支出详情弹窗
  showDayDetailDialog(day: number) {
    const year = this.currentYear;
    const month = this.currentMonth;

    const dayBills = this.bills.filter(bill => {
      const d = new Date(bill.date);
      return (bill.ledgerId ?? DEFAULT_LEDGER_ID) === this.currentLedgerId &&
        d.getFullYear() === year &&
        (d.getMonth() + 1) === month &&
        d.getDate() === day &&
        countsAsExpense(bill.type, bill.txnType);
    });

    if (dayBills.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '当天无支出', duration: 1500 });
      return;
    }

    const total = dayBills.reduce((sum, b) => sum + b.amount, 0);

    const detailController = new CustomDialogController({
      builder: DayDetailDialog({
        day: day,
        month: month,
        year: year,
        bills: dayBills,
        total: total,
        onClose: () => {
          if (detailController) {
            detailController.close();
          }
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.4)',
      openAnimation: this.dialogOpenAnimation,
      closeAnimation: this.dialogCloseAnimation
    });
    detailController.open();
  }

  // ---------- 月份切换 ----------

  // 月份在点击时提交，下一次输入可直接重定向当前动画。没有异步收尾回写年月。
  switchHomeMonth(delta: number): void {
    if (delta === 0) return;
    const next = new Date(this.currentYear, this.currentMonth - 1 + delta, 1);
    this.currentYear = next.getFullYear();
    this.currentMonth = next.getMonth() + 1;
    this.loadBudget();
    hapticTick();
    this.homeContentShiftX = delta > 0 ? 24 : -24;
    this.homeContentAlpha = 0.72;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.homeContentShiftX = 0;
      this.homeContentAlpha = 1;
    });
  }

  goPreviousMonth() {
    this.switchHomeMonth(-1);
  }

  goNextMonth() {
    this.switchHomeMonth(1);
  }

  switchBillMonth(delta: number, targetYear?: number, targetMonth?: number): void {
    const next = targetYear !== undefined && targetMonth !== undefined
      ? new Date(targetYear, targetMonth - 1, 1)
      : new Date(this.billViewYear, this.billViewMonth - 1 + delta, 1);
    const distance = (next.getFullYear() - this.billViewYear) * 12 + next.getMonth() + 1 - this.billViewMonth;
    if (distance === 0) return;
    this.billViewYear = next.getFullYear();
    this.billViewMonth = next.getMonth() + 1;
    hapticTick();
    this.slideBillContent(distance);
  }

  private slideBillContent(direction: number): void {
    this.billContentShiftX = direction > 0 ? 22 : -22;
    this.billContentAlpha = 0.68;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.billContentShiftX = 0;
      this.billContentAlpha = 1;
    });
  }

  goBillPrevMonth() {
    this.switchBillMonth(-1);
  }

  goBillNextMonth() {
    this.switchBillMonth(1);
  }

  playBillSummaryTransition() {
    this.billSummaryOpacity = 0.78;
    this.billSummaryScale = 0.975;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.billSummaryOpacity = 1;
      this.billSummaryScale = 1;
    });
  }

  // ---------- 账单页视图切换：列表 / 日历 ----------
  switchBillViewMode(mode: string) {
    if (mode === this.billViewMode) return;
    hapticTick();
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.billViewMode = mode;
    });
    this.saveBillViewMode();
  }

  async loadBillViewMode() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const mode = await prefs.get('bill_view_mode', 'list') as string;
      this.billViewMode = mode === 'calendar' ? 'calendar' : 'list';
    } catch (e) {
      console.error('加载账单视图偏好失败', e);
    }
  }

  async saveBillViewMode() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('bill_view_mode', this.billViewMode);
      await prefs.flush();
    } catch (e) {
      console.error('保存账单视图偏好失败', e);
    }
  }

  // ---------- 账单页汇总卡固定开关（钉子） ----------
  toggleBillSummaryPinned() {
    hapticTick();
    animateTo({ curve: AnimationConfig.SPRING_SOFT }, () => {
      this.billSummaryPinned = !this.billSummaryPinned;
    });
    this.saveBillSummaryPinned();
  }

  async loadBillSummaryPinned() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const pinned = await prefs.get('bill_summary_pinned', true) as boolean;
      this.billSummaryPinned = pinned;
    } catch (e) {
      console.error('加载汇总卡固定偏好失败', e);
    }
  }

  async saveBillSummaryPinned() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('bill_summary_pinned', this.billSummaryPinned);
      await prefs.flush();
    } catch (e) {
      console.error('保存汇总卡固定偏好失败', e);
    }
  }

  // 账单页汇总卡片（固定在顶部 / 随账单列表滚动两种摆放共用）
  @Builder
  BillSummaryCard() {
    Column() {
      Row() {
        Column() {
          Text(this.billSummaryMode === 'expense' ?
            (this.hasActiveBillFilters() ? '筛选支出' : '当月支出') :
            (this.hasActiveBillFilters() ? '筛选收入' : '当月收入'))
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
          AnimatedNumber({
            durationMs: MotionDuration.ENTER,
            targetValue: this.billSummaryMode === 'expense' ?
              this.filteredBills().expense : this.filteredBills().income,
            prefix: '¥',
            fontSize: 26,
            fontWeight: FontWeight.Bold,
            fontColor: this.billSummaryMode === 'expense' ?
              $r('app.color.expense_red') : $r('app.color.income_gold')
          })
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1).margin({ right: 8 })

        AppSegment({
          items: this.summaryItems, selected: this.billSummaryMode === 'expense' ? 0 : 1,
          trackColor: Color.Transparent, selectedFill: this.brandTint, selectedTextColor: this.brandMain,
          segmentHeight: 34, segmentPadding: 2, itemHeight: 30, itemRadius: 12, labelSize: 15,
          onSelect: (index: number) => {
            this.billSummaryMode = index === 0 ? 'expense' : 'income';
            this.playBillSummaryTransition();
          }
        }).width(112)

        // 固定开关（钉子）：固定时常驻顶部，取消固定后随账单一起滚动、列表可视面积更大
        SymbolGlyph(this.billSummaryPinned ? $r('sys.symbol.pin_fill') : $r('sys.symbol.pin'))
          .fontSize(17)
          .fontColor([this.billSummaryPinned ? this.brandMain : $r('app.color.text_secondary')])
          .padding(6)
          .accessibilityText(this.billSummaryPinned ? '取消固定账单摘要' : '固定账单摘要')
          .borderRadius(10)
          .margin({ left: 8 })
          .onClick(() => { this.toggleBillSummaryPinned(); })
      }
      .width('100%')

      Divider()
        .color($r('app.color.border_color'))
        .margin({ top: 14, bottom: 10 })

      Row() {
        Text(this.hasActiveBillFilters() ? '筛选结余' : '当月结余')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
        Blank()
        AnimatedNumber({
          durationMs: MotionDuration.ENTER,
          targetValue: this.getBillViewMonthBalance(),
          prefix: '¥',
          signed: true,
          fontSize: 15,
          fontWeight: FontWeight.Bold,
          fontColor: this.getBillViewMonthBalance() >= 0 ?
          $r('app.color.income_gold') : $r('app.color.expense_red')
        })
      }
      .width('100%')
    }
    .opacity(this.billSummaryOpacity)
    .scale({ x: this.billSummaryScale, y: this.billSummaryScale })
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.card_bg'))
    .borderRadius(18)
    .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
    .margin({ bottom: 12 })
  }

  // ---------- 增删改账单 ----------
  async addBill(input: AddBillInput): Promise<boolean> {
    const name: string = input.name;
    const amount: number = input.amount;
    const type: '收入' | '支出' = input.type;
    const date: Date = input.date;
    const category: string = input.category;
    const source: string = input.source;
    const tags: string[] = input.tags;
    const photos: string[] = input.photos;
    const location: string = input.location;
    const txnType: string = input.txnType;
    const transferTo: string = input.transferTo;
    const counterparty: string = input.counterparty;
    const newBill: BillItem = {
      id: this.nextBillId(),
      name: name,
      amount: amount,
      type: type,
      date: date.getTime(),
      category: category || '其他',
      source: source || '现金',
      tags: tags || [],  // ✅ 使用传入的 tags
      ledgerId: this.currentLedgerId,  // 记入当前选中账本
      photoUris: photos && photos.length > 0 ? photos : [],
      locationName: location.length > 0 ? location : undefined,
      txnType: txnType.length > 0 ? txnType : (type === '收入' ? TXN_INCOME : TXN_EXPENSE),
      transferTo: transferTo.length > 0 ? transferTo : undefined,
      counterparty: counterparty.length > 0 ? counterparty : undefined
    };
    if (!await this.saveBillChange([], [newBill])) return false;
    const d = new Date(newBill.date);
    if (d.getFullYear() !== this.currentYear || (d.getMonth() + 1) !== this.currentMonth) {
      animateTo({ curve: AnimationConfig.SPRING_SOFT }, () => {
        this.currentYear = d.getFullYear();
        this.currentMonth = d.getMonth() + 1;
      });
    }
    if (this.currentTabIndex === 2) {
      this.billViewYear = d.getFullYear();
      this.billViewMonth = d.getMonth() + 1;
      this.billViewMode = 'list';
      this.clearBillFilters();
      this.billSummaryMode = type === '收入' ? 'income' : 'expense';
    }
    this.loadBudget();
    this.grantBillXpAndCheck(newBill);  // 记账经验（含连击加成）并检查成就解锁 + 新玩法钩子
    return true;
  }

  // 删除账单：移入回收站（保留 30 天，可在"我的-回收站"恢复）
  async deleteBill(id: number): Promise<void> {
    const bill = this.bills.find((item: BillItem) => item.id === id);
    if (bill && await this.moveToRecycleBin([bill])) {
      this.getUIContext().getPromptAction().showToast({ message: '已移入回收站，30天内可恢复', duration: 1500 });
    }
  }

  // 将账单移入回收站（同时清理已过保留期的条目）
  moveToRecycleBin(items: BillItem[]): Promise<boolean> {
    if (!items.length) return Promise.resolve(false);
    return this.saveBillChange(items, [], true);
  }

  async updateBill(id: number, name: string, amount: number, type: '收入' | '支出', date: Date, category: string, source: string, tags?: string[], photos?: string[], location?: string): Promise<boolean> {
    const index = this.bills.findIndex(item => item.id === id);
    if (index === -1) return false;

    const oldBill = this.bills[index];
    const updatedBill: BillItem = {
      id: id,
      name: name,
      amount: amount,
      type: type,
      date: date.getTime(),
      category: category || '其他',
      source: source || '现金',
      tags: tags || [],  // ✅ 更新标签
      ledgerId: oldBill.ledgerId,  // 保留原账本归属
      recurringKey: oldBill.recurringKey,  // 保留周期账单标记
      photoUris: photos || [],
      // 消费地点：location 传 undefined 表示未改动（保留原值），空串表示清除，非空表示更新
      locationName: location === undefined ? oldBill.locationName :
        (location.length > 0 ? location : undefined),
      // 退款相关的交易元数据必须由 persisted 数据带过来，不能丢：
      // orderNo 是下次导入同一份支付宝/微信账单时精确匹配退款的唯一凭据，
      // 一旦丢掉，这笔账单后续再也无法自动抵扣退款
      orderNo: oldBill.orderNo,
      refundAmount: oldBill.refundAmount !== undefined && oldBill.refundAmount > 0 ?
        oldBill.refundAmount : undefined,
      // 净额被改动时同步重算原始支付金额（原始 = 新净额 + 已退款）
      originalAmount: oldBill.refundAmount !== undefined && oldBill.refundAmount > 0 ?
        Math.round((amount + oldBill.refundAmount) * 100) / 100 : undefined,
      // 业务类型与转账/往来信息随编辑保留，避免把转账改回普通支出
      txnType: oldBill.txnType === TXN_EXPENSE || oldBill.txnType === TXN_INCOME || !oldBill.txnType ?
        (type === '收入' ? TXN_INCOME : TXN_EXPENSE) : oldBill.txnType,
      transferTo: oldBill.transferTo,
      counterparty: oldBill.counterparty,
      noBalanceEffect: oldBill.noBalanceEffect,
      splitId: oldBill.splitId,
      linkedBillId: oldBill.linkedBillId
    };

    // 编辑成功落盘后再清理原有图片。
    const removedPhotos: string[] = (oldBill.photoUris || []).filter((uri: string): boolean =>
      (updatedBill.photoUris || []).indexOf(uri) === -1);

    if (!await this.saveBillChange([oldBill], [updatedBill])) return false;
    deleteBillPhotos(removedPhotos);
    this.getUIContext().getPromptAction().showToast({ message: '账单已更新', duration: 1500 });

    const d = new Date(updatedBill.date);
    if (d.getFullYear() !== this.currentYear || (d.getMonth() + 1) !== this.currentMonth) {
      animateTo({ duration: AnimationConfig.DURATION, curve: AnimationConfig.CURVE }, () => {
        this.currentYear = d.getFullYear();
        this.currentMonth = d.getMonth() + 1;
      });
    }

    this.loadBudget();
    return true;
  }

  getTotalDays(): number {
    if (this.bills.length === 0) return 0;
    const minDate = this.bills.reduce((min: number, b: BillItem): number => b.date < min ? b.date : min,
      this.bills[0].date);
    const firstDate = new Date(minDate);
    const now = new Date();
    const diff = now.getTime() - firstDate.getTime();
    return Math.ceil(diff / (1000 * 60 * 60 * 24));
  }

  // 获取总收入笔数
  getTotalIncomeCount(): number {
    return this.bills.reduce((n: number, b: BillItem): number => n + (countsAsIncome(b.type, b.txnType) ? 1 : 0), 0);
  }

  // 获取总支出笔数
  getTotalExpenseCount(): number {
    return this.bills.reduce((n: number, b: BillItem): number => n + (countsAsExpense(b.type, b.txnType) ? 1 : 0), 0);
  }

  // 获取累计总收入
  getTotalIncomeAllTime(): number {
    let total = 0;
    for (let bill of this.bills) {
      if (countsAsIncome(bill.type, bill.txnType)) total += bill.amount;
    }
    return total;
  }

  // 获取累计总支出
  getTotalExpenseAllTime(): number {
    let total = 0;
    for (let bill of this.bills) {
      if (countsAsExpense(bill.type, bill.txnType)) total += bill.amount;
    }
    return total;
  }

  // 切换深色模式
  async toggleDarkMode(isDark: boolean) {
    const colorMode = isDark ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    // V1/V2 双写（V2 侧供已迁移 @ComponentV2 弹层组件订阅）
    AppStorage.setOrCreate('currentColorMode', colorMode);
    ColorModeSignals.connect().mode = colorMode;
    // 更新系统栏颜色
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const win = await window.getLastWindow(context);
      win.setWindowSystemBarProperties({
        statusBarContentColor: isDark ? '#FFFFFF' : '#000000',
        navigationBarContentColor: isDark ? '#FFFFFF' : '#000000'
      });
    } catch (e) {
      console.error('更新系统栏颜色失败', e);
    }
  }

  // ---------- 记账提醒 ----------
  formatReminderTime(): string {
    const h = String(this.reminderHour).padStart(2, '0');
    const m = String(this.reminderMinute).padStart(2, '0');
    return `${h}:${m}`;
  }

  formatReminderDays(): string {
    const days = [...this.reminderDays].sort((a: number, b: number) => a - b);
    if (days.length === 0) {
      return '未选择';
    }
    if (days.length === 7) {
      return '每天';
    }
    if (days.length === 5 && days[0] === 1 && days[4] === 5) {
      return '工作日';
    }
    if (days.length === 2 && days[0] === 6 && days[1] === 7) {
      return '周末';
    }
    const names: string[] = ['一', '二', '三', '四', '五', '六', '日'];
    let result = '';
    for (let i = 0; i < days.length; i++) {
      result += '周' + names[days[i] - 1];
      if (i < days.length - 1) {
        result += '、';
      }
    }
    return result;
  }

  async loadReminderSettings() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const isOn = await prefs.get('reminder_on', '0') as string;
      this.isReminderOn = isOn === '1';
      const time = await prefs.get('reminder_time', '20:30') as string;
      const parts = time.split(':');
      if (parts.length === 2) {
        const h = Number(parts[0]);
        const m = Number(parts[1]);
        if (!isNaN(h) && h >= 0 && h <= 23) {
          this.reminderHour = h;
        }
        if (!isNaN(m) && m >= 0 && m <= 59) {
          this.reminderMinute = m;
        }
      }
      const daysStr = await prefs.get('reminder_days', '[1,2,3,4,5,6,7]') as string;
      const days = JSON.parse(daysStr) as number[];
      if (Array.isArray(days) && days.length > 0) {
        this.reminderDays = days;
      }
    } catch (e) {
      console.error('加载记账提醒设置失败', e);
    }
  }

  async saveReminderSettings() {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!context) {
        return;
      }
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      await prefs.put('reminder_on', this.isReminderOn ? '1' : '0');
      await prefs.put('reminder_time', this.formatReminderTime());
      await prefs.put('reminder_days', JSON.stringify(this.reminderDays));
      await prefs.flush();
    } catch (e) {
      console.error('保存记账提醒设置失败', e);
    }
  }

  // 带动画地更新记账提醒开关状态（下方设置项随之展开/收起）
  setReminderOnAnimated(value: boolean) {
    animateTo({ curve: AnimationConfig.SPRING }, () => {
      this.isReminderOn = value;
    });
  }

  async onReminderToggle(isOn: boolean) {
    // 异步发布/取消期间忽略再次点击，避免竞态
    if (this.reminderBusy) {
      this.setReminderOnAnimated(!isOn);
      return;
    }
    hapticTick();
    this.reminderBusy = true;
    try {
      if (isOn) {
        await this.enableReminder();
      } else {
        await this.disableReminder();
      }
    } finally {
      this.reminderBusy = false;
    }
  }

  async enableReminder() {
    let notificationReady = false;
    try {
      await notificationManager.requestEnableNotification();
      notificationReady = true;
    } catch (e) {
      const err = e as BusinessError;
      console.error('请求通知授权失败: ' + JSON.stringify(err));
      // 授权弹窗被拒后，引导用户到通知设置面板开启
      notificationReady = await this.requestNotificationViaSettingsPanel();
      if (!notificationReady) {
        this.setReminderOnAnimated(false);
        this.getUIContext().getPromptAction().showToast({ message: '需要开启通知权限才能提醒，请在设置中允许通知', duration: 2500 });
        return;
      }
    }
    const published = await this.publishBookkeepingReminder();
    if (published) {
      await this.saveReminderSettings();
      this.getUIContext().getPromptAction().showToast({
        message: `记账提醒已开启，${this.formatReminderDays()} ${this.formatReminderTime()} 提醒你`,
        duration: 2500
      });
    } else {
      this.setReminderOnAnimated(false);
    }
  }

  // 授权弹窗被拒后的兜底引导：鸿蒙7（API 26+）半模态拉起通知设置面板并返回开启结果；低版本回退为打开通知设置页
  async requestNotificationViaSettingsPanel(): Promise<boolean> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context) {
      return false;
    }
    try {
      if (deviceInfo.sdkApiVersion >= 26 && deviceInfo.apiAvailable('26.0.0')) {
        // 鸿蒙7新特性：半模态通知设置面板，用户可在面板内直接开启，返回实际开关状态
        const settings = await notificationManager.openNotificationSettingsWithResult(context);
        return settings !== undefined && settings.notificationEnabled === true;
      }
      if (deviceInfo.sdkApiVersion >= 13) {
        // 低版本回退：打开应用通知设置页；发布环节会校验通知开关并给出提示
        await notificationManager.openNotificationSettings(context);
        return true;
      }
    } catch (e) {
      const err = e as BusinessError;
      console.error('打开通知设置面板失败: ' + JSON.stringify(err));
    }
    return false;
  }

  async disableReminder() {
    try {
      await reminderAgentManager.cancelAllReminders();
    } catch (e) {
      console.error('取消记账提醒失败', e);
    }
    await this.saveReminderSettings();
    this.getUIContext().getPromptAction().showToast({ message: '记账提醒已关闭', duration: 1500 });
  }

  async publishBookkeepingReminder(): Promise<boolean> {
    if (this.reminderDays.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请至少选择一个提醒日', duration: 2000 });
      return false;
    }
    try {
      // 重新发布前先取消旧提醒，避免重复提醒
      await reminderAgentManager.cancelAllReminders();
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const bundleName = context && context.abilityInfo ? context.abilityInfo.bundleName : 'com.bcq.myapplication';
      // 计算从现在起最近的一次提醒时间（符合所选星期）
      const candidate = new Date();
      candidate.setHours(this.reminderHour, this.reminderMinute, 0, 0);
      if (candidate.getTime() <= Date.now()) {
        candidate.setDate(candidate.getDate() + 1);
      }
      while (this.reminderDays.indexOf(candidate.getDay() === 0 ? 7 : candidate.getDay()) === -1) {
        candidate.setDate(candidate.getDate() + 1);
      }
      // 日历类型提醒：以通知横幅/通知卡片形式提醒（非闹钟样式），支持每周重复
      const calendar: reminderAgentManager.ReminderRequestCalendar = {
        reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
        dateTime: {
          year: candidate.getFullYear(),
          month: candidate.getMonth() + 1,
          day: candidate.getDate(),
          hour: this.reminderHour,
          minute: this.reminderMinute,
          second: 0
        },
        daysOfWeek: [...this.reminderDays],
        title: '记账提醒',
        content: '别忘了记录今天的账单哦～',
        notificationId: 1001,
        slotType: notificationManager.SlotType.SERVICE_INFORMATION,
        ringDuration: 0,
        actionButton: [{
          title: '知道了',
          type: reminderAgentManager.ActionButtonType.ACTION_BUTTON_TYPE_CLOSE
        }],
        wantAgent: {
          pkgName: bundleName,
          abilityName: 'EntryAbility'
        }
      };
      const reminderId = await reminderAgentManager.publishReminder(calendar);
      console.info(`✅ 记账提醒发布成功，reminderId: ${reminderId}`);
      return true;
    } catch (e) {
      const err = e as BusinessError;
      console.error('❌ 发布记账提醒失败: ' + JSON.stringify(err));
      let msg: string;
      if (err.code === 1700002) {
        // 真机管控：未在 AppGallery Connect 申请"代理提醒"能力的应用，提醒数量上限为 0
        msg = '该设备限制未授权应用使用定时提醒，需在 AppGallery Connect 申请"代理提醒"能力后重新签名';
      } else if (err.code === 1700001) {
        msg = '发布失败：请先在系统设置中开启本应用的通知开关';
      } else {
        msg = `提醒设置失败（错误码 ${err.code}），请稍后重试`;
      }
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 3500 });
      return false;
    }
  }

  // 修改时间/频率后重新发布提醒并保存设置
  async applyReminderChange() {
    if (this.isReminderOn) {
      const ok = await this.publishBookkeepingReminder();
      if (!ok) {
        return;
      }
    }
    await this.saveReminderSettings();
  }

  showReminderTimePicker() {
    const selected = new Date();
    selected.setHours(this.reminderHour, this.reminderMinute, 0, 0);
    this.getUIContext().showTimePickerDialog({
      selected: selected,
      useMilitaryTime: true,
      onAccept: (value: TimePickerResult) => {
        this.reminderHour = value.hour;
        this.reminderMinute = value.minute;
        this.applyReminderChange();
      }
    });
  }

  showReminderWeekPicker() {
    this.reminderWeekDialogController = new CustomDialogController({
      builder: WeekPickerDialog({
        selectedDays: [...this.reminderDays],
        onConfirm: (days: number[]) => {
          this.reminderDays = days;
          this.applyReminderChange();
        }
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.4)',
      openAnimation: this.dialogOpenAnimation,
      closeAnimation: this.dialogCloseAnimation
    });
    this.reminderWeekDialogController.open();
  }

  // 关于应用弹窗
  showAboutDialog() {
    this.getUIContext().getPromptAction().showDialog({
      title: '关于乌鸡记账',
      message: '乌鸡记账 v1.6.0\n\n记下日常，攒下期待。\n\n© 2026 乌鸡工作室',
      buttons: [
        { text: '确定', color: this.brandMain }
      ]
    });
  }

  // 分类管理（进入当前账本的分类管理页）
  openCategoryManager() {
    this.pathStack.pushPathByName('CategoryManagePage', { ledgerId: this.currentLedgerId } as CategoryManageParams);
  }

  // ---------- 报销包导出 ----------
  // 待选账单：当前账本的全部支出账单，按日期倒序（最近在前）
  getExpensePackBills(): BillItem[] {
    return this.bills.filter((b: BillItem): boolean =>
      countsAsExpense(b.type, b.txnType) &&
      (b.ledgerId === undefined ? DEFAULT_LEDGER_ID : b.ledgerId) === this.currentLedgerId)
      .sort((a: BillItem, b: BillItem): number => b.date - a.date);
  }

  openExpensePackSheet() {
    this.showExpensePackSheet = true;
  }

  // 导出报销包：勾选账单的清单 CSV + 小票图片 → 压缩 zip → 系统分享
  // 导出报销包：按所选格式分发（zip 压缩包 / png 明细长图 / pdf 报销单）
  private async exportExpensePack(ids: number[], format: string) {
    const idSet: Set<number> = new Set(ids);
    const billsToExport: BillItem[] = this.bills
      .filter((b: BillItem): boolean => idSet.has(b.id))
      .sort((a: BillItem, b: BillItem): number => a.date - b.date);
    if (billsToExport.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '没有可导出的账单', duration: 2000 });
      return;
    }
    try {
      if (format === 'png') {
        await this.exportExpensePackImage(billsToExport);
      } else if (format === 'pdf') {
        await this.exportExpensePackPdf(billsToExport);
      } else {
        await this.exportExpensePackZip(billsToExport);
      }
    } catch (e) {
      const error = e as BusinessError;
      console.error('报销包导出失败: code=' + error.code + ', message=' + error.message);
      this.getUIContext().getPromptAction().showToast({ message: '报销包导出失败，请重试', duration: 2000 });
    }
  }

  // 导出文件名：前缀_日期_时间戳.扩展名
  private exportTimestampName(prefix: string, ext: string): string {
    const d = new Date();
    return prefix + '_' + d.getFullYear() +
      String(d.getMonth() + 1).padStart(2, '0') +
      String(d.getDate()).padStart(2, '0') + '_' + Date.now() + ext;
  }

  // 分享已生成的导出文件（按扩展名推断 UTD 类型，拉起系统分享面板）
  private async shareExportedFile(filePath: string, fileName: string, description: string) {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const uri = fileUri.getUriFromPath(filePath);
    const extMatch: RegExpMatchArray | null = fileName.match(/\.[a-zA-Z0-9]+$/);
    const ext: string = extMatch !== null ? extMatch[0].toLowerCase() : '.txt';
    const shareData: systemShare.SharedData = new systemShare.SharedData({
      utd: utd.getUniformDataTypeByFilenameExtension(ext),
      uri: uri,
      title: fileName,
      description: description
    });
    const shareController: systemShare.ShareController = new systemShare.ShareController(shareData);
    await shareController.show(context, {
      selectionMode: systemShare.SelectionMode.SINGLE,
      previewMode: systemShare.SharePreviewMode.DEFAULT
    });
  }

  // 报销包格式一：CSV 清单 + 小票原图打包 zip（保留完整字段，适合存档/二次整理）
  private async exportExpensePackZip(billsToExport: BillItem[]) {
    this.getUIContext().getPromptAction().showToast({ message: '正在打包报销包…', duration: 2000 });
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const cacheDir = context.cacheDir;
    const stamp: number = Date.now();
    const packDir: string = cacheDir + '/expense_pack_' + stamp;
    // 记录入包文件名，打包完成后逐一清理临时目录
    const writtenFiles: string[] = [];
    if (!fs.accessSync(packDir)) {
      fs.mkdirSync(packDir);
    }
    // 报销清单 CSV
    let csvContent = '\uFEFF序号,日期,用途,分类,金额,来源,地点,标签\n';
    for (let i = 0; i < billsToExport.length; i++) {
      const item: BillItem = billsToExport[i];
      const d = new Date(item.date);
      const dateStr = d.getFullYear() + '-' +
        String(d.getMonth() + 1).padStart(2, '0') + '-' +
        String(d.getDate()).padStart(2, '0');
      const tagStr: string = item.tags !== undefined ? item.tags.join(';') : '';
      const locationStr: string = item.locationName !== undefined ? item.locationName : '';
      csvContent += (i + 1) + ',' + dateStr + ',' + escapeCsvField(item.name) + ',' +
        escapeCsvField(item.category) + ',' + item.amount.toFixed(2) + ',' +
        escapeCsvField(item.source) + ',' + escapeCsvField(locationStr) + ',' +
        escapeCsvField(tagStr) + '\n';
      // 拷贝该账单的小票图片：序号_用途_图序.ext
      const pics: string[] = item.photoUris !== undefined ? item.photoUris : [];
      for (let j = 0; j < pics.length; j++) {
        const srcPath: string = sandboxPathFromUri(pics[j]);
        if (srcPath.length === 0) {
          continue;
        }
        const extMatch: RegExpMatchArray | null = srcPath.match(/\.([a-zA-Z0-9]+)$/);
        const ext: string = extMatch !== null ? extMatch[1].toLowerCase() : 'jpg';
        const destName: string = (i + 1) + '_' + sanitizeFileNamePart(item.name) + '_' + (j + 1) + '.' + ext;
        try {
          if (fs.accessSync(srcPath)) {
            fs.copyFileSync(srcPath, packDir + '/' + destName);
            writtenFiles.push(destName);
          }
        } catch (e) {
          console.error('报销包拷贝小票失败: ' + JSON.stringify(e));
        }
      }
    }
    const csvName = '报销清单.csv';
    const csvFile = fs.openSync(packDir + '/' + csvName, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    fs.writeSync(csvFile.fd, csvContent);
    fs.closeSync(csvFile);
    writtenFiles.push(csvName);

    // 压缩整个临时目录为 zip（zlib.compressFile 输出 zip 格式）
    const zipName: string = this.exportTimestampName('报销包', '.zip');
    const zipPath = cacheDir + '/' + zipName;
    const options: zlib.Options = {
      level: zlib.CompressLevel.COMPRESS_LEVEL_DEFAULT_COMPRESSION
    };
    await zlib.compressFile(packDir, zipPath, options);

    // 清理临时目录（zip 保留在 cacheDir 供分享，系统会按缓存策略回收）
    for (let k = 0; k < writtenFiles.length; k++) {
      try {
        fs.unlinkSync(packDir + '/' + writtenFiles[k]);
      } catch (e) {
        // 忽略单个文件清理失败
      }
    }
    try {
      fs.rmdirSync(packDir);
    } catch (e) {
      // 忽略目录清理失败
    }
    await this.shareExportedFile(zipPath, zipName, '报销包导出');
  }

  // 报销包格式二：报销明细长图（离屏 Canvas 绘制 PNG，适合直接发聊天）
  // 长图最多展示 100 笔明细（画布尺寸限制），更多笔数在图上注明
  private async exportExpensePackImage(billsToExport: BillItem[]) {
    this.getUIContext().getPromptAction().showToast({ message: '正在生成长图…', duration: 2000 });
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const maxRows: number = 100;
    const truncated: boolean = billsToExport.length > maxRows;
    const rows: BillItem[] = truncated ? billsToExport.slice(0, maxRows) : billsToExport;
    const canvasWidth: number = 750;
    const padding: number = 40;
    const rowHeight: number = 62;
    const headerHeight: number = 250;
    const footerHeight: number = truncated ? 210 : 150;
    const canvasHeight: number = headerHeight + rows.length * rowHeight + footerHeight;
    const settings: RenderingContextSettings = new RenderingContextSettings(true);
    const ctx: OffscreenCanvasRenderingContext2D = new OffscreenCanvasRenderingContext2D(canvasWidth, canvasHeight, settings);
    const d = new Date();
    const dateStr = d.getFullYear() + '-' +
      String(d.getMonth() + 1).padStart(2, '0') + '-' +
      String(d.getDate()).padStart(2, '0');
    // 背景
    ctx.fillStyle = '#FFFFFF';
    ctx.fillRect(0, 0, canvasWidth, canvasHeight);
    ctx.textBaseline = 'top';
    // 标题 + 副标题
    ctx.fillStyle = '#1F2329';
    ctx.font = 'bold 56px sans-serif';
    ctx.fillText('报销单', padding, 44);
    ctx.font = '28px sans-serif';
    ctx.fillStyle = '#8A9099';
    ctx.fillText(this.getLedgerNameById(this.currentLedgerId) + ' · 共 ' + billsToExport.length + ' 笔 · ' + dateStr,
      padding, 122);
    // 表头分隔线
    ctx.strokeStyle = '#E5E7EB';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(padding, 176);
    ctx.lineTo(canvasWidth - padding, 176);
    ctx.stroke();
    // 表头
    ctx.fillStyle = '#8A9099';
    ctx.font = '28px sans-serif';
    ctx.fillText('日期', padding, 196);
    ctx.fillText('用途 · 分类', padding + 210, 196);
    // 明细行
    let total: number = 0;
    for (let i = 0; i < rows.length; i++) {
      const item: BillItem = rows[i];
      total += item.amount;
      const rowY: number = headerHeight + i * rowHeight;
      const dd = new Date(item.date);
      const itemDate: string = dd.getFullYear() + '-' +
        String(dd.getMonth() + 1).padStart(2, '0') + '-' +
        String(dd.getDate()).padStart(2, '0');
      ctx.fillStyle = '#8A9099';
      ctx.font = '28px sans-serif';
      ctx.fillText(itemDate, padding, rowY + 4);
      // 用途 · 分类（超长截断）
      ctx.fillStyle = '#1F2329';
      ctx.font = '32px sans-serif';
      let label: string = item.name + ' · ' + item.category;
      const maxLabelWidth: number = 330;
      if (ctx.measureText(label).width > maxLabelWidth) {
        while (label.length > 1 && ctx.measureText(label + '…').width > maxLabelWidth) {
          label = label.substring(0, label.length - 1);
        }
        label += '…';
      }
      ctx.fillText(label, padding + 210, rowY);
      // 金额右对齐
      const amt: string = '¥' + item.amount.toFixed(2);
      ctx.font = 'bold 32px sans-serif';
      ctx.fillText(amt, canvasWidth - padding - ctx.measureText(amt).width, rowY);
    }
    // 合计区
    const summaryY: number = headerHeight + rows.length * rowHeight + 20;
    ctx.strokeStyle = '#E5E7EB';
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(padding, summaryY);
    ctx.lineTo(canvasWidth - padding, summaryY);
    ctx.stroke();
    ctx.font = 'bold 40px sans-serif';
    ctx.fillStyle = '#1F2329';
    ctx.fillText('合计 ' + billsToExport.length + ' 笔', padding, summaryY + 22);
    const totalStr: string = '¥' + total.toFixed(2);
    ctx.fillStyle = '#D94838';
    ctx.fillText(totalStr, canvasWidth - padding - ctx.measureText(totalStr).width, summaryY + 22);
    // 截断说明 + 落款
    if (truncated) {
      ctx.font = '26px sans-serif';
      ctx.fillStyle = '#B3B9C0';
      ctx.fillText('明细超过 100 笔，长图仅展示前 100 笔，完整清单请用压缩包或 PDF', padding, summaryY + 88);
    }
    ctx.font = '26px sans-serif';
    ctx.fillStyle = '#B3B9C0';
    ctx.fillText('由乌鸡记账导出 · ' + dateStr, padding, summaryY + (truncated ? 136 : 88));
    // 导出 PNG：toDataURL → base64 解码 → 写文件
    const dataUrl: string = ctx.toDataURL('image/png');
    const base64: string = dataUrl.substring(dataUrl.indexOf(',') + 1);
    const bytes: Uint8Array = new util.Base64Helper().decodeSync(base64);
    const buffer: ArrayBuffer = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
    const fileName: string = this.exportTimestampName('报销单', '.png');
    const filePath: string = context.cacheDir + '/' + fileName;
    const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    fs.writeSync(file.fd, buffer);
    fs.closeSync(file);
    await this.shareExportedFile(filePath, fileName, '报销单长图导出');
  }

  // 报销包格式三：PDF 报销单（PDF Kit 离线生成：明细列表 + 小票附件页）
  private async exportExpensePackPdf(billsToExport: BillItem[]) {
    this.getUIContext().getPromptAction().showToast({ message: '正在生成 PDF…', duration: 2000 });
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const pageWidth: number = 595;   // A4 宽（pt）
    const pageHeight: number = 842;  // A4 高（pt）
    const marginLeft: number = 42;
    const doc: pdfService.PdfDocument = new pdfService.PdfDocument();
    doc.createDocument(pageWidth, pageHeight);
    let pageIndex: number = 0;
    let page: pdfService.PdfPage = doc.getPage(pageIndex);
    const titleStyle: pdfService.TextStyle = { textSize: 24, isBold: true, textColor: 0x1F2329 };
    const metaStyle: pdfService.TextStyle = { textSize: 10, textColor: 0x8A9099 };
    const headStyle: pdfService.TextStyle = { textSize: 11, textColor: 0x8A9099 };
    const rowStyle: pdfService.TextStyle = { textSize: 11, textColor: 0x1F2329 };
    const boldStyle: pdfService.TextStyle = { textSize: 12, isBold: true, textColor: 0x1F2329 };
    const totalStyle: pdfService.TextStyle = { textSize: 12, isBold: true, textColor: 0xD94838 };
    const d = new Date();
    const dateStr = d.getFullYear() + '-' +
      String(d.getMonth() + 1).padStart(2, '0') + '-' +
      String(d.getDate()).padStart(2, '0');
    // 标题 + 副标题 + 表头
    page.addTextObject('报销单', 262, 56, titleStyle);
    page.addTextObject(this.getLedgerNameById(this.currentLedgerId) + ' · 共 ' + billsToExport.length + ' 笔 · ' + dateStr,
      marginLeft, 88, metaStyle);
    page.addTextObject('日期', marginLeft, 118, headStyle);
    page.addTextObject('用途', marginLeft + 105, 118, headStyle);
    page.addTextObject('分类', marginLeft + 290, 118, headStyle);
    page.addTextObject('金额', pageWidth - 130, 118, headStyle);
    // 明细行（超出当前页自动换页）
    let y: number = 142;
    const rowStep: number = 18;
    let total: number = 0;
    for (let i = 0; i < billsToExport.length; i++) {
      const item: BillItem = billsToExport[i];
      total += item.amount;
      if (y > pageHeight - 50) {
        pageIndex += 1;
        page = doc.insertBlankPage(pageIndex, pageWidth, pageHeight);
        y = 56;
      }
      const dd = new Date(item.date);
      const itemDate: string = dd.getFullYear() + '-' +
        String(dd.getMonth() + 1).padStart(2, '0') + '-' +
        String(dd.getDate()).padStart(2, '0');
      page.addTextObject(itemDate, marginLeft, y, rowStyle);
      page.addTextObject(truncateText(item.name, 12), marginLeft + 105, y, rowStyle);
      page.addTextObject(truncateText(item.category, 8), marginLeft + 290, y, rowStyle);
      page.addTextObject('¥' + item.amount.toFixed(2), pageWidth - 130, y, rowStyle);
      y += rowStep;
    }
    // 合计
    if (y > pageHeight - 60) {
      pageIndex += 1;
      page = doc.insertBlankPage(pageIndex, pageWidth, pageHeight);
      y = 56;
    }
    page.addTextObject('合计 ' + billsToExport.length + ' 笔', marginLeft, y + 8, boldStyle);
    page.addTextObject('¥' + total.toFixed(2), pageWidth - 130, y + 8, totalStyle);
    // 小票附件页：3×3 宫格，等比缩放嵌入
    const photoPaths: string[] = [];
    billsToExport.forEach((item: BillItem) => {
      const pics: string[] = item.photoUris !== undefined ? item.photoUris : [];
      pics.forEach((uri: string) => {
        const p: string = sandboxPathFromUri(uri);
        if (p.length > 0 && fs.accessSync(p)) {
          photoPaths.push(p);
        }
      });
    });
    if (photoPaths.length > 0) {
      const attachTitleStyle: pdfService.TextStyle = { textSize: 16, isBold: true, textColor: 0x1F2329 };
      pageIndex += 1;
      page = doc.insertBlankPage(pageIndex, pageWidth, pageHeight);
      page.addTextObject('小票附件（' + photoPaths.length + ' 张）', marginLeft, 50, attachTitleStyle);
      const cellWidth: number = 160;
      const cellHeight: number = 220;
      const colGap: number = 26;
      const rowGap: number = 24;
      const perRow: number = 3;
      const perPage: number = 9;
      for (let k = 0; k < photoPaths.length; k++) {
        const slot: number = k % perPage;
        if (slot === 0 && k > 0) {
          pageIndex += 1;
          page = doc.insertBlankPage(pageIndex, pageWidth, pageHeight);
          page.addTextObject('小票附件（续）', marginLeft, 50, attachTitleStyle);
        }
        const col: number = slot % perRow;
        const row: number = Math.floor(slot / perRow);
        const cellX: number = marginLeft + col * (cellWidth + colGap);
        const cellY: number = 80 + row * (cellHeight + rowGap);
        // 读取图片真实尺寸，等比缩放到单元格内
        let drawW: number = cellWidth;
        let drawH: number = cellHeight;
        try {
          const source: image.ImageSource = image.createImageSource(photoPaths[k]);
          const info: image.ImageInfo = source.getImageInfoSync(0);
          source.release();
          const iw: number = info.size.width;
          const ih: number = info.size.height;
          if (iw > 0 && ih > 0) {
            const scale: number = Math.min(cellWidth / iw, cellHeight / ih);
            drawW = iw * scale;
            drawH = ih * scale;
          }
        } catch (e) {
          // 读取尺寸失败时按单元格尺寸放置
        }
        const drawX: number = cellX + (cellWidth - drawW) / 2;
        const drawY: number = cellY + (cellHeight - drawH) / 2;
        page.addImageObject(photoPaths[k], drawX, drawY, drawW, drawH);
      }
    }
    // 保存 + 分享
    const fileName: string = this.exportTimestampName('报销单', '.pdf');
    const filePath: string = context.cacheDir + '/' + fileName;
    const saved: boolean = doc.saveDocument(filePath);
    doc.releaseDocument();
    if (!saved) {
      this.getUIContext().getPromptAction().showToast({ message: 'PDF 生成失败，请重试', duration: 2000 });
      return;
    }
    await this.shareExportedFile(filePath, fileName, '报销单 PDF 导出');
  }

  private async exportBills(type: 'currentMonth' | 'all') {
    try {
      let billsToExport: BillItem[] = [];
      if (type === 'currentMonth') {
        billsToExport = this.homeBills().bills.slice();
      } else {
        billsToExport = [...this.bills];
      }

      if (billsToExport.length === 0) {
        this.getUIContext().getPromptAction().showToast({ message: '没有账单可导出', duration: 2000 });
        return;
      }

      billsToExport.sort((a, b) => a.date - b.date);

      // 完整列：资金来源、标签、已退款、订单号都要带上，
      // 否则用户导出再导入（换机、备份恢复）时会静默丢失这些字段
      let csvContent = '\uFEFF日期,类型,分类,用途,金额,账本,资金来源,标签,已退款,订单号,业务类型,转入账户,往来对象,仅登记,分账编号,时间戳\n';
      for (let item of billsToExport) {
        const d = new Date(item.date);
        const dateStr = d.getFullYear() + '-' +
          String(d.getMonth() + 1).padStart(2, '0') + '-' +
          String(d.getDate()).padStart(2, '0');
        const typeStr = item.type === '收入' ? '收入' : '支出';
        const tagStr: string = item.tags !== undefined ? item.tags.join(';') : '';
        const refundStr: string =
          (item.refundAmount !== undefined && item.refundAmount > 0) ? item.refundAmount.toFixed(2) : '0.00';
        const orderStr: string = item.orderNo !== undefined ? item.orderNo : '';
        csvContent += dateStr + ',' + typeStr + ',' + escapeCsvField(item.category) + ',' +
          escapeCsvField(item.name) + ',' + item.amount.toFixed(2) + ',' +
          escapeCsvField(this.getLedgerNameById(item.ledgerId)) + ',' +
          escapeCsvField(item.source) + ',' + escapeCsvField(tagStr) + ',' +
          refundStr + ',' + escapeCsvField(orderStr) + ',' +
          escapeCsvField(normalizeTxn(item.type, item.txnType)) + ',' +
          escapeCsvField(item.transferTo || '') + ',' + escapeCsvField(item.counterparty || '') + ',' +
          (item.noBalanceEffect ? '1' : '0') + ',' + (item.splitId ? item.splitId.toString() : '') + ',' +
          item.date.toString() + '\n';
      }

      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const cacheDir = context.cacheDir;
      const fileName = '账单导出_' + new Date().toISOString().slice(0, 10) + '.csv';
      const filePath = cacheDir + '/' + fileName;

      const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, csvContent);
      fs.closeSync(file);

      const uri = fileUri.getUriFromPath(filePath);

      const csvUtd = utd.getUniformDataTypeByFilenameExtension('.csv');
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: csvUtd,
        uri: uri,
        title: fileName,
        description: '账单导出'
      });

      const shareController: systemShare.ShareController = new systemShare.ShareController(shareData);
      await shareController.show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DEFAULT
      });

    } catch (e) {
      const error = e as BusinessError;
      console.error('导出失败: code=' + error.code + ', message=' + error.message);
      this.getUIContext().getPromptAction().showToast({ message: '导出失败，请重试', duration: 2000 });
    }
  }

  // 数据备份（导出到缓存目录，然后分享）
  private async exportData() {
    try {
      await this.pendingAssets;
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const billsData = await prefs.get('bills_key', '[]') as string;
      const assetData = await prefs.get('asset_categories', '[]') as string;
      const ledgersData = await prefs.get('ledgers_key', '[]') as string;
      const recurringData = await prefs.get('recurring_bills', '[]') as string;

      const campusRaw = prefs.getSync(CAMPUS_PLAN_KEY, '') as string;
      const monthlyRaw = prefs.getSync('budget', '') as string;
      const backupData: BackupData = {
        version: '1.3',
        expected: JSON.parse(prefs.getSync(EXPECTED_KEY, '[]') as string) as ExpectedIncome[],
        reimbursements: JSON.parse(prefs.getSync(REIMBURSE_KEY, '[]') as string) as ReimburseItem[],
        splits: JSON.parse(prefs.getSync(SPLIT_KEY, '[]') as string) as SplitRecord[],
        goals: JSON.parse(prefs.getSync('saving_goals', '[]') as string) as SavingGoal[],
        credits: JSON.parse(prefs.getSync('credit_accounts', '[]') as string) as CreditAccount[],
        campusBudget: readBudget(campusRaw),
        monthlyBudgets: JSON.parse(monthlyRaw || '{}') as Record<string, number>,
        exportTime: new Date().toISOString(),
        bills: JSON.parse(billsData),
        assets: JSON.parse(assetData),
        ledgers: JSON.parse(ledgersData) as LedgerItem[],
        recurring: JSON.parse(recurringData) as RecurringBill[]
      };

      const jsonStr: string = JSON.stringify(backupData, null, 2);
      const fileName: string = `乌鸡记账_备份_${new Date().toISOString().slice(0,10)}.json`;
      const cacheDir: string = context.cacheDir;
      const filePath: string = `${cacheDir}/${fileName}`;

      const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.writeSync(file.fd, jsonStr);
      fs.closeSync(file);

      const uri = fileUri.getUriFromPath(filePath);
      const csvUtd = utd.getUniformDataTypeByFilenameExtension('.json');
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: csvUtd,
        uri: uri,
        title: fileName,
        description: '含账单、账户、校园往来和生活费计划，请妥善保管'
      });
      const shareController: systemShare.ShareController = new systemShare.ShareController(shareData);
      await shareController.show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DEFAULT
      });

      this.getUIContext().getPromptAction().showToast({ message: '备份文件已分享', duration: 2000 });
    } catch (error) {
      const err = error as BusinessError;
      if (err.code === 0) {
        return;
      }
      console.error('备份数据失败', err);
      this.getUIContext().getPromptAction().showToast({ message: '备份失败', duration: 2000 });
    }
  }

  // 数据恢复（导入）
  private validBackup(data: BackupData): boolean {
    if (!data.bills.every((b: BillItem) => b && typeof b.name === 'string' && Number.isFinite(b.id) &&
      Number.isFinite(b.date) && Number.isFinite(b.amount) && (b.type === '收入' || b.type === '支出')) ||
      !data.assets.every((a: AssetCategory) => a && typeof a.name === 'string' && Number.isFinite(a.amount))) return false;
    if (data.ledgers !== undefined && !Array.isArray(data.ledgers)) return false;
    if (data.recurring !== undefined && !Array.isArray(data.recurring)) return false;
    if (data.expected !== undefined && (!Array.isArray(data.expected) ||
      !data.expected.every((e: ExpectedIncome) => e && Number.isFinite(e.id) && Number.isFinite(e.amount) &&
        e.amount > 0 && typeof e.name === 'string' && typeof e.source === 'string'))) return false;
    if (data.reimbursements !== undefined && (!Array.isArray(data.reimbursements) ||
      !data.reimbursements.every((r: ReimburseItem) => r && Number.isFinite(r.id) && Number.isFinite(r.amount) &&
        typeof r.name === 'string' && typeof r.source === 'string' && Number.isFinite(r.doneAmount) &&
        (r.status === 'done' || r.status === 'pending')))) return false;
    if (data.splits !== undefined && (!Array.isArray(data.splits) ||
      !data.splits.every((r: SplitRecord) => r && Number.isFinite(r.id) && Number.isFinite(r.total) &&
        typeof r.payer === 'string' && Array.isArray(r.members) && r.members.every(m => m &&
          typeof m.name === 'string' && Number.isFinite(m.share) && Number.isFinite(m.paid))))) return false;
    if (data.goals !== undefined && (!Array.isArray(data.goals) ||
      !data.goals.every((g: SavingGoal) => g && Number.isFinite(g.id) && typeof g.name === 'string' &&
        Number.isFinite(g.target) && Number.isFinite(g.saved) && (g.records === undefined || Array.isArray(g.records))))) return false;
    if (data.credits !== undefined && (!Array.isArray(data.credits) ||
      !data.credits.every((c: CreditAccount) => c && typeof c.name === 'string' && Number.isFinite(c.debt)))) return false;
    return true;
  }

  private async importData() {
    try {
      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker();
      const options: picker.DocumentSelectOptions = {
        fileSuffixFilters: ['json']
      };
      const uris: Array<string> = await documentPicker.select(options);

      if (!uris || uris.length === 0) {
        return;
      }

      const uri: string = uris[0];
      const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(file.fd);
      const buffer = new ArrayBuffer(stat.size);
      fs.readSync(file.fd, buffer);
      fs.closeSync(file);

      // 安全转换 ArrayBuffer 为字符串
      const decoder: util.TextDecoder = new util.TextDecoder('utf-8');
      const content: string = decoder.decode(new Uint8Array(buffer));

      const backupData: BackupData = JSON.parse(content);

      // 校验数据
      if (!backupData.bills || !Array.isArray(backupData.bills) ||
        !backupData.assets || !Array.isArray(backupData.assets)) {
        this.getUIContext().getPromptAction().showToast({ message: '无效的备份文件', duration: 2000 });
        return;
      }

      if (!this.validBackup(backupData)) {
        this.getUIContext().getPromptAction().showToast({ message: '备份中存在无效的账单、账户或计划记录，未恢复数据' });
        return;
      }
      const restoredPlan = backupData.campusBudget === undefined ? undefined :
        readBudget(JSON.stringify(backupData.campusBudget));
      const months = backupData.monthlyBudgets;
      if (months !== undefined && (!months || typeof months !== 'object' || Array.isArray(months) ||
        !Object.keys(months).every((key: string) => Number.isFinite(months[key]) && months[key] >= 0))) {
        this.getUIContext().getPromptAction().showToast({ message: '备份中的月预算无效' });
        return;
      }
      const result = await this.getUIContext().getPromptAction().showDialog({
        title: '确认恢复数据',
        message: '将覆盖当前账单和资金账户。' +
          (restoredPlan ? '生活费计划和周预算将一并恢复。' : '旧备份未含生活费计划，请核对现有计划。') +
          (months !== undefined ? '月预算将一并恢复。' : '') +
          '备份内的账本、周期账单、信用账户、存钱目标、分账、预期收入及报销将覆盖本机对应数据，未包含的项目保留。',
        buttons: [
          { text: '取消', color: $r('app.color.text_secondary') },
          { text: '确定恢复', color: '#FF6B6B' }
        ]
      });

      if (result.index !== 1) {
        return;
      }

      await this.pendingAssets;
      // 写入数据（旧版本备份无 ledgers 字段时保留现有账本配置）
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const changes: StoreChange[] = [
        { key: 'bills_key', value: JSON.stringify(backupData.bills) },
        { key: 'asset_categories', value: JSON.stringify(backupData.assets) }
      ];
      if (restoredPlan) changes.push({ key: CAMPUS_PLAN_KEY, value: JSON.stringify(restoredPlan) });
      if (months !== undefined) changes.push({ key: 'budget', value: JSON.stringify(months) });
      if (backupData.ledgers?.length) changes.push({ key: 'ledgers_key', value: JSON.stringify(backupData.ledgers) });
      if (backupData.recurring) changes.push({ key: 'recurring_bills', value: JSON.stringify(backupData.recurring) });
      if (backupData.expected) changes.push({ key: EXPECTED_KEY, value: JSON.stringify(backupData.expected) });
      if (backupData.reimbursements) changes.push({ key: REIMBURSE_KEY, value: JSON.stringify(backupData.reimbursements) });
      if (backupData.splits) changes.push({ key: SPLIT_KEY, value: JSON.stringify(backupData.splits) });
      if (backupData.goals) changes.push({ key: 'saving_goals', value: JSON.stringify(backupData.goals) });
      if (backupData.credits) changes.push({ key: 'credit_accounts', value: JSON.stringify(backupData.credits) });
      await commitStrings(prefs, changes);

      // 重新加载数据（含账本迁移：导入账单缺 ledgerId 时归入默认账本）
      await this.initLedgerData();
      this.migrateOldBills();
      await this.loadTotalAsset();
      this.initialPlanLoaded = false;
      AppStorage.setOrCreate('shouldRefreshWealth', (AppStorage.get<number>('shouldRefreshWealth') || 0) + 1);
      await this.loadCampusBudget();
      await this.loadReminderData();
      this.budgetRevision++;
      this.refreshKey++;

      this.getUIContext().getPromptAction().showToast({ message: `恢复成功，共 ${backupData.bills.length} 条账单`, duration: 2000 });
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      if (err.code === 0) {
        // 用户取消选择
        return;
      }
      console.error('恢复数据失败', err);
      let msg: string = '恢复失败：' + (err.message || '未知错误');
      if (err.message && err.message.includes('JSON')) {
        msg = '备份文件格式损坏，请检查文件内容';
      }
      this.getUIContext().getPromptAction().showToast({ message: msg, duration: 3000 });
    }
  }

  // 「我的」页导入账单入口：选择导入微信账单还是支付宝账单
  chooseImportSource() {
    this.getUIContext().getPromptAction().showActionMenu({
      title: '选择账单来源',
      buttons: [
        { text: '微信账单（Excel）', color: this.brandMain },
        { text: '支付宝账单（CSV）', color: this.brandMain },
        { text: '取消', color: $r('app.color.text_secondary') }
      ]
    }).then((result: promptAction.ActionMenuSuccessResponse) => {
      if (result.index === 0) {
        this.importBillsFromFile('wechat');
      } else if (result.index === 1) {
        this.importBillsFromFile('alipay');
      }
    }).catch(() => {
    });
  }

  // 导入账单：'wechat' 微信账单（Excel）| 'alipay' 支付宝账单（CSV，GBK 编码）
  async importBillsFromFile(format: string) {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;

    try {
      const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker();
      const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      options.fileSuffixFilters = format === 'alipay' ? ['csv'] : ['xlsx', 'xls'];
      const uris: Array<string> = await documentPicker.select(options);

      if (!uris || uris.length === 0) {
        this.isLoading = false;
        return;
      }

      if (this.loadingDialogController) {
        this.loadingDialogController.open();
      }

      const startTime: number = Date.now();

      setTimeout(async () => {
        try {
          const uri: string = uris[0];
          const file: fs.File = fs.openSync(uri, fs.OpenMode.READ_ONLY);
          const stat: fs.Stat = fs.statSync(file.fd);
          const fileContent: ArrayBuffer = new ArrayBuffer(stat.size);
          fs.readSync(file.fd, fileContent);
          fs.closeSync(file);

          // 组装 worker 参数：账本摘要 + 既有账单 JSON（@State 数组先 stringify 成普通数据再跨线程传输）
          const ledgerBriefs: Array<LedgerBrief> = this.ledgers.map((lg: LedgerItem): LedgerBrief => {
            const brief: LedgerBrief = {
              id: lg.id,
              name: lg.name,
              categories: [...lg.categories]
            };
            return brief;
          });
          const existingBillsJson: string = JSON.stringify(this.bills);

          // 退款记录用于重复导入时的幂等（已抵扣过的退款不重复抵扣）
          const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
          let refundRecordsJson: string = '[]';
          let prefs: dataPreferences.Preferences | undefined = undefined;
          if (context) {
            prefs = await dataPreferences.getPreferences(context, 'bill_data');
            refundRecordsJson = await prefs.get('refund_records', '[]') as string;
          }

          // 文件解析、查重、分类匹配、账单组装、合并序列化全部在 taskpool 线程完成，
          // 主线程只做文件读取和落盘，账单量大时加载动画不再卡顿
          const result: ImportWorkerResult = await taskpool.execute(importBillsInWorker,
            fileContent, format, existingBillsJson, ledgerBriefs, [...CATEGORIES], this.currentLedgerId, DEFAULT_LEDGER_ID, refundRecordsJson
          ) as ImportWorkerResult;
          const importedCount: number = result.importedCount;

          // 导入的账单不同步改动资金账户余额（有意如此）：
          // 导入的是历史流水，而资产账户余额代表"当下"的实有金额，
          // 用户手动设置余额时通常已经包含了这些历史交易，再扣一遍会重复计算
          const updates = new Map<number, ExistingBillUpdate>();
          for (const update of result.existingUpdates) {
            updates.set(update.id, update);
          }
          const prior = updates.size === 0 ? this.bills : this.bills.map((bill: BillItem): BillItem => {
            const update = updates.get(bill.id);
            if (!update) return bill;
            const updated: BillItem = {
              id: bill.id,
              name: bill.name,
              amount: update.amount,
              type: bill.type,
              date: bill.date,
              category: bill.category,
              source: bill.source,
              tags: bill.tags,
              ledgerId: bill.ledgerId,
              recurringKey: bill.recurringKey,
              photoUris: bill.photoUris,
              refundAmount: update.refundAmount,
              originalAmount: update.originalAmount,
              orderNo: bill.orderNo,
              locationName: bill.locationName,
              txnType: bill.txnType, transferTo: bill.transferTo, counterparty: bill.counterparty,
              splitId: bill.splitId, noBalanceEffect: bill.noBalanceEffect, linkedBillId: bill.linkedBillId
            };
            return updated;
          });
          this.bills = prior.concat(result.newBills);
          this.refreshKey++;
          // 导入的 id 可能远大于此前分配过的主键，重算水位防止后续记账撞号
          this.refreshBillIdWatermark();

          // 直接写入 worker 序列化好的合并结果，避免主线程再对大数组做 JSON.stringify
          if (prefs) {
            await prefs.put('bills_key', result.mergedJson);
            await prefs.put('refund_records', result.refundRecordsJson);
            await prefs.flush();
            this.refreshWidgetCards();
            console.info('✅ 账单已保存到 Preferences，共 ' + this.bills.length + ' 条');
          } else {
            await this.saveBillsToPreferences();
          }

          const elapsed: number = Date.now() - startTime;
          const minDisplayTime: number = 500;

          const finishImport = () => {
            if (this.loadingDialogController) {
              this.loadingDialogController.close();
            }
            this.isLoading = false;
            let toastMsg: string = `导入成功，共导入 ${importedCount} 条账单`;
            if (result.refundNettedCount > 0) {
              toastMsg += `，退款抵扣 ${result.refundNettedCount} 笔`;
            }
            if (result.refundUnmatchedCount > 0) {
              toastMsg += `，${result.refundUnmatchedCount} 笔退款未匹配到原账单`;
            }
            this.getUIContext().getPromptAction().showToast({
              message: toastMsg,
              duration: 2000
            });
          };

          if (elapsed < minDisplayTime) {
            setTimeout(finishImport, minDisplayTime - elapsed);
          } else {
            finishImport();
          }

        } catch (error) {
          if (this.loadingDialogController) {
            this.loadingDialogController.close();
          }
          this.isLoading = false;
          const err: BusinessError = error as BusinessError;
          console.error('导入失败: ' + err.message);
          this.getUIContext().getPromptAction().showToast({ message: '导入失败: ' + err.message, duration: 2000 });
        }
      }, 50);

    } catch (error) {
      if (this.loadingDialogController) {
        this.loadingDialogController.close();
      }
      this.isLoading = false;
      const err: BusinessError = error as BusinessError;
      console.error('导入失败: ' + err.message);
      this.getUIContext().getPromptAction().showToast({ message: '导入失败: ' + err.message, duration: 2000 });
    }
  }

  // 显示删除确认弹窗
  showDeleteConfirmDialog() {
    const billsToDelete: BillItem[] = this.getBillViewBills();
    if (billsToDelete.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '当前没有可删除的账单', duration: 1500 });
      return;
    }

    this.getUIContext().getPromptAction().showDialog({
      title: '确认删除',
      message: `将删除当前筛选条件下的 ${billsToDelete.length} 条账单，删除后可在回收站恢复，确定吗？`,
      buttons: [
        {
          text: '取消',
          color: $r('app.color.text_secondary')
        },
        {
          text: '删除',
          color: $r('app.color.expense_red')
        }
      ]
    }).then((result: DialogResult) => {
      if (result.index === 1) {
        this.executeBatchDelete(billsToDelete);
      }
    }).catch(() => {});
  }

  async executeBatchDelete(billsToDelete: BillItem[]): Promise<void> {
    if (!await this.moveToRecycleBin(billsToDelete)) return;
    this.getUIContext().getPromptAction().showToast({
      message: `已移入回收站 ${billsToDelete.length} 条账单`,
      duration: 1500
    });
  }

  // ---------- 打开弹窗 ----------
  // presetAmount：可选预填金额（剪贴板识别到金额后带值打开）
  private addFromBillView(): void {
    const selected = this.billViewMode === 'list' && this.billFilterRangeActive() &&
      this.billFilterDateStart === this.billFilterDateEnd && this.billFilterDateStart !== this.planDay;
    this.openAddDialog('', '', '', selected ? this.billFilterDateStart : 0);
  }

  openAddDialog(presetAmount?: string, scene: string = '', category: string = '', day: number = 0) {
    this.savedInSheet = false;
    this.addPresetDay = day;
    this.addScene = scene;
    this.addSceneCategory = category;
    // 半模态弹层：内容随 sheet 显隐构建/销毁，分类列表每次打开都是当前账本的
    this.addPresetAmount = presetAmount !== undefined ? presetAmount : '';
    this.showActionSheet = true;
  }

  openEditDialog(bill: BillItem) {
    // 半模态弹层：与记一笔一致，内容随 sheet 显隐构建/销毁
    this.editSheetBill = bill;
    this.showEditSheet = true;
  }

  private openBillDetail(bill: BillItem): void {
    if (this.showDetailSheet) return;
    this.detailSheetBill = bill;
    this.showDetailSheet = true;
  }

  @Builder
  BillDetailBuilder() {
    if (this.detailSheetBill !== null) {
      BillDetailSheet({
        bill: this.detailSheetBill,
        onEdit: () => {
          this.editAfterDetail = true;
          this.showDetailSheet = false;
        }
      })
    }
  }

  private onDetailSheetGone(): void {
    const bill = this.detailSheetBill;
    this.detailSheetBill = null;
    if (!this.editAfterDetail) return;
    this.editAfterDetail = false;
    if (bill && this.pageVisible && !this.isPrivacyLocked) this.openEditDialog(bill);
  }

  @Builder
  ExportSheetBuilder() {
    Column({ space: 12 }) {
      Text('导出账单').fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary')).padding({ right: 44 }).constraintSize({ minHeight: 36 })
      Text('选择导出范围').fontSize(14).fontColor($r('app.color.text_secondary'))
      Button('导出当月账单').height(48).width('100%').backgroundColor(this.brandDeep).fontColor(Color.White)
        .onClick(() => { this.selectExportScope('currentMonth'); })
      Button('导出全部账单').height(48).width('100%')
        .backgroundColor($r('app.color.category_btn_bg')).fontColor($r('app.color.text_primary'))
        .onClick(() => { this.selectExportScope('all'); })
      Button('取消', { buttonStyle: ButtonStyleMode.TEXTUAL }).height(44).width('100%')
        .fontColor($r('app.color.text_secondary')).onClick(() => { this.showExportSheet = false; })
    }.alignItems(HorizontalAlign.Start).width('100%')
      .padding({ left: 22, right: 22, top: 20, bottom: 20 })
  }

  private selectExportScope(scope: 'currentMonth' | 'all'): void {
    if (!this.showExportSheet || this.exportScope !== null) return;
    this.exportScope = scope;
    this.showExportSheet = false;
  }

  private onExportSheetGone(): void {
    const scope = this.exportScope;
    this.exportScope = null;
    if (scope && this.pageVisible && !this.isPrivacyLocked) this.exportBills(scope);
  }

  openSetBudgetDialog() {
    const key = this.budgetKey();
    this.setBudgetDialogController = new CustomDialogController({
      builder: SetBudgetDialog({
        currentBudget: this.budget,
        periodLabel: this.currentYear + '年' + this.currentMonth + '月 · ' + this.getCurrentLedger().name,
        onConfirm: (amount: number): Promise<boolean> => this.saveBudget(amount, key)
      }),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      customStyle: true,
      maskColor: 'rgba(0, 0, 0, 0.4)',
      openAnimation: this.dialogOpenAnimation,
      closeAnimation: this.dialogCloseAnimation
    });
    this.setBudgetDialogController.open();
  }

  // ---------- 图表 ----------
  private categoryChartHeight(): number {
    return this.isWideScreen ? 280 : 152;
  }

  drawPieChart() {
    if (!this.canvasCtx) return;
    const ctx = this.canvasCtx;
    const palette = getChartPalette(this.currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    const data = this.statLegendStats;
    const totalExpense = this.statSummaryExpense;

    const canvasWidth = this.pieCanvasWidth || 300;
    const canvasHeight = this.categoryChartHeight();
    const centerX = canvasWidth / 2;
    const centerY = canvasHeight / 2;
    const radius = Math.max(0, Math.min(canvasWidth, canvasHeight) / 2 - (this.isWideScreen ? 20 : 6));
    const innerRadius = this.isWideScreen ? 0 : radius * 0.68;

    ctx.clearRect(0, 0, canvasWidth, canvasHeight);

    if (totalExpense === 0) {
      ctx.font = '42px sans-serif';
      ctx.fillStyle = palette.textLight;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('该时段暂无支出', centerX, centerY);
      return;
    }

    let startAngle = -Math.PI / 2;
    for (let i = 0; i < data.length; i++) {
      const item = data[i];
      // 入场动画：扇形角度乘以揭示进度，饼图随进度顺时针扫入
      const sliceAngle = (item.total / totalExpense) * 2 * Math.PI * this.statRevealProgress;
      ctx.beginPath();
      if (innerRadius === 0) {
        ctx.moveTo(centerX, centerY);
      }
      ctx.arc(centerX, centerY, radius, startAngle, startAngle + sliceAngle);
      if (innerRadius > 0) {
        ctx.arc(centerX, centerY, innerRadius, startAngle + sliceAngle, startAngle, true);
      }
      ctx.closePath();
      ctx.fillStyle = item.color;
      ctx.fill();
      // 只有一个类别时无需分隔线，避免完整圆环出现白缝。
      if (data.length > 1) {
        ctx.strokeStyle = palette.cardBg;
        ctx.lineWidth = 2;
        ctx.stroke();
      }
      startAngle += sliceAngle;
    }
  }

  drawTrendChart() {
    if (!this.trendCanvasCtx) return;
    const ctx = this.trendCanvasCtx;
    const palette = getChartPalette(this.currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    const data = this.statTrendPoints;

    let canvasWidth = this.trendCanvasWidth;
    if (canvasWidth <= 0) {
      canvasWidth = 400;
    }
    const canvasHeight = 200;

    const hasData = data.some(d => d.amount > 0);
    if (!hasData) {
      ctx.clearRect(0, 0, canvasWidth, canvasHeight);
      ctx.font = '24px sans-serif';
      ctx.fillStyle = palette.textLight;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('该时段暂无支出数据', canvasWidth / 2, canvasHeight / 2);
      return;
    }

    const maxAmount = Math.max(4, Math.ceil(Math.max(...data.map(d => d.amount), 0) / 4) * 4);
    const padding: Padding = { top: 20, bottom: 36, left: 32, right: 10 };
    const chartWidth = canvasWidth - padding.left - padding.right;
    const chartHeight = canvasHeight - padding.top - padding.bottom;

    const getX = (index: number) => padding.left + (data.length === 1 ? 0.5 : index / (data.length - 1)) * chartWidth;
    const getY = (amount: number) => padding.top + chartHeight - (amount / maxAmount) * chartHeight;

    ctx.clearRect(0, 0, canvasWidth, canvasHeight);

    ctx.strokeStyle = palette.grid;
    ctx.lineWidth = 1.5;
    for (let i = 0; i <= 4; i++) {
      const y = padding.top + (i / 4) * chartHeight;
      ctx.beginPath();
      ctx.moveTo(padding.left, y);
      ctx.lineTo(canvasWidth - padding.right, y);
      ctx.stroke();
    }

    for (let i = 0; i <= 4; i++) {
      const y = padding.top + (i / 4) * chartHeight;
      ctx.fillStyle = palette.text;
      ctx.font = 'bold 26px sans-serif';
      ctx.textAlign = 'right';
      ctx.textBaseline = 'middle';
      const label = Math.round(maxAmount - (i / 4) * maxAmount);
      ctx.fillText('¥' + label, padding.left - 8, y);
    }

    const points: Point[] = [];
    for (let i = 0; i < data.length; i++) {
      points.push({ x: getX(i), y: getY(data[i].amount) } as Point);
    }

    // 入场动画：按揭示进度从左向右裁剪折线/面积/数据点（进度 1 时完整显示）
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, padding.left + this.statRevealProgress * (chartWidth + padding.right), canvasHeight);
    ctx.clip();

    ctx.beginPath();
    ctx.moveTo(points[0].x, points[0].y);
    for (let i = 1; i < points.length; i++) {
      ctx.lineTo(points[i].x, points[i].y);
    }
    ctx.strokeStyle = '#FF6B6B';
    ctx.lineWidth = 3;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(points[0].x, chartHeight + padding.top);
    ctx.lineTo(points[0].x, points[0].y);
    for (let i = 1; i < points.length; i++) {
      ctx.lineTo(points[i].x, points[i].y);
    }
    ctx.lineTo(points[points.length - 1].x, chartHeight + padding.top);
    ctx.closePath();

    const gradient = ctx.createLinearGradient(0, padding.top, 0, chartHeight + padding.top);
    gradient.addColorStop(0, 'rgba(255, 107, 107, 0.15)');
    gradient.addColorStop(1, 'rgba(255, 107, 107, 0.01)');
    ctx.fillStyle = gradient;
    ctx.fill();

    for (let i = 0; i < data.length; i++) {
      if (data[i].amount === 0) continue;
      const x = getX(i);
      const y = getY(data[i].amount);
      ctx.beginPath();
      ctx.arc(x, y, 6, 0, Math.PI * 2);
      ctx.fillStyle = palette.cardBg;
      ctx.fill();
      ctx.strokeStyle = '#FF6B6B';
      ctx.lineWidth = 2.5;
      ctx.stroke();
    }
    ctx.restore();

    const labelStep = data.length <= 8 ? 1 : Math.max(3, Math.floor(data.length / 6));
    for (let i = 0; i < data.length; i += labelStep) {
      const x = getX(i);
      ctx.fillStyle = palette.text;
      ctx.font = 'bold 26px sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'top';
      ctx.fillText(data[i].label, x, chartHeight + padding.top + 8);
    }
  }

  private hasYearExpenses(): boolean {
    return this.statYearAmounts.some((amount: number) => amount > 0);
  }

  // 绘制年度支出趋势图（柱状图）
  drawYearlyTrendChart() {
    if (!this.yearCanvasCtx || !this.hasYearExpenses()) return;
    const ctx = this.yearCanvasCtx;
    const palette = getChartPalette(this.currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    const monthlyData = this.statYearAmounts;
    const maxAmount = Math.max(4, Math.ceil(Math.max(...monthlyData, 0) / 4) * 4);

    const padding: Padding = { top: 20, bottom: 36, left: 32, right: 10 };
    const canvasWidth = this.yearCanvasWidth || 400;
    const canvasHeight = 200;
    const chartWidth = canvasWidth - padding.left - padding.right;
    const chartHeight = canvasHeight - padding.top - padding.bottom;

    ctx.clearRect(0, 0, canvasWidth, canvasHeight);

    ctx.strokeStyle = palette.grid;
    ctx.lineWidth = 1.5;
    for (let i = 0; i <= 4; i++) {
      const y = padding.top + (i / 4) * chartHeight;
      ctx.beginPath();
      ctx.moveTo(padding.left, y);
      ctx.lineTo(canvasWidth - padding.right, y);
      ctx.stroke();
    }

    ctx.fillStyle = palette.text;
    ctx.font = 'bold 26px sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';
    for (let i = 0; i <= 4; i++) {
      const y = padding.top + (i / 4) * chartHeight;
      const label = Math.round(maxAmount - (i / 4) * maxAmount);
      ctx.fillText('¥' + label, padding.left - 8, y);
    }

    const barWidth = chartWidth / 12 * 0.6;
    for (let i = 0; i < 12; i++) {
      const x = padding.left + (i / 12) * chartWidth + (chartWidth / 12 - barWidth) / 2;
      const barHeight = (monthlyData[i] / maxAmount) * chartHeight * this.statRevealProgress;
      const y = padding.top + chartHeight - barHeight;

      ctx.fillStyle = monthlyData[i] > 0 ? this.brandMain : palette.track;
      ctx.beginPath();
      ctx.roundRect(x, y, barWidth, barHeight, [2, 2, 0, 0]);
      ctx.fill();

      ctx.fillStyle = palette.text;
      ctx.font = 'bold 26px sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'top';
      const labelX = padding.left + (i / 12) * chartWidth + chartWidth / 12 / 2;
      ctx.fillText((i + 1) + '月', labelX, padding.top + chartHeight + 8);
    }
  }

  // 每帧只绘制已经汇总的图表数据。
  private statRevealAnimator: AnimatorResult | null = null;

  stopStatReveal(): void {
    const animator = this.statRevealAnimator;
    this.statRevealAnimator = null;
    animator?.cancel();
    this.statRevealProgress = 1;
  }

  playStatReveal() {
    this.stopStatReveal();
    if (!this.statLegendStats.length && !this.hasYearExpenses()) return;
    this.statRevealProgress = 0;
    this.drawStatCharts();
    try {
      const options: AnimatorOptions = {
        duration: 480,
        easing: 'fast-out-slow-in',
        delay: 0,
        fill: 'forwards',
        direction: 'normal',
        iterations: 1,
        begin: 0,
        end: 1
      };
      const result: AnimatorResult = this.getUIContext().createAnimator(options);
      result.onFrame = (value: number) => {
        if (this.statRevealAnimator !== result) return;
        this.statRevealProgress = value;
        this.drawStatCharts();
      };
      result.onFinish = () => {
        if (this.statRevealAnimator !== result) return;
        this.statRevealProgress = 1;
        this.statRevealAnimator = null;
        this.drawStatCharts();
      };
      this.statRevealAnimator = result;
      result.play();
    } catch (e) {
      // 帧动画创建失败时直接完成揭示，保证图表可用
      this.stopStatReveal();
      this.drawStatCharts();
    }
  }

  // 揭示进度逐帧回调：重绘三个图表实现扫入/揭示/长高动画
  drawStatCharts() {
    if (this.currentTabIndex !== 1 || !this.pageVisible || !this.navBarVisible) return;
    if (this.statLegendStats.length) {
      this.drawPieChart();
      this.drawTrendChart();
    }
    this.drawYearlyTrendChart();
  }

  // ---------- 数据迁移 ----------
  migrateOldData() {
    let needUpdate = false;
    this.bills.forEach(item => {
      if (item.date === undefined) {
        needUpdate = true;
        item.date = item.id;
      }
      if (item.category === undefined) {
        needUpdate = true;
        item.category = '其他';
      }
      if (!item.source) {
        needUpdate = true;
        item.source = '现金';
      }
    });
    if (needUpdate) {
      this.saveBillsToPreferences();
    }
  }

  private refreshPlanStats(): void {
    this.planStats = planActivity(this.bills, this.campus, this.currentLedgerId, DEFAULT_LEDGER_ID, this.planDay);
  }

  private currentCash(): CashSummary {
    return cashSummary(this.campus.cycle, this.planAccounts, this.reminderCredits, this.planDay, this.planStats.sinceNet);
  }

  private async loadCampusBudget(): Promise<void> {
    const readVersion = ++this.planReadVersion;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const raw = await prefs.get(CAMPUS_PLAN_KEY, '') as string;
      if (readVersion !== this.planReadVersion || this.writingPlan) return;
      this.campus = readBudget(raw);
      if (!this.initialPlanLoaded) {
        this.planView = this.campus.cycle.payday ? 'cash' :
          (this.campus.weekly.length ? 'week' : ((prefs.getSync('budget', '') as string).length ? 'month' : 'cash'));
      }
      this.initialPlanLoaded = true;
      this.refreshPlanStats();
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '读取生活费计划失败，请核对数据' });
    }
  }

  private async storeCampusBudget(next: CampusBudget): Promise<boolean> {
    if (this.writingPlan) return false;
    this.writingPlan = true;
    this.planReadVersion++;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const raw = JSON.stringify(next);
      const checked = readBudget(raw);
      const before = prefs.getSync(CAMPUS_PLAN_KEY, '') as string;
      prefs.putSync(CAMPUS_PLAN_KEY, raw);
      try {
        await prefs.flush();
      } catch (error) {
        prefs.putSync(CAMPUS_PLAN_KEY, before);
        return false;
      }
      this.campus = checked;
      this.initialPlanLoaded = true;
      this.refreshPlanStats();
      this.planView = this.editingWeekly ? 'week' : (checked.cycle.payday ? 'cash' : 'month');
      return true;
    } catch (error) {
      return false;
    } finally {
      this.writingPlan = false;
    }
  }

  private openPlanner(weekly: boolean): void {
    if (this.writingPlan || this.showPlanner) return;
    hapticTick();
    this.editingWeekly = weekly;
    this.showPlanner = true;
  }

  @Builder
  PlannerSheet() {
    BudgetPlannerSheet({
      original: this.campus, activity: this.planStats, accounts: this.planAccounts,
      credits: this.reminderCredits, categories: this.getCurrentLedgerCategories(),
      ledgerId: this.currentLedgerId, ledgerName: this.getCurrentLedger().name, weekly: this.editingWeekly,
      commit: (next: CampusBudget): Promise<boolean> => this.storeCampusBudget(next),
      close: () => { this.showPlanner = false; }
    })
  }

  // 首页三视图：改用系统 TabSegmentButtonV2（内置滑块动效、无障碍语义与按压反馈）
  private planSegmentItems: SegmentButtonV2ItemOptions[] = [
    { text: '到账前' },
    { text: '本周支出' },
    { text: '月预算' }
  ];

  private summaryItems: SegmentButtonV2ItemOptions[] = [{ text: '支出' }, { text: '收入' }];
  private themeItems: SegmentButtonV2ItemOptions[] = [{ text: '浅色' }, { text: '深色' }, { text: '跟随系统' }];

  // 适老字号三档：同样使用系统分段控件
  private fontScaleItems: SegmentButtonV2ItemOptions[] = [
    { text: '标准' },
    { text: '大' },
    { text: '特大' }
  ];

  // 账单视图：列表 / 日历（系统图标分段）
  private billViewItems: SegmentButtonV2ItemOptions[] = [
    { symbol: $r('sys.symbol.list_bullet') },
    { symbol: $r('sys.symbol.calendar') }
  ];

  // 统计周期：周 / 月 / 年 / 全部 / 范围（系统分段控件）
  private statPeriodItems: SegmentButtonV2ItemOptions[] = [
    { text: '周' },
    { text: '月' },
    { text: '年' },
    { text: '全部' },
    { text: '范围' }
  ];

  private fontScaleIndex(): number {
    if (this.fontScaleValue === 1.15) return 1;
    if (this.fontScaleValue === 1.3) return 2;
    return 0;
  }

  private planViewIndex(): number {
    if (this.planView === 'week') return 1;
    if (this.planView === 'month') return 2;
    return 0;
  }

  private onPlanViewPicked(index: number): void {
    const key = index === 1 ? 'week' : (index === 2 ? 'month' : 'cash');
    if (this.planView === key) return;
    hapticTick();
    this.planDirection = index > this.planViewIndex() ? 1 : -1;
    this.getUIContext().animateTo({ curve: MotionCurves.SETTLE }, () => {
      this.planView = key;
    });
  }

  @Builder
  HomePlan() {
    Column({ space: 10 }) {
      AppSegment({
        items: this.planSegmentItems,
        trackColor: $r('app.color.bg_main'), selectedFill: $r('app.color.card_bg'), selectedTextColor: this.brandMain,
        segmentHeight: 40, segmentRadius: 20, segmentPadding: 3, itemHeight: 34, itemRadius: 17, labelSize: 14,
        selected: this.planViewIndex(),
        onSelect: (index: number) => { this.onPlanViewPicked(index); }
      })
      if (this.planView === 'cash') {
        Column() {
          CashCard({
            cycle: this.campus.cycle, summary: this.currentCash(), visibleMoney: this.planMoneyVisible, receipt: this.receiptBeat,
            open: () => { this.openPlanner(false); }, openWallet: () => { this.openWallet('asset'); }
          })
        }.width('100%').transition(segmentSwap(this.planDirection))
      } else if (this.planView === 'week') {
        Column() {
          WeekCard({
            activity: this.planStats, receipt: this.receiptBeat,
            open: () => { this.openPlanner(true); },
            details: (category: string) => { this.showBillsFor(this.planStats.start, this.planStats.end, category); }
          })
        }.width('100%').transition(segmentSwap(this.planDirection))
      } else {
        Column() {
          this.BudgetCard()
        }.width('100%').transition(segmentSwap(this.planDirection))
      }
    }.width('100%').padding({ left: 14, right: 14, top: 14, bottom: 16 })
      .backgroundColor($r('app.color.card_bg')).borderRadius(26).clip(true)
  }

  private planTitle(): string {
    if (!this.hasBudget) return this.plan().current ? '今天已花' : '当月支出';
    if (this.plan().remaining < 0) return '当月超出预算';
    return this.plan().current ? '今日建议可用' : '当月预算剩余';
  }

  private planAmount(): number {
    const plan = this.plan();
    if (!this.hasBudget) return plan.current ? this.todaySpent : this.homeBills().expense;
    if (plan.remaining < 0 || !plan.current) return Math.abs(plan.remaining);
    return plan.todayLeft;
  }

  private planHint(): string {
    const plan = this.plan();
    if (!this.hasBudget) return '设好生活费预算，看看每天能花多少';
    if (plan.remaining < 0) return '本月支出已超出预算';
    if (!plan.current) return '本月已用 ' + Math.floor(plan.used) + '%';
    return '已花 ¥' + this.todaySpent.toFixed(2) + '  ·  本月还剩 ' + plan.daysLeft + ' 天';
  }

  @Builder
  BudgetCard() {
    Column({ space: 12 }) {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(15).fontColor([$r('app.color.text_secondary')])
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('上个月').onClick(() => { this.goPreviousMonth(); })
        Text(this.currentYear + '年' + this.currentMonth + '月')
          .fontSize(15).minFontSize(11).maxFontSize(15).maxLines(1).flexShrink(1)
          .fontColor($r('app.color.text_primary')).fontWeight(FontWeight.Medium)
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(15).fontColor([$r('app.color.text_secondary')])
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent)
          .accessibilityText('下个月').onClick(() => { this.goNextMonth(); })
        Blank()
        Button(this.plan().current ? (this.hasBudget ? '调整预算' : '设生活费') : '回本月')
          .backgroundColor(this.brandTint).fontColor(this.brandMain).height(36).fontSize(14)
          .padding({ left: 12, right: 12 })
          .onClick(() => {
            if (this.plan().current) this.openSetBudgetDialog();
            else this.returnToCurrentMonth();
          })
      }.width('100%')
      Row({ space: 6 }) {
        Column({ space: 4 }) {
          Text(this.planTitle()).fontSize(14).fontColor($r('app.color.text_secondary'))
          Text('¥' + this.planAmount().toFixed(2)).fontWeight(FontWeight.Bold)
            .fontColor(this.hasBudget && this.plan().remaining < 0 ?
              $r('app.color.expense_tag_text') : $r('app.color.text_primary'))
            .fontSize(36).minFontSize(16).maxFontSize(36).maxLines(1)
            .scale({ x: this.amountPop, y: this.amountPop, centerX: 0 })
          Text(this.planHint()).fontSize(13).fontColor($r('app.color.text_secondary')).maxLines(2)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).attributeModifier(CARD_FEEDBACK)
          .accessibilityGroup(true).accessibilityDescription('点按设置所选月份预算')
          .onClick(() => { this.openSetBudgetDialog(); })
        WujiCompanion({ receipt: this.receiptBeat, period: this.currentYear * 12 + this.currentMonth })
          .width('28%').height(this.isWideScreen ? 94 : 72)
      }.width('100%')
      if (this.hasBudget) {
        Column({ space: 6 }) {
          Progress({ value: Math.max(0, Math.min(100, this.plan().used)), total: 100, type: ProgressType.Linear })
            .color(this.plan().remaining < 0 ? $r('app.color.expense_red') : this.brandMain)
            .backgroundColor(this.brandTint).width('100%').height(6)
          Row({ space: 10 }) {
            Text(this.plan().remaining < 0 ? '已超预算' : '剩余 ¥' + this.plan().remaining.toFixed(2))
              .fontSize(13).minFontSize(10).maxFontSize(13).maxLines(1).layoutWeight(1).fontColor(this.brandMain)
            Text('预算 ¥' + this.budget.toFixed(2)).fontSize(13).minFontSize(10).maxFontSize(13)
              .maxLines(1).constraintSize({ maxWidth: '56%' }).fontColor($r('app.color.text_secondary'))
          }.width('100%')
        }.width('100%').accessibilityGroup(true).accessibilityDescription('调整预算')
          .onClick(() => { this.openSetBudgetDialog(); })
      }
      Divider().color($r('app.color.border_color'))
      Row({ space: 6 }) {
        PlanMetric({ label: '支出', value: this.homeBills().expense }).layoutWeight(1)
        PlanMetric({ label: '收入', value: this.homeBills().income }).layoutWeight(1)
        PlanMetric({ label: '结余', value: this.homeBills().balance }).layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(12).fontColor([$r('app.color.text_secondary')])
      }.width('100%').constraintSize({ minHeight: 44 })
        .accessibilityDescription('查看当月账单').onClick(() => { this.showBillsFor(this.homeBills().start, 0); })
    }.width('100%').padding({ left: 4, right: 4 })
      .translate({ x: this.homeContentShiftX }).opacity(this.homeContentAlpha)
  }

  private compactActions(): boolean {
    return !this.isWideScreen && this.fitsSixActions && this.fontScaleValue <= 1.15;
  }

  @Builder
  CampusAction(order: number, label: string, icon: Resource, onTap: () => void, shortLabel: string = '') {
    QuickTile({
      order: order, label: label, shortLabel: shortLabel, compact: this.compactActions(), icon: icon,
      color: this.brandMain, activate: onTap
    }).layoutWeight(1)
  }

  private quickEntry(scene: string, category: string): void {
    hapticTick();
    this.openAddDialog('', scene, category);
  }

  private async openCampusTool(route: string): Promise<void> {
    if (this.openingTool) return;
    this.openingTool = true;
    try {
      hapticTick();
      await this.pendingAssets;
      this.pathStack.pushPathByName(route, undefined);
    } finally {
      this.openingTool = false;
    }
  }

  @Builder
  InboxPanel() {
    CampusInbox({
      wide: this.isWideScreen, receivable: this.pendingIn, payable: this.pendingOut, expected: this.expectedIn,
      reimburse: this.reimburseIn, visibleMoney: this.planMoneyVisible, brandMain: this.brandMain,
      open: (route: string) => { this.openCampusTool(route); }
    })
  }

  @Builder
  NewBillButton() {
    Button() {
      Row({ space: 7 }) {
        SymbolGlyph($r('sys.symbol.plus')).fontColor([Color.White]).fontSize(18)
          .rotate({ angle: this.showActionSheet ? 135 : 0 })
          .animation({ curve: MotionCurves.RELEASE })
        Text('记一笔').fontSize(16).fontWeight(FontWeight.Bold).fontColor(Color.White)
      }
    }
    .width(this.isWideScreen ? 128 : 144).height(this.isWideScreen ? 44 : 48)
    .borderRadius(26).backgroundColor(this.brandDeep)
    .shadow({ radius: this.isWideScreen ? 0 : 14, color: withAlpha(this.brandDeep, '33'), offsetY: 4 })
    .scale({ x: this.entryPressed ? 0.95 : 1, y: this.entryPressed ? 0.91 : 1 })
    .animation({ curve: MotionCurves.RELEASE })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) this.entryPressed = true;
      if (event.type === TouchType.Up || event.type === TouchType.Cancel) this.entryPressed = false;
    })
    .accessibilityText('记一笔')
    .onClick(() => { hapticTick(); this.openAddDialog(); })
  }

  @Builder
  HomeBody() {
    if (this.isWideScreen) {
      Scroll() {
        Row({ space: 18 }) {
          Column({ space: 16 }) {
            this.HomePlan()
            this.CampusActions()
            this.InboxPanel()
          }.layoutWeight(55)
          Column({ space: 16 }) {
            MonthDesk({
              year: this.currentYear, month: this.currentMonth, today: this.planDay,
              cents: this.calendarTotals(this.currentYear, this.currentMonth), showMoney: this.planMoneyVisible,
              pick: (day: number) => { this.selectDeskDay(day, true); },
              shift: (step: number) => { this.switchHomeMonth(step); }
            })
            this.RecentActivity()
          }.layoutWeight(45)
        }.width('100%').alignItems(VerticalAlign.Top)
          .padding({ left: 24, right: 24, bottom: this.navBarVp + 78 })
      }.width('100%').layoutWeight(1).align(Alignment.Top)
        .scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
    } else {
      Scroll() {
        Column({ space: 10 }) {
          RevealBox({ delayMs: 0, enterScale: 0.97, enterOffsetY: 16 }) {
            this.HomePlan()
          }
          RevealBox({ delayMs: staggerDelay(1, 70, 210), enterScale: 0.94, enterOffsetY: 18 }) {
            this.CampusActions()
          }
          RevealBox({ delayMs: staggerDelay(2, 70, 210), enterScale: 0.96, enterOffsetY: 18 }) {
            this.RecentActivity()
          }
          RevealBox({ delayMs: staggerDelay(3, 70, 210), enterScale: 0.96, enterOffsetY: 18 }) {
            this.InboxPanel()
          }
        }.width('100%').padding({ left: 16, right: 16, bottom: 18 })
      }.layoutWeight(1).width('100%').scrollBar(BarState.Off)
        .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(14) })
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      Row() {
        this.NewBillButton()
      }.width('100%').justifyContent(FlexAlign.Center).padding({ top: 4, bottom: this.navBarVp + 70 })
    }
  }

  @Builder
  CampusActions() {
    Column({ space: 6 }) {
      Row() {
        this.CampusAction(0, '食堂', $r('sys.symbol.fork_knife'), () => { this.quickEntry('食堂', '餐饮'); })
        this.CampusAction(1, '出行', $r('sys.symbol.car'), () => { this.quickEntry('出行', '交通'); })
        this.CampusAction(2, '学习', $r('sys.symbol.graduationcap'), () => { this.quickEntry('学习', '教育'); })
        this.CampusAction(3, '生活费', $r('sys.symbol.wallet'), () => { this.quickEntry('生活费', '收入'); })
        if (this.isWideScreen || this.compactActions()) {
          this.CampusAction(4, '管理账户', $r('sys.symbol.creditcard'), () => { this.openWallet('asset'); }, '账户')
          this.CampusAction(5, '存钱目标', $r('sys.symbol.flag_checkered'), () => { this.openWallet('saving'); }, '存钱')
        }
      }.width('100%')
      if (!this.isWideScreen && !this.compactActions()) {
        Divider().color($r('app.color.border_color'))
        Row() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.creditcard')).fontSize(18).fontColor([this.brandMain])
            Text('管理账户').fontSize(14).fontColor($r('app.color.text_primary'))
          }.height(42).layoutWeight(1).justifyContent(FlexAlign.Center).attributeModifier(PRESS_FEEDBACK)
            .onClick(() => { this.openWallet('asset'); })
          Divider().vertical(true).height(16).color($r('app.color.border_color'))
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.flag_checkered')).fontSize(18).fontColor([this.brandMain])
            Text('存钱目标').fontSize(14).fontColor($r('app.color.text_primary'))
          }.height(42).layoutWeight(1).justifyContent(FlexAlign.Center).attributeModifier(PRESS_FEEDBACK)
            .onClick(() => { this.openWallet('saving'); })
        }.width('100%')
      }
    }
    .width('100%').padding({ top: 2, bottom: 2 })
  }

  private activityIcon(item: BillItem): Resource {
    if (isTransfer(item.type, item.txnType)) return $r('sys.symbol.arrow_left_arrow_right');
    if (isFundFlow(item.type, item.txnType)) return item.type === '收入' ?
      $r('sys.symbol.arrow_down_left') : $r('sys.symbol.arrow_up_right');
    if (countsAsIncome(item.type, item.txnType)) return $r('sys.symbol.wallet');
    switch (item.category) {
      case '餐饮': return $r('sys.symbol.fork_knife');
      case '交通': return $r('sys.symbol.car');
      case '购物': return $r('sys.symbol.cart');
      case '娱乐': return $r('sys.symbol.gamecontroller');
      case '医疗': return $r('sys.symbol.heart');
      case '教育': return $r('sys.symbol.graduationcap');
      default: return $r('sys.symbol.doc_text');
    }
  }

  private activityColor(item: BillItem): string {
    if (isTransfer(item.type, item.txnType)) return '#5998E8';
    if (isFundFlow(item.type, item.txnType)) return '#DA923F';
    if (countsAsIncome(item.type, item.txnType)) return this.brandMain;
    return getCategoryColor(item.category || '其他');
  }

  private activityCaption(item: BillItem, home: boolean): string {
    const source = item.source || '未选账户';
    const transfer = item.transferTo ? source + ' → ' + item.transferTo : '';
    const detail = transfer ? (transfer === item.name ? '转账' : transfer) :
      (item.category || '其他') + (item.counterparty && !item.name.includes(item.counterparty) ?
        ' · ' + item.counterparty : '');
    const prefix = home ? this.formatBillDayHeader(this.dayStartOf(item.date)) :
      (transfer ? '账户间划转' : source);
    return prefix + ' · ' + (transfer && !home && detail === '转账' ? '不计收支' : detail) +
      (item.tags && item.tags.length > 0 ? '  #' + item.tags.join(' #') : '');
  }

  @Builder
  ActivityRow(item: BillItem, home: boolean) {
    Row({ space: 10 }) {
      Row({ space: 10 }) {
        Stack() {
          SymbolGlyph(this.activityIcon(item)).fontSize(20)
            .fontColor([this.currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ?
              this.activityColor(item) : $r('app.color.text_primary')])
        }.width(home ? 36 : 40).height(home ? 36 : 40).borderRadius(home ? 18 : 14)
          .backgroundColor(home ? $r('app.color.bg_main') : withAlpha(this.activityColor(item), '25'))
        Column({ space: 4 }) {
          Text(item.name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.activityCaption(item, home))
            .fontSize(12).fontColor($r('app.color.text_secondary')).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Column({ space: 3 }) {
          Text((item.noBalanceEffect ? (item.type === '支出' ? '应收 ' : '应付 ') : txnSign(item.type, item.txnType)) + item.amount.toFixed(2))
            .fontSize(17).minFontSize(11).maxFontSize(17).maxLines(1).fontWeight(FontWeight.Bold)
            .fontColor(countsAsIncome(item.type, item.txnType) ? this.brandMain : $r('app.color.text_primary'))
          if (item.refundAmount && item.refundAmount > 0) {
            Text('退款 ¥' + item.refundAmount.toFixed(2)).fontSize(11).fontColor($r('app.color.text_secondary'))
          }
        }.alignItems(HorizontalAlign.End).constraintSize({ maxWidth: '45%' })
      }.layoutWeight(1).padding({ top: 12, bottom: 12 }).attributeModifier(CARD_FEEDBACK)
        .onClick(() => { this.openBillDetail(item); })
      Stack() {
        SymbolGlyph($r('sys.symbol.ellipsis_circle')).fontSize(20)
          .fontColor([$r('app.color.text_secondary')])
      }.width(44).height(44).attributeModifier(PRESS_FEEDBACK)
        .accessibilityText(item.name + '，更多操作')
        .bindMenu([
          { value: '编辑账单', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.square_and_pencil')),
            action: () => { this.openEditDialog(item); } },
          { value: '删除账单', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.trash')),
            action: () => { this.deleteBill(item.id); } }
        ], this.activityMenu)
    }.width('100%')
  }

  @Builder
  RecentActivity() {
    Column() {
      Row() {
        Text(this.plan().current ? '最近账单' : this.currentYear + '年' + this.currentMonth + '月账单').fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
        Blank()
        Text('全部账单  ›').fontSize(14).fontColor(this.brandMain).padding({ top: 12, bottom: 12, right: 4 })
          .attributeModifier(PRESS_FEEDBACK)
          .onClick(() => { this.showBillsFor(this.homeBills().start, 0); })
      }.width('100%')
      if (this.homeBills().bills.length === 0) {
        Text('这个月还没有账单').fontSize(16).fontColor($r('app.color.text_primary')).margin({ top: 16 })
        Text('从一顿饭开始，记下今天的第一笔吧').fontSize(13)
          .fontColor($r('app.color.text_secondary')).margin({ top: 6, bottom: 24 })
      } else {
        ForEach(this.recentBills(), (item: BillItem, index: number) => {
          RevealBox({ delayMs: staggerDelay(index, 45, 220), enterScale: 0.98, enterOffsetY: 10 }) {
            this.ActivityRow(item, true)
          }
        }, (item: BillItem) => item.id + '_' + this.refreshKey + '_' + this.planDay)
      }
    }
    .padding({ left: 16, right: 12, top: 6, bottom: 6 }).width('100%')
    .backgroundColor($r('app.color.card_bg')).borderRadius(22)
    .translate({ x: this.homeContentShiftX }).opacity(this.homeContentAlpha)
  }

  // 未读提醒圆点呼吸：仅在前台运行，退后台时停止，避免无限动画持续占用渲染与功耗
  private startReminderPulse(): void {
    if (!this.showReminderSheet || this.reminderPulseRunning || !this.pageVisible || !this.navBarVisible) {
      return;
    }
    this.reminderPulseRunning = true;
    this.getUIContext().animateTo({
      duration: 1100,
      curve: Curve.EaseInOut,
      iterations: -1,
      playMode: PlayMode.Alternate
    }, () => {
      this.reminderDotPulse = 1.35;
    });
  }

  private stopReminderPulse(): void {
    if (!this.reminderPulseRunning) {
      return;
    }
    this.reminderPulseRunning = false;
    // 用一次短动画覆盖属性，打断无限往复循环
    animateTo({ duration: MotionDuration.INSTANT, curve: Curve.EaseOut }, () => {
      this.reminderDotPulse = 1;
    });
  }

  private navBarVisible: boolean = true;
  private pageVisible: boolean = false;

  onPageHide(): void {
    this.cancelTabClick();
    this.pageVisible = false;
    this.stopDayClock();
    this.stopStatReveal();
    this.stopReminderPulse();
  }

  onPageShow() {
    this.pageVisible = true;
    this.refreshDay();
    this.consumePrivacyRelockSignal();  // 应用回到前台时重新锁定（隐私锁）
    // 剪贴板金额识别：回到应用时读取剪贴板，识别到金额提示"去记账"（同一内容只提示一次）
    this.checkClipboardAmount();

    if (this.navBarVisible) this.resumeHome();
  }

  private async resumeHome(): Promise<void> {
    this.startReminderPulse();
    if (!this.firstLoadDone) return;
    this.refreshStatCharts();
    this.loadTotalAsset();
    this.loadUserProgress();
    this.loadReminderData();

    // 搜索页跳转信号：点击搜索结果返回后打开对应账单详情（消费即清零）
    const pendingDetailId: number = AppStorage.get<number>('pending_detail_bill_id') || 0;
    if (pendingDetailId > 0) {
      AppStorage.setOrCreate('pending_detail_bill_id', 0);
      const target: BillItem | undefined = this.bills.find((b: BillItem) => b.id === pendingDetailId);
      if (target !== undefined) {
        this.openBillDetail(target);
      }
    }

    const refreshFlag = AppStorage.get<number>('shouldRefreshBills') || 0;
    if (refreshFlag !== this.lastRefreshFlag) {
      this.lastRefreshFlag = refreshFlag;
      console.info('📌 检测到账单变更，刷新账单数据');
      await this.loadBillsFromPreferences();
      this.refreshKey++;
    }

    // 账本/分类变更信号（来自账本管理页/分类管理页）
    const ledgerRefreshFlag = AppStorage.get<number>('shouldRefreshLedgers') || 0;
    if (ledgerRefreshFlag !== this.lastLedgerRefreshFlag) {
      this.lastLedgerRefreshFlag = ledgerRefreshFlag;
      console.info('📌 检测到账本变更，刷新账本数据');
      await this.loadLedgerState();
      await this.loadCampusBudget();
      if (this.billFilterCategories.length > 0) {
        const cats = this.getCurrentLedgerCategories();
        this.billFilterCategories = this.billFilterCategories.filter((category: string) => cats.includes(category));
      }
      this.updateLedgerBills();
      this.loadBudget();
      this.refreshKey++;
    }

    // 周期账单规则变更信号（来自周期账单管理页）
    const recurringRefreshFlag = AppStorage.get<number>('shouldRefreshRecurring') || 0;
    if (recurringRefreshFlag !== this.lastRecurringRefreshFlag) {
      this.lastRecurringRefreshFlag = recurringRefreshFlag;
      console.info('📌 检测到周期账单规则变更，重新生成');
      this.reloadRecurringBills();
    } else {
      // 兜底：只在「跨天后的第一次回前台」补生成。
      // 原先这里无条件每次页面显露都跑一遍，会把 366 天 × 全部规则重扫一次；
      // 且 loadRecurringBills() 的 Promise 没有被等待，
      // 规则刚改完就立刻返回首页时拿到的是旧规则
      const d: Date = new Date();
      const todayKey: string = `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
      if (todayKey !== this.lastRecurringCheckDay) {
        this.reloadRecurringBills();
      }
    }
  }

  // 系统管理页签的按压、选中态和无障碍语义。宽屏采用横排，窄屏保留图标在上的布局。
  private mainTabStyle(title: string, icon: Resource): BottomTabBarStyle {
    const normal = new SymbolGlyphModifier(icon);
    normal.fontColor([$r('sys.color.icon_secondary')]);
    const selected = new SymbolGlyphModifier(icon);
    selected.fontColor([this.brandMain]);
    normal.symbolEffect(new BounceSymbolEffect(), false);
    selected.symbolEffect(new BounceSymbolEffect(), true);
    const symbol: TabBarSymbol = { normal: normal, selected: selected };
    return BottomTabBarStyle.of(symbol, title)
      .layoutMode(this.isWideScreen ? LayoutMode.HORIZONTAL : LayoutMode.VERTICAL)
      .labelStyle({
        selectedColor: this.brandMain, unselectedColor: $r('sys.color.font_secondary'),
        font: { size: this.isWideScreen ? 14 : 12, weight: FontWeight.Medium },
        maxLines: 1, overflow: TextOverflow.Ellipsis
      });
  }

  // 统计页右上角"报告"按钮的弹出菜单：选择每周/月度/年度报告
  @Builder
  reportMenuBuilder() {
    Menu() {
      MenuItem({ content: '每周报告' })
        .onClick(() => {
          this.pathStack.pushPathByName('WeeklyReportPage', undefined);
        })
      MenuItem({ content: '月度报告' })
        .onClick(() => {
          this.pathStack.pushPathByName('MonthlyReportPage', undefined);
        })
      MenuItem({ content: '年度报告' })
        .onClick(() => {
          this.pathStack.pushPathByName('AnnualReportPage', undefined);
        })
    }
  }

  // ---------- 账本切换入口 ----------
  private ledgerMenuOptions(): MenuOptions {
    const options = nativeMenuOptions(Placement.BottomLeft);
    options.onAppear = () => { this.ledgerMenuVisible = true; };
    options.onDisappear = () => { this.ledgerMenuVisible = false; };
    return options;
  }

  @Builder
  LedgerMenuBuilder() {
    Menu() {
      MenuItemGroup() {
        ForEach(this.ledgers, (item: LedgerItem) => {
          MenuItem({ content: item.name, symbolStartIcon: new SymbolGlyphModifier(getLedgerIconResource(item.icon)) })
            .selected(this.currentLedgerId === item.id).selectIcon(true)
            .onClick(() => { this.switchLedger(item.id); })
        }, (item: LedgerItem) => item.id.toString())
      }
      MenuItemGroup() {
        MenuItem({ content: '管理账本', symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.gearshape')) })
          .onClick(() => { this.pathStack.pushPathByName('LedgerManagePage', undefined); })
      }
    }
  }

  @Builder
  LedgerLabel() {
    Row() {
      SymbolGlyph(getLedgerIconResource(this.getCurrentLedger().icon))
        .fontSize(12)
        .fontColor([this.brandMain])
      Text(this.getCurrentLedger().name)
        .fontSize(13).minFontSize(10).maxFontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.brandMain)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: this.isWideScreen ? 72 : (this.fitsSixActions ? 60 : 44) })
        .margin({ left: 3 })
      SymbolGlyph($r('sys.symbol.chevron_down'))
        .fontSize(10)
        .fontColor([this.brandMain])
        .margin({ left: 2 })
    }
  }

  @Builder
  LedgerChip() {
    // 宽屏就近展开系统菜单；窄屏沿用可单手操作的底部选择器。
    if (this.isWideScreen) {
      Button({ type: ButtonType.Capsule }) {
        this.LedgerLabel()
      }
      .padding({ left: 10, right: 10 }).height(36)
      .backgroundColor($r('app.color.category_btn_bg'))
      .accessibilityGroup(true).accessibilityText('切换账本，' + this.getCurrentLedger().name)
      .attributeModifier(PRESS_FEEDBACK)
      .bindMenu(this.LedgerMenuBuilder, this.ledgerMenu)
    } else {
      Button({ type: ButtonType.Capsule }) {
        this.LedgerLabel()
      }
      .padding({ left: 7, right: 7 }).height(32)
      .backgroundColor($r('app.color.category_btn_bg'))
      .accessibilityGroup(true).accessibilityText('切换账本，' + this.getCurrentLedger().name)
      .attributeModifier(PRESS_FEEDBACK).onClick(() => { this.openLedgerSwitchDialog(); })
    }
  }

  // ---------- 账本切换弹层（原生半模态内容） ----------
  @Builder
  LedgerSheetBuilder() {
    Column() {
      Text('选择账本')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 24, bottom: 16 })

      List({ space: 12 }) {
        ForEach(this.ledgers, (item: LedgerItem) => {
          ListItem() {
            Button({ type: ButtonType.Normal }) {
              Row({ space: 12 }) {
                SymbolGlyph(getLedgerIconResource(item.icon))
                  .fontSize(22).fontColor([item.color])
                  .width(40).height(40).borderRadius(20)
                  .backgroundColor(withAlpha(item.color, '1A'))
                Text(item.name)
                  .fontSize(16)
                  .fontWeight(this.currentLedgerId === item.id ? FontWeight.Medium : FontWeight.Normal)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                if (this.currentLedgerId === item.id) {
                  SymbolGlyph($r('sys.symbol.checkmark')).fontSize(18).fontColor([this.brandMain])
                }
              }.width('100%')
            }
            .width('100%').height(68).padding({ left: 16, right: 16 })
            .backgroundColor($r('app.color.card_bg')).borderRadius(16)
            .accessibilityText(item.name + (this.currentLedgerId === item.id ? '，当前账本' : ''))
            .onClick(() => {
              this.showLedgerSheet = false;
              this.switchLedger(item.id);
            })
          }
        }, (item: LedgerItem) => item.id.toString())
      }
      .width('100%').layoutWeight(1).margin({ bottom: 12 })
      .edgeEffect(EdgeEffect.Spring).scrollBar(BarState.Auto)

      Divider()
        .color($r('app.color.border_color'))
        .margin({ top: 0, bottom: 10 })

      Row() {
        Button('管理账本')
          .backgroundColor($r('app.color.card_bg'))
          .fontColor(this.brandMain)
          .borderRadius(20)
          .border({ width: 1, color: $r('app.color.border_color') })
          .height(40)
          .layoutWeight(1)
          .fontSize(15)
          .onClick(() => {
            this.showLedgerSheet = false;
            this.pathStack.pushPathByName('LedgerManagePage', undefined);
          })
      }
      .width('100%')
      .padding({ bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16 })
  }

  // ---------- 记一笔半模态弹层（搜索已迁移至全屏搜索页 SearchPage） ----------
  private onBillSheetGone(): void {
    if (!this.savedInSheet) return;
    this.savedInSheet = false;
    if (!this.pageVisible || !this.navBarVisible || this.isPrivacyLocked) return;
    if (this.currentTabIndex === 0) {
      this.receiptBeat++;
      this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
        { duration: 115, curve: Curve.EaseOut, event: () => { this.amountPop = 1.065; } },
        { duration: 190, curve: Curve.EaseInOut, event: () => { this.amountPop = 1; } }
      ]);
    } else if (this.currentTabIndex === 2) {
      this.playBillSummaryTransition();
    }
  }

  @Builder
  ActionSheetBuilder() {
    AddBillSheetContent({
      categories: this.getCurrentLedgerCategories(),
      presetAmount: this.addPresetAmount,
      presetDay: this.addPresetDay,
      ledgerId: this.currentLedgerId,
      scene: this.addScene,
      sceneCategory: this.addSceneCategory,
      onAddBill: (input: AddBillInput) => {
        return this.addBill(input);
      },
      onClose: (saved: boolean = false) => {
        this.savedInSheet = saved;
        this.showActionSheet = false;
      }
    })
  }

  // ---------- 账单筛选半模态弹层（类型/多选分类/来源/金额区间/日期范围/关键词/地点/退款凭证） ----------
  @Builder
  BillFilterBuilder() {
    BillFilterSheetContent({
      categories: this.getCurrentLedgerCategories(),
      locations: this.getDistinctBillLocations(),
      initType: this.billFilterType,
      initCategories: this.billFilterCategories,
      initSource: this.billFilterSource,
      initAmountMin: this.billFilterAmountMin,
      initAmountMax: this.billFilterAmountMax,
      initDateStart: this.billFilterDateStart,
      initDateEnd: this.billFilterDateEnd,
      initKeyword: this.billFilterKeyword,
      initLocation: this.billFilterLocation,
      initRefundOnly: this.billFilterRefundOnly,
      initVoucherOnly: this.billFilterVoucherOnly,
      onApply: (sel: BillFilterSelection) => {
        this.billFilterType = sel.type;
        if (sel.type === '收入' || sel.type === '支出') this.billSummaryMode = sel.type === '支出' ? 'expense' : 'income';
        this.billFilterCategories = sel.categories;
        this.billFilterSource = sel.source;
        this.billFilterAmountMin = sel.amountMin;
        this.billFilterAmountMax = sel.amountMax;
        this.billFilterDateStart = sel.dateStart;
        this.billFilterDateEnd = sel.dateEnd;
        this.billFilterKeyword = sel.keyword;
        this.billFilterLocation = sel.location;
        this.billFilterRefundOnly = sel.refundOnly;
        this.billFilterVoucherOnly = sel.voucherOnly;
        hapticTick();
      },
      onClose: () => {
        this.showBillFilterSheet = false;
      }
    })
  }

  // ---------- 编辑账单半模态弹层（与记一笔一致的弹出效果） ----------
  @Builder
  EditSheetBuilder() {
    if (this.editSheetBill !== null) {
      EditBillSheetContent({
        billId: this.editSheetBill.id,
        paramName: this.editSheetBill.name,
        paramAmount: this.editSheetBill.amount.toString(),
        paramType: this.editSheetBill.type,
        originalTxn: this.editSheetBill.txnType || '',
        originalTarget: this.editSheetBill.transferTo || '',
        memoOnly: this.editSheetBill.noBalanceEffect === true,
        paramDate: new Date(this.editSheetBill.date),
        paramCategory: this.editSheetBill.category || '其他',
        paramSource: this.editSheetBill.source || '现金',
        paramTags: this.editSheetBill.tags || [],
        paramPhotoUris: this.editSheetBill.photoUris || [],
        paramLocation: this.editSheetBill.locationName !== undefined ? this.editSheetBill.locationName : '',
        categories: this.getCurrentLedgerCategories(),
        onUpdateBill: (id: number, name: string, amount: number, type: '收入' | '支出', date: Date, category: string, source: string, tags: string[], photos: string[], location: string) => {
          return this.updateBill(id, name, amount, type, date, category, source, tags, photos, location);
        },
        onClose: () => {
          this.showEditSheet = false;
        }
      })
    }
  }

  // ---------- 报销包导出半模态弹层 ----------
  @Builder
  ExpensePackSheetBuilder() {
    ExpensePackSheetContent({
      bills: this.getExpensePackBills(),
      onExport: (ids: number[], format: string) => {
        this.showExpensePackSheet = false;
        this.exportExpensePack(ids, format);
      },
      onClose: () => {
        this.showExpensePackSheet = false;
      }
    })
  }

  // ---------- 隐私锁锁屏构建器 ----------
  @Builder
  LockKeyBuilder(key: string) {
    Text(key)
      .fontSize(26)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.pressedLockKey === key ? $r('app.color.text_white') : $r('app.color.text_primary'))
      .width(72)
      .height(72)
      .textAlign(TextAlign.Center)
      .backgroundColor(this.pressedLockKey === key ? this.brandMain : $r('app.color.card_bg'))
      .borderRadius(36)
      .scale({
        x: this.pressedLockKey === key ? 0.88 : 1,
        y: this.pressedLockKey === key ? 0.88 : 1
      })
      .animation({ duration: 120, curve: Curve.Friction })
      .onTouch((event: TouchEvent) => {
        if (this.lockoutRemainSec > 0) {
          return;
        }
        if (event.type === TouchType.Down) {
          this.pressedLockKey = key;
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.pressedLockKey = '';
          if (event.type === TouchType.Up) {
            this.onLockKeyPress(key);
          }
        }
      })
  }

  @Builder
  LockKeyRow(keys: string[]) {
    Row({ space: 24 }) {
      ForEach(keys, (k: string) => {
        this.LockKeyBuilder(k)
      }, (k: string) => k)
    }
  }

  @Builder
  PrivacyLockOverlayBuilder() {
    Column() {
      if (this.lockBackupMode) {
        // ---------- 备用密码解锁模式 ----------
        Column() {
          Blank()

          SymbolGlyph($r('sys.symbol.key'))
            .fontSize(48)
            .fontColor([this.brandMain])
            .margin({ bottom: 14 })
            .transition(TransitionEffect.OPACITY
              .animation({ duration: 300, curve: AnimationConfig.SPRING })
              .combine(TransitionEffect.scale({ x: 0.6, y: 0.6 })))

          Text('备用密码解锁')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))

          if (this.lockHintText.length > 0) {
            Text(`提示：${this.lockHintText}`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .padding({ left: 14, right: 14, top: 8, bottom: 8 })
              .backgroundColor($r('app.color.card_bg'))
              .borderRadius(14)
              .margin({ top: 14 })
          } else {
            Text('请输入设置时填写的备用密码')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .margin({ top: 14 })
          }

          TextInput({ placeholder: '请输入备用密码', text: this.lockBackupInput })
            .type(InputType.Normal)
            .fontColor($r('app.color.text_primary'))
            .width('78%')
            .height(48)
            .fontSize(16)
            .backgroundColor($r('app.color.card_bg'))
            .borderRadius(12)
            .border({ width: 1, color: $r('app.color.border_color') })
            .padding({ left: 16, right: 16 })
            .margin({ top: 24 })
            .enabled(this.lockoutRemainSec === 0)
            .onChange((val: string) => {
              this.lockBackupInput = val;
              this.lockBackupErrorText = '';
            })
            .onSubmit(() => {
              this.tryBackupUnlock();
            })

          if (this.lockoutRemainSec > 0) {
            Text(`尝试次数过多，${this.lockoutRemainSec} 秒后重试`)
              .fontSize(13)
              .fontColor($r('app.color.expense_red'))
              .margin({ top: 16 })
          } else if (this.lockBackupErrorText.length > 0) {
            Text(this.lockBackupErrorText)
              .fontSize(13)
              .fontColor($r('app.color.expense_red'))
              .margin({ top: 16 })
              .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
          }

          Button('解锁')
            .width('78%')
            .height(44)
            .fontSize(16)
            .backgroundColor(this.brandMain)
            .fontColor($r('app.color.text_white'))
            .borderRadius(22)
            .margin({ top: 28 })
            .opacity(this.lockoutRemainSec > 0 ? 0.4 : 1)
            .onClick(() => {
              this.tryBackupUnlock();
            })

          Blank()

          Row({ space: 28 }) {
            Text('返回数字密码')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .onClick(() => {
                this.lockBackupMode = false;
                this.lockBackupInput = '';
                this.lockBackupErrorText = '';
              })
            Text('清除数据')
              .fontSize(13)
              .fontColor($r('app.color.expense_red'))
              .onClick(() => {
                this.clearAllDataAndResetLock();
              })
          }
          .margin({ bottom: 28 })
        }
        .width('100%')
        .height('100%')
        .transition(TransitionEffect.OPACITY
          .animation({ duration: 300, curve: AnimationConfig.SPRING_SOFT })
          .combine(TransitionEffect.translate({ x: 60 })))
      } else {
        // ---------- 数字密码解锁模式 ----------
        Column() {
          Blank()

          SymbolGlyph($r('sys.symbol.lock'))
            .fontSize(48)
            .fontColor([this.brandMain])
            .margin({ bottom: 14 })
            .transition(TransitionEffect.OPACITY
              .animation({ duration: 300, curve: AnimationConfig.SPRING })
              .combine(TransitionEffect.scale({ x: 0.6, y: 0.6 })))

          Text('乌鸡记账')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .transition(TransitionEffect.OPACITY
              .animation({ duration: 320, curve: AnimationConfig.SPRING_SOFT })
              .combine(TransitionEffect.translate({ y: 14 })))

          if (this.lockUnlockSuccess) {
            // 解锁成功：绿色对勾替换密码点
            Row({ space: 16 }) {
              Column() {
                SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
                  .fontSize(52)
                  .fontColor([$r('app.color.success_green')])
              }
              .justifyContent(FlexAlign.Center)
            }
            .height(52)
            .margin({ top: 28 })
            .transition(TransitionEffect.OPACITY
              .animation({ duration: 280, curve: AnimationConfig.SPRING })
              .combine(TransitionEffect.scale({ x: 0.4, y: 0.4 })))
          } else {
            Text(this.lockoutRemainSec > 0 ? `尝试次数过多，${this.lockoutRemainSec} 秒后重试` : '输入密码解锁')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .margin({ top: 6 })
              .transition(TransitionEffect.OPACITY
                .animation({ duration: 320, curve: AnimationConfig.SPRING_SOFT })
                .combine(TransitionEffect.translate({ y: 10 })))

            Row({ space: 16 }) {
              ForEach([0, 1, 2, 3, 4, 5], (i: number) => {
                Column() {
                  if (i < this.lockInput.length) {
                    Column() {
                    }
                    .width(14)
                    .height(14)
                    .borderRadius(7)
                    .backgroundColor(this.lockDotsError ? $r('app.color.expense_red') : this.brandMain)
                    .transition(TransitionEffect.OPACITY
                      .animation({ duration: 200, curve: AnimationConfig.SPRING })
                      .combine(TransitionEffect.scale({ x: 0.2, y: 0.2 })))
                  }
                }
                .width(20)
                .height(20)
                .borderRadius(10)
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
                .border({
                  width: 1.5,
                  color: i < this.lockInput.length
                    ? (this.lockDotsError ? $r('app.color.expense_red') : this.brandMain)
                    : $r('app.color.border_color')
                })
              }, (i: number) => i.toString() + (this.lockDotsError ? '_e' : ''))
            }
            .margin({ top: 28 })
            .translate({ x: this.lockShakeX })
          }

          if (this.lockErrorText.length > 0) {
            Text(this.lockErrorText)
              .fontSize(13)
              .fontColor($r('app.color.expense_red'))
              .margin({ top: 12 })
              .transition(TransitionEffect.OPACITY.animation({ duration: 150 }))
          }

          Column({ space: 16 }) {
            this.LockKeyRow(['1', '2', '3'])
            this.LockKeyRow(['4', '5', '6'])
            this.LockKeyRow(['7', '8', '9'])
            Row({ space: 24 }) {
              Column() {
              }
              .width(72)
              .height(72)

              this.LockKeyBuilder('0')

              Column() {
                SymbolGlyph($r('sys.symbol.delete_left_fill'))
                  .fontSize(26)
                  .fontColor([$r('app.color.text_secondary')])
              }
              .width(72)
              .height(72)
              .justifyContent(FlexAlign.Center)
              .onClick(() => {
                this.onLockKeyDelete();
              })
            }
          }
          .margin({ top: 36 })
          .opacity(this.lockoutRemainSec > 0 ? 0.4 : 1)

          Blank()

          if (this.fingerprintAvailable) {
            // 指纹解锁按钮：误关指纹弹窗后可重新发起识别
            Column() {
              SymbolGlyph($r('sys.symbol.touchid'))
                .fontSize(28)
                .fontColor([this.brandMain])
            }
            .width(56)
            .height(56)
            .borderRadius(28)
            .justifyContent(FlexAlign.Center)
            .backgroundColor($r('app.color.card_bg'))
            .border({ width: 1, color: $r('app.color.border_color') })
            .scale({
              x: this.pressedFingerprint ? 0.88 : 1,
              y: this.pressedFingerprint ? 0.88 : 1
            })
            .animation({ duration: 120, curve: Curve.Friction })
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                this.pressedFingerprint = true;
              } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
                this.pressedFingerprint = false;
              }
            })
            .onClick(() => {
              this.tryFingerprintUnlock();
            })
            .margin({ bottom: 18 })
            .opacity(this.lockoutRemainSec > 0 ? 0.4 : 1)
            .transition(TransitionEffect.OPACITY
              .animation({ duration: 260, curve: AnimationConfig.SPRING })
              .combine(TransitionEffect.scale({ x: 0.6, y: 0.6 })))
          }

          Text('忘记密码')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ bottom: 28 })
            .onClick(() => {
              this.onForgotPinClick();
            })
        }
        .width('100%')
        .height('100%')
        .transition(TransitionEffect.OPACITY
          .animation({ duration: 300, curve: AnimationConfig.SPRING_SOFT })
          .combine(TransitionEffect.translate({ x: -60 })))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_main'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .transition(TransitionEffect.OPACITY
      .animation({ duration: 380, curve: AnimationConfig.SPRING_SOFT })
      .combine(TransitionEffect.scale({ x: 1.04, y: 1.04 })))
  }

  // ---------- 功能项构建器 ----------
  @Builder
  FunctionItem(icon: Resource, label: string, action: () => void) {
    QuickTile({ label: label, icon: icon, color: this.brandMain, activate: action }).layoutWeight(1)
  }

  // 鸿蒙 7 悬浮栏一次点击可能先上报首项，再同步上报实际目标。
  // 当前输入事件结束后只提交最后一项。手势翻页不走点击事件，仍由原生 Tabs 跟手处理。
  private queueTabClick(index: number): void {
    this.pendingTabClick = index;
    if (this.tabClickTask >= 0) return;
    this.tabClickTask = setTimeout(() => {
      const target = this.pendingTabClick;
      this.tabClickTask = -1;
      this.pendingTabClick = -1;
      if (!this.pageVisible || !this.navBarVisible || this.isPrivacyLocked) return;
      this.switchMainTab(target);
    }, 0);
  }

  private cancelTabClick(): void {
    if (this.tabClickTask >= 0) clearTimeout(this.tabClickTask);
    this.tabClickTask = -1;
    this.pendingTabClick = -1;
  }

  private switchMainTab(index: number): void {
    this.cancelTabClick();
    const distance = index - this.currentTabIndex;
    if (index < 0 || index > 4 || distance === 0) return;
    // 手势翻页尚未结束时交给原生控制器接管，避免松手回调覆盖新目标。
    if (this.tabInMotion) {
      this.mainTabs.changeIndex(index);
      return;
    }
    // 所有页签点击、快捷入口都只呈现目标内容，移动幅度与跨越的页数无关。
    this.tabOffset = (distance > 0 ? 1 : -1) * (this.isWideScreen ? 108 : 78);
    this.enteringTab = index;
    this.changeMainTab(index);
    this.getUIContext().animateTo({ curve: this.tabCurve }, () => {
      this.enteringTab = -1;
    });
  }

  private beginTabMotion(target: number): void {
    this.tabInMotion = true;
    if (target === 1) this.prepareStats();
  }

  private changeMainTab(index: number): void {
    if (this.currentTabIndex === index) return;
    hapticTick();
    this.currentTabIndex = index;
    if (index === 1) {
      this.prepareStats();
      // 图表入场时复用当前账本的统计结果
      this.playStatReveal();
    } else {
      this.stopStatReveal();
    }
  }

  private openPeriodRecords(): void {
    const range = this.getStatPeriodRange();
    this.showBillsFor(range.start, range.end);
    this.billFilterType = '全部';
  }

  @Builder
  PeriodMetric(title: string, kind: number, suffix: string) {
    Column({ space: 6 }) {
      Text(title).fontSize(14).fontColor($r('app.color.text_secondary'))
      Text((kind === 0 ? this.periodDays : (kind === 1 ? this.periodRecords : this.periodFlows)).toString() + suffix).fontSize(21).fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary')).maxLines(1).minFontSize(14).maxFontSize(21)
    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
  }

  @Builder
  PeriodOverview() {
    Column({ space: 14 }) {
      Row() {
        Text('本期支出').fontSize(15).fontColor($r('app.color.text_secondary'))
        Blank()
        Text(this.statSummaryExpense > 0 ? '看支出明细  ›' : '查看账单  ›').fontSize(14).fontColor(this.brandMain)
          .padding({ top: 8, bottom: 8 }).attributeModifier(PRESS_FEEDBACK)
          .onClick(() => { if (this.statSummaryExpense > 0) this.reviewSpending(); else this.openPeriodRecords(); })
      }.width('100%')
      Text('¥' + this.statSummaryExpense.toFixed(2))
        .fontSize(34).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
        .maxLines(1).minFontSize(18).maxFontSize(34)
      Row({ space: 8 }) {
        PlanMetric({ label: '日均支出', value: this.statSummaryAvgDaily }).layoutWeight(1)
        PlanMetric({ label: '收入', value: this.statSummaryIncome }).layoutWeight(1)
        PlanMetric({ label: '结余', value: this.statSummaryBalance }).layoutWeight(1)
      }.width('100%')
      if (this.statLegendStats.length > 0) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.signal')).fontSize(16).fontColor([this.brandMain])
          Text(this.leadingCategory()).layoutWeight(1).fontSize(14).fontColor(this.brandMain)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([this.brandMain])
        }.width('100%').height(44).padding({ left: 12, right: 12 })
          .backgroundColor(this.brandTint).borderRadius(14).attributeModifier(PRESS_FEEDBACK)
          .onClick(() => { if (this.statLegendStats.length) this.reviewSpending(this.statLegendStats[0].category); })
      }
    }
    .alignItems(HorizontalAlign.Start).width('100%').padding(18).borderRadius(24)
    .backgroundColor($r('app.color.card_bg'))
    .margin({ bottom: 16 })

    Column() {
      Row() {
        Text(this.statLegendStats.length ? '支出分类' : '本期流水')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text(this.statLegendStats.length ? '点分类看明细' : '')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
      }
      .width('100%')
      .margin({ bottom: 12 })

      if (this.statLegendStats.length === 0) {
        if (this.periodLatest.length) {
          ForEach(this.periodLatest, (bill: BillItem) => {
            this.ActivityRow(bill, true)
          }, (bill: BillItem) => bill.id + '_' + this.refreshKey + '_' + this.planDay)
          if (this.periodRecords > this.periodLatest.length) {
            Button('查看全部 ' + this.periodRecords + ' 笔', { buttonStyle: ButtonStyleMode.TEXTUAL })
              .width('100%').height(44).fontColor(this.brandMain).onClick(() => { this.openPeriodRecords(); })
          }
        } else {
          Column({ space: 8 }) {
            Image($r('app.media.wuji_coin')).width(120).height(88).objectFit(ImageFit.Contain).accessibilityLevel('no')
            Text('这个时段还没有账单').fontSize(16).fontColor($r('app.color.text_primary'))
            Button('记一笔').backgroundColor(this.brandDeep).fontColor(Color.White)
              .height(44).margin({ top: 6 }).onClick(() => { this.openAddDialog(); })
          }.width('100%').padding({ top: 12, bottom: 12 })
        }
      } else {
      Stack() {
        Canvas(this.canvasCtx)
          .width('100%')
          .height(this.categoryChartHeight())
          .onReady(() => { this.drawPieChart(); })
          .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions) => {
            const width = newSize.width as number;
            if (width > 0) {
              this.pieCanvasWidth = width;
              this.drawPieChart();
            }
          })
          .accessibilityLevel('no')
        if (!this.isWideScreen) {
          Text(this.statLegendStats.length + ' 类')
            .fontSize(20).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
            .minFontSize(12).maxFontSize(20).maxLines(1).constraintSize({ maxWidth: 78 })
            .accessibilityText('支出共 ' + this.statLegendStats.length + ' 个分类')
        }
      }.width('100%').margin({ bottom: this.isWideScreen ? 12 : 6 })

      Divider()
        .width('100%')
        .height(1)
        .color($r('app.color.border_color'))
        .margin({ bottom: 12 })

      Column() {
        ForEach(this.statLegendStats, (item: ExpenseStat) => {
          Row() {
            Text(item.category)
              .fontSize(14)
              .fontColor($r('app.color.stat_text_color'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: 80 })

            Column() {
              Column()
                .width((this.statSummaryExpense > 0 ? Math.max((item.total / this.statSummaryExpense) * 100, 2) : 0) + '%')
                .height(8)
                .backgroundColor(item.color)
                .borderRadius(12)
            }
            .width('100%')
            .height(8)
            .backgroundColor($r('app.color.border_color'))
            .borderRadius(12)
            .margin({ left: 8, right: 8 })
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            .clip(true)

            Text('¥' + item.total.toFixed(2))
              .fontSize(14)
              .fontColor($r('app.color.stat_text_light'))
              .textAlign(TextAlign.End)
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .borderRadius(8)
          .attributeModifier(PRESS_FEEDBACK)
          .onClick(() => { this.reviewSpending(item.category); })
        }, (item: ExpenseStat) => item.category + '_' + item.total + '_' + this.statSummaryExpense)
      }
      .width('100%')
      }
    }
    .width('100%')
    .backgroundColor($r('app.color.card_bg'))
    .borderRadius(18)
    .padding(16)
    .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
    .margin({ bottom: 16 })
  }

  @Builder
  TrendPanels() {
    if (!this.statLegendStats.length) {
      Column({ space: 14 }) {
        Text('记账概览').fontSize(18).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
        Row({ space: 10 }) {
          this.PeriodMetric('记账天数', 0, ' 天')
          this.PeriodMetric('全部流水', 1, ' 笔')
          this.PeriodMetric('资金往来', 2, ' 笔')
        }.width('100%')
        Divider().color($r('app.color.border_color'))
        Text(this.periodFlows > 0 ? '转账和借还款不计入消费。本期还没有支出。' : '记录支出后，这里会显示消费趋势。')
          .fontSize(14).lineHeight(22).fontColor($r('app.color.text_secondary'))
      }.width('100%').backgroundColor($r('app.color.card_bg')).alignItems(HorizontalAlign.Start)
        .padding(20).borderRadius(20).margin({ bottom: 16 })
    } else {
      Column() {
        Row() {
          Text('支出趋势')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text(this.statSummaryExpense > 0 ? '点选日期查账' : '')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .margin({ bottom: 12 })

        Canvas(this.trendCanvasCtx)
          .onReady(() => { this.drawTrendChart(); })
          .width('100%')
          .height(200)
          .onAreaChange((oldArea: Area, newArea: Area) => {
            // 滚动会持续触发 onAreaChange，仅在宽度真正变化时才重绘
            const width = newArea.width as number;
            if (width > 0 && Math.abs(width - this.trendCanvasWidth) > 0.5) {
              this.trendCanvasWidth = width;
              this.drawTrendChart();
            }
          })
          .onClick((event: ClickEvent) => { this.handleTrendClick(event.x, event.y); })
          .margin({ bottom: 6 })
      }
      .width('100%')
      .backgroundColor($r('app.color.card_bg'))
      .borderRadius(18)
      .padding(16)
      .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
      .margin({ bottom: 16 })


    }
    Column() {
      Row() {
        Text('年度支出趋势')
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Row() {
          Button('<')
            .fontSize(16)
            .padding({ left: 8, right: 8 })
            .backgroundColor(Color.Transparent)
            .fontColor(this.brandMain)
            .onClick(() => {
              this.statYear--;
              this.statYearAmounts = this.getYearlyExpenseData();
              this.drawYearlyTrendChart();
            })
            .margin({ right: 4 })

          Text(this.statYear + '年')
            .fontSize(16)
            .fontColor($r('app.color.text_primary'))

          Button('>')
            .fontSize(16)
            .padding({ left: 8, right: 8 })
            .backgroundColor(Color.Transparent)
            .fontColor(this.brandMain)
            .onClick(() => {
              this.statYear++;
              this.statYearAmounts = this.getYearlyExpenseData();
              this.drawYearlyTrendChart();
            })
            .margin({ left: 4 })
        }
      }
      .width('100%')
      .margin({ bottom: 12 })


      if (this.hasYearExpenses()) {
        Canvas(this.yearCanvasCtx)
          .width('100%')
          .height(200)
          .onReady(() => {
            this.drawYearlyTrendChart();
          })
          .onAreaChange((oldArea: Area, newArea: Area) => {
            // 滚动会持续触发 onAreaChange，仅在宽度真正变化时才重绘
            const width = newArea.width as number;
            if (width > 0 && Math.abs(width - this.yearCanvasWidth) > 0.5) {
              this.yearCanvasWidth = width;
              this.drawYearlyTrendChart();
            }
          })
          .margin({ bottom: 6 })
      } else {
        Column({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.signal')).fontSize(34).fontColor([this.brandMain])
          Text(this.statYear + ' 年还没有支出').fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text('有消费后，可以在这里比较每月开销').fontSize(13).fontColor($r('app.color.text_secondary'))
        }.width('100%').padding({ top: 34, bottom: 40 })
      }
    }
    .width('100%')
    .backgroundColor($r('app.color.card_bg'))
    .borderRadius(18)
    .padding(16)
    .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
    .margin({ bottom: 16 })
  }

  @Builder
  PeriodPick() {
    // 周期滑条：周 / 月 / 年 / 全部 / 范围（系统 TabSegmentButtonV2）
    Row() {
      AppSegment({
        items: this.statPeriodItems,
        trackColor: $r('app.color.card_bg'), selectedFill: this.brandTint, selectedTextColor: this.brandMain,
        pendingIndex: STAT_PERIOD_KEYS.indexOf('range'),
        selected: this.statPeriodIndex(),
        segmentHeight: 40,
        segmentRadius: 20,
        segmentPadding: 3,
        itemHeight: 34,
        itemRadius: 17,
        labelSize: 14,
        onSelect: (index: number) => {
          this.onStatPeriodTap(STAT_PERIOD_KEYS[index]);
        }
      })
    }
    .width('100%')
    .margin({ bottom: 10 })
  }

  @Builder
  PeriodNav() {
    // 周期导航：切换上一/下一周期；范围模式点击文字可重新选择
    Row() {
      if (this.statPeriod === 'week' || this.statPeriod === 'month' || this.statPeriod === 'year') {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(24)
          .fontWeight(FontWeight.Medium)
          .fontColor([this.brandMain])
          .accessibilityText('上一周期')
          .onClick(() => { this.shiftStatPeriod(-1); })
          .padding({ left: 14, right: 10, top: 8, bottom: 8 })
      }

      Text(this.statRangeLabelText)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .opacity(this.statReady ? this.statContentOpacity : 0)
        .scale({ x: this.statContentScale, y: this.statContentScale })
        .onClick(() => {
          if (this.statPeriod === 'range') {
            this.pickStatRange();
          }
        })

      if (this.statPeriod === 'week' || this.statPeriod === 'month' || this.statPeriod === 'year') {
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(24)
          .fontWeight(FontWeight.Medium)
          .fontColor([this.brandMain])
          .accessibilityText('下一周期')
          .onClick(() => { this.shiftStatPeriod(1); })
          .padding({ left: 10, right: 14, top: 8, bottom: 8 })
      }
    }
    .width('100%')
    .margin({ bottom: 12 })
  }

  // 紧凑窗口和放大字体下给小数部分保留完整行宽。
  private stackProfileAmounts(): boolean {
    return !this.isWideScreen && (!this.fitsSixActions || this.fontScaleValue > 1);
  }

  @Builder
  ProfileAmount(label: string, amount: string, color: ResourceColor) {
    if (this.stackProfileAmounts()) {
      Row({ space: 8 }) {
        Text(label).fontSize(14).fontColor($r('app.color.text_secondary'))
        Text(amount).layoutWeight(1).textAlign(TextAlign.End).maxLines(1)
          .fontSize(17).minFontSize(11).maxFontSize(17).fontWeight(FontWeight.Bold).fontColor(color)
      }.width('100%').constraintSize({ minHeight: 46 })
    } else {
      Column({ space: 2 }) {
        Text(label).fontSize(13).fontColor($r('app.color.text_secondary'))
        Text(amount).fontSize(16).minFontSize(10).maxFontSize(16).maxLines(1)
          .fontWeight(FontWeight.Bold).fontColor(color)
      }.width('100%').padding({ top: 12, bottom: 12, left: 4, right: 4 })
        .backgroundColor($r('app.color.card_bg')).borderRadius(18)
        .shadow({ radius: 4, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 1 })
    }
  }

  @Builder
  ProfileAssets() {
    Row() {
      this.ProfileAmount('总资产', this.planMoneyVisible ? '¥' + this.totalAsset.toFixed(2) : '¥••••',
        $r('app.color.text_primary'))
    }.width('100%').attributeModifier(CARD_FEEDBACK)
      .accessibilityGroup(true).accessibilityDescription('查看资产明细')
      .onClick(() => { this.pathStack.pushPathByName('AssetDetailPage', undefined); })
  }

  @Builder
  PersonalOverview() {
    // ===== 1. 用户信息区 =====
    Row() {
      // 头像：华为账号已登录时显示账号头像/昵称首字，点击登录或退出
      Column() {
        if (this.huaweiAccount && this.huaweiAccount.avatarUri.length > 0) {
          Image(this.huaweiAccount.avatarUri)
            .width(72)
            .height(72)
            .borderRadius(36)
            .objectFit(ImageFit.Cover)
        } else {
          Text(this.getAvatarChar())
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_white'))
            .textAlign(TextAlign.Center)
        }
      }
      .width(72)
      .height(72)
      .borderRadius(36)
      .linearGradient({
        angle: 135,
        colors: [[this.brandLight, 0], [this.brandMain, 0.6], [this.brandDeep, 1]]
      })
      .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
      .justifyContent(FlexAlign.Center)
      .margin({ right: 16 })
      .onClick(() => {
        if (this.huaweiAccount) {
          this.onHuaweiAccountRowClick();
        } else if (CLOUD_FEATURES_ENABLED) {
          this.startHuaweiLogin();
        }
      })

      // 用户信息
      Column() {
        Row() {
          Text(this.huaweiAccount && this.huaweiAccount.nickname.length > 0
            ? this.huaweiAccount.nickname : '乌鸡用户')
            .fontSize(20).flexShrink(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('Lv.' + this.getUserLevel())
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_white'))
            .backgroundColor(this.isUserMaxLevel() ?
            $r('app.color.income_gold') : this.brandMain)
            .borderRadius(10)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .margin({ left: 8 })
        }

        // 第一行：记账天数
        Text(`已记账 ${this.getTotalDays()} 天`)
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 2 })
        // 收支笔数作为两个完整短语换行，避免单位单独掉到下一行。
        Flex({ wrap: FlexWrap.Wrap }) {
          Text('收入 ' + this.getTotalIncomeCount() + ' 笔').margin({ right: 10 })
            .fontSize(14).fontColor($r('app.color.text_secondary'))
          Text('支出 ' + this.getTotalExpenseCount() + ' 笔')
            .fontSize(14).fontColor($r('app.color.text_secondary'))
        }.width('100%').margin({ top: 2 })

        Row({ space: 4 }) {
          HandIcon({ name: 'chick', iconSize: 14 })
          Text(this.userXp + ' XP · 宝藏 ' + this.unlockedCount + ' 件')
            .fontSize(12).minFontSize(10).maxFontSize(12).maxLines(1).layoutWeight(1)
            .fontColor($r('app.color.text_secondary'))
        }.width('100%').margin({ top: 8 })

        // 华为账号未登录时的登录提示（调试签名不支持账号登录，隐藏）
        if (!this.huaweiAccount && CLOUD_FEATURES_ENABLED) {
          Text('点击头像登录华为账号 >')
            .fontSize(12)
            .fontColor(this.brandMain)
            .margin({ top: 6 })
        }

        // 升级进度条
        Progress({
          value: this.userProgressDisplay,
          total: 100,
          type: ProgressType.Linear
        })
          .width('100%')
          .height(6)
          .borderRadius(3)
          .color(this.isUserMaxLevel() ?
          $r('app.color.income_gold') : this.brandMain)
          .margin({ top: 6 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      // 进入成就页提示箭头
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(18)
        .fontColor([$r('app.color.text_secondary')])
        .margin({ left: 4 })
    }
    .width('100%')
    .padding({
      top: 16,
      bottom: 16,
      left: 20,
      right: 20
    })
    .backgroundColor($r('app.color.card_bg'))
    .borderRadius(18)
    .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
    .margin({ top: 12,bottom: 16 })
    .onClick(() => {
      this.pathStack.pushPathByName('AchievementPage', undefined);
    })

    if (this.stackProfileAmounts()) {
      Column() {
        this.ProfileAssets()
        Divider().color($r('app.color.border_color'))
        this.ProfileAmount('累计收入', '¥' + this.getTotalIncomeAllTime().toFixed(2), $r('app.color.income_gold'))
        this.ProfileAmount('累计支出', '¥' + this.getTotalExpenseAllTime().toFixed(2), $r('app.color.expense_red'))
      }.width('100%').padding({ left: 16, right: 16, top: 4, bottom: 4 })
        .backgroundColor($r('app.color.card_bg')).borderRadius(18).margin({ bottom: 16 })
    } else {
      Row({ space: 10 }) {
        Column() {
          this.ProfileAssets()
        }.layoutWeight(1)
        Column() {
          this.ProfileAmount('累计收入', '¥' + this.getTotalIncomeAllTime().toFixed(2), $r('app.color.income_gold'))
        }.layoutWeight(1)
        Column() {
          this.ProfileAmount('累计支出', '¥' + this.getTotalExpenseAllTime().toFixed(2), $r('app.color.expense_red'))
        }.layoutWeight(1)
      }.width('100%').margin({ bottom: 16 })
    }

    // ===== 3. 功能入口网格（2×4） =====
    Column() {
      Row() {
        this.FunctionItem($r('sys.symbol.flag_checkered'), '存钱目标', () => {
          this.openWallet('saving');
        })
        this.FunctionItem($r('sys.symbol.creditcard'), '预算管理', () => {
          this.openSetBudgetDialog();
        })
        this.FunctionItem($r('sys.symbol.share'), '导出账单', () => {
          this.showExportSheet = true;
        })
        this.FunctionItem($r('sys.symbol.doc_zipper'), '报销包', () => {
          this.openExpensePackSheet();
        })
      }
      .width('100%')
      .margin({ bottom: 4 })

      Row() {
        this.FunctionItem($r('sys.symbol.square_and_arrow_down'), '导入账单', () => {
          this.chooseImportSource();
        })
        this.FunctionItem($r('sys.symbol.square_grid_2x2'), '分类管理', () => {
          this.openCategoryManager();
        })
        this.FunctionItem($r('sys.symbol.label'), '标签管理', () => {
          this.pathStack.pushPathByName('TagManagePage', undefined);
        })
        this.FunctionItem($r('sys.symbol.externaldrive'), '数据备份', () => {
          this.exportData();
        })
      }
      .width('100%')
    }
    .width('100%')
    .padding(12)
    .backgroundColor($r('app.color.card_bg'))
    .borderRadius(22)
    .margin({ bottom: 16 })
  }

  @Builder
  PersonalSettings() {
        // ===== 4. 设置列表 =====
        Column() {
          // 标题行：左对齐，但文字稍微右移一点
          Row() {
            Text('账本与记录')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .margin({ left: 4 })   // ✅ 右移 4px
          }
          .width('100%')
          .margin({ bottom: 14 })    // ✅ 改为 14，与选项间距保持一致

          // 新手引导：重新体验引导介绍页（设置列表第一项）
          Row() {
            SymbolGlyph($r('sys.symbol.lightbulb'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('新手引导')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            hapticTick();
            this.pathStack.pushPathByName('GuideIntroPage', undefined);
          })

          // 账本管理
          Row() {
            SymbolGlyph($r('sys.symbol.book'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('账本管理')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
    this.pathStack.pushPathByName('LedgerManagePage', undefined);
          })

          // 周期账单
          Row() {
            SymbolGlyph($r('sys.symbol.calendar_badge_clock'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('周期账单')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.pathStack.pushPathByName('RecurringManagePage', undefined);
          })

          // AA 分账
          Row() {
            SymbolGlyph($r('sys.symbol.person_2'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('AA 分账')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.openCampusTool('SplitBillPage');
          })

          // 报销台账
          Row() {
            SymbolGlyph($r('sys.symbol.doc_zipper'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('报销台账')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.openCampusTool('ReimbursePage');
          })

          // 预期收入
          Row() {
            SymbolGlyph($r('sys.symbol.hourglass'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('预期收入')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.openCampusTool('ExpectedIncomePage');
          })

          // 往来账（借出 / 借入）
          Row() {
            SymbolGlyph($r('sys.symbol.person_2'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('往来账')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.openCampusTool('PendingPage');
          })

          // 回收站
          Row() {
            SymbolGlyph($r('sys.symbol.trash'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('回收站')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.pathStack.pushPathByName('RecycleBinPage', undefined);
          })

          Text('隐私与安全').fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary')).alignSelf(ItemAlign.Start)
            .margin({ top: 22, bottom: 6 })
          // 隐私锁
          Row() {
            SymbolGlyph($r('sys.symbol.lock'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('隐私锁')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            Text(this.privacyLockEnabled ? '已开启' : '未开启')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .margin({ right: 8 })
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.onPrivacyLockRowClick();
          })

          // 指纹解锁（隐私锁开启且设备有指纹模块时才显示，开启前需先验证指纹）
          if (this.privacyLockEnabled && this.fingerprintSupported) {
            Row() {
              SymbolGlyph($r('sys.symbol.touchid'))
                .fontSize(20)
                .fontColor([$r('app.color.text_secondary')])
                .margin({ right: 8 })
              Text('指纹解锁')
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.fingerprintUnlockEnabled })
                .selectedColor(this.brandMain)
                .onChange((isOn: boolean) => {
                  this.onFingerprintToggleChange(isOn);
                })
            }
            .width('100%')
            .padding({ top: 14, bottom: 14 })
            .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          }

          Text('显示与反馈').fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary')).alignSelf(ItemAlign.Start)
            .margin({ top: 22, bottom: 6 })
          // 深色模式（大字号下允许分段控件换行，避免标题被挤成竖排）
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Center }) {
            Row() {
              SymbolGlyph($r('sys.symbol.moon'))
                .fontSize(20)
                .fontColor([$r('app.color.text_secondary')])
                .margin({ right: 8 })
              Text('深色模式')
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
            }

            AppSegment({
              items: this.themeItems,
              selected: this.userTheme === 'light' ? 0 : (this.userTheme === 'dark' ? 1 : 2),
              trackColor: Color.Transparent, selectedFill: $r('app.color.category_btn_bg'), selectedTextColor: this.brandMain,
              segmentHeight: 34, segmentPadding: 2, itemHeight: 30, itemRadius: 12, labelSize: 14,
              onSelect: (index: number) => {
                hapticTick();
                this.switchTheme(index === 0 ? 'light' : (index === 1 ? 'dark' : 'system'));
              }
            }).width(this.fontScaleValue > 1.15 ? 252 : 222).margin({ top: 2, bottom: 2 })
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })

          // 字体大小（适老模式）：标准 / 大 / 特大三档，通过应用级字体缩放全局生效
          // 大字号下允许分段控件换行，避免标题被挤成竖排
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Center }) {
            Row() {
              SymbolGlyph($r('sys.symbol.textformat_size_square'))
                .fontSize(20)
                .fontColor([$r('app.color.text_secondary')])
                .margin({ right: 8 })
              Text('字体大小')
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
            }

            Row() {
              AppSegment({
                items: this.fontScaleItems,
                selected: this.fontScaleIndex(),
                segmentHeight: 34,
                segmentRadius: 17,
                segmentPadding: 3,
                itemHeight: 28,
                itemRadius: 14,
                labelSize: 14,
                onSelect: (index: number) => {
                  this.switchFontScale(index === 0 ? 1.0 : (index === 1 ? 1.15 : 1.3));
                }
              })
            }
            .width(170)
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })

          // 主题颜色
          Row() {
            // 当前主题色预览圆点
            Column()
              .width(20)
              .height(20)
              .borderRadius(10)
              .backgroundColor(this.brandMain)
              .margin({ right: 10 })
            Text('主题颜色')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            Text(BRAND_THEMES[this.brandThemeIndex].name)
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .margin({ right: 8 })
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(16)
              .fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
          .onClick(() => {
            this.brandThemeDialogController.open();
          })

          // 触感反馈
          Column() {
            Row() {
              SymbolGlyph($r('sys.symbol.hand_tap'))
                .fontSize(20)
                .fontColor([$r('app.color.text_secondary')])
                .margin({ right: 8 })
              Text('触感反馈')
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.hapticEnabled })
                .selectedColor(this.brandMain)
                .onChange((isOn: boolean) => {
                  if (isOn === this.hapticEnabled) {
                    return;
                  }
                  this.hapticEnabled = isOn;
                  this.saveHapticEnabled(isOn);
                  if (isOn) {
                    // 开启时轻震一下，直观确认生效
                    hapticTick();
                  }
                })
            }
            .width('100%')
            .padding({ top: 14, bottom: 14 })

            if (this.hapticEnabled) {
              // 振动强度：滑块调节，拖动时实时震动预览
              Column() {
                Row() {
                  Text('振动强度')
                    .fontSize(15)
                    .fontColor($r('app.color.text_secondary'))
                    .layoutWeight(1)
                  Text(this.hapticIntensity < 40 ? '轻' : (this.hapticIntensity < 70 ? '中' : '强'))
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.brandMain)
                }
                .width('100%')

                Slider({
                  value: this.hapticIntensity,
                  min: 10,
                  max: 100,
                  step: 10,
                  style: SliderStyle.OutSet
                })
                  .selectedColor(this.brandMain)
                  .trackColor($r('app.color.category_btn_bg'))
                  .blockColor(this.brandMain)
                  .width('100%')
                  .margin({ top: 2 })
                  .onChange((value: number, mode: SliderChangeMode) => {
                    const rounded: number = Math.round(value / 10) * 10;
                    if (rounded === this.hapticIntensity) {
                      return;
                    }
                    this.hapticIntensity = rounded;
                    this.saveHapticIntensity(rounded);
                    // 拖动过程中实时预览当前强度的震动
                    hapticTick();
                  })
              }
              .width('100%')
              .padding({ bottom: 14 })
            }
          }
          .width('100%')
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })

          Text('快捷操作与提醒').fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary')).alignSelf(ItemAlign.Start)
            .margin({ top: 22, bottom: 6 })
          // 摇一摇快捷记账：开关默认关闭，首次开启弹引导确认
          Column() {
            Row() {
              SymbolGlyph($r('sys.symbol.waveform'))
                .fontSize(20)
                .fontColor([$r('app.color.text_secondary')])
                .margin({ right: 8 })
              Text('摇一摇快捷记账')
                .fontSize(16)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.shakeQuickAddEnabled })
                .selectedColor(this.brandMain)
                .onChange((isOn: boolean) => {
                  if (isOn === this.shakeQuickAddEnabled) {
                    return;
                  }
                  if (isOn) {
                    // 首次开启：先引导确认，取消则不开启
                    this.confirmEnableShakeQuickAdd();
                  } else {
                    this.applyShakeQuickAdd(false);
                  }
                })
            }
            .width('100%')
            .padding({ top: 14, bottom: 14 })

            if (this.shakeQuickAddEnabled) {
              Text('摇一摇手机即可快速打开「记一笔」')
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .padding({ bottom: 12 })
            }
          }
          .width('100%')
          .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })

          // 记账提醒（调试签名不支持代理提醒，隐藏）
          if (CLOUD_FEATURES_ENABLED) {
            Column() {
              Row() {
                SymbolGlyph($r('sys.symbol.bell'))
                  .fontSize(20)
                  .fontColor([$r('app.color.text_secondary')])
                  .margin({ right: 8 })
                Text('记账提醒')
                  .fontSize(16)
                  .fontColor($r('app.color.text_primary'))
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.isReminderOn })
                  .selectedColor(this.brandMain)
                  .onChange((isOn: boolean) => {
                    // 发布失败后开关回弹会再次触发 onChange，此处忽略与当前状态一致的重复回调
                    if (isOn === this.isReminderOn) {
                      return;
                    }
                    this.setReminderOnAnimated(isOn);
                    this.onReminderToggle(isOn);
                  })
              }
              .width('100%')
              .padding({ top: 14, bottom: 14 })
              .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })

              if (this.isReminderOn) {
                // 开关展开/收起时，下方设置项带过渡动画
                Column() {
                  // 提醒时间
                  Row() {
                    SymbolGlyph($r('sys.symbol.clock'))
                      .fontSize(20)
                      .fontColor([$r('app.color.text_secondary')])
                      .margin({ right: 8 })
                    Text('提醒时间')
                      .fontSize(16)
                      .fontColor($r('app.color.text_primary'))
                    Blank()
                    Text(this.formatReminderTime())
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.brandMain)
                      .margin({ right: 8 })
                    SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([$r('app.color.text_secondary')])
                  }
                  .width('100%')
                  .padding({ top: 14, bottom: 14 })
                  .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
                  .onClick(() => {
                    this.showReminderTimePicker();
                  })

                  // 提醒频率
                  Row() {
                    SymbolGlyph($r('sys.symbol.calendar'))
                      .fontSize(20)
                      .fontColor([$r('app.color.text_secondary')])
                      .margin({ right: 8 })
                    Text('提醒频率')
                      .fontSize(16)
                      .fontColor($r('app.color.text_primary'))
                    Blank()
                    Text(this.formatReminderDays())
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.brandMain)
                      .margin({ right: 8 })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .constraintSize({ maxWidth: '45%' })
                    SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([$r('app.color.text_secondary')])
                  }
                  .width('100%')
                  .padding({ top: 14, bottom: 14 })
                  .border({ width: { bottom: 1 }, color: $r('app.color.border_color') })
                  .onClick(() => {
                    this.showReminderWeekPicker();
                  })
                }
                .width('100%')
                .transition(TransitionEffect.OPACITY
                  .animation({ curve: AnimationConfig.SPRING })
                  .combine(TransitionEffect.translate({ y: -12 })))
              }
            }
            .width('100%')
          }

          Text('关于').fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary')).alignSelf(ItemAlign.Start)
            .margin({ top: 22, bottom: 6 })
          // 关于应用
          Row() {
            SymbolGlyph($r('sys.symbol.info_circle'))
              .fontSize(20)
              .fontColor([$r('app.color.text_secondary')])
              .margin({ right: 8 })
            Text('关于应用')
              .fontSize(16)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text('v1.6.0')
              .fontSize(16)
              .fontColor($r('app.color.text_secondary'))
              .margin({ right: 8 })
            SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor([$r('app.color.text_secondary')])
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .onClick(() => {
            this.showAboutDialog();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
        .backgroundColor($r('app.color.card_bg'))
        .borderRadius(18)
        .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
        .margin({ bottom: 16 })
  }

  @Builder
  ProfileFooter() {
    // ===== 5. 底部版本信息 =====
    Column() {
      Text('乌鸡记账 v1.6.0')
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
      Text('记下日常，攒下期待')
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
    }
      .padding({ top: 8, bottom: 30 })
      .alignSelf(ItemAlign.Center)
  }

  @Builder
  MainPanels() {
        // ============================================
        // ========== 记账页（Tab 0） ==========
        // ============================================
        TabContent() {
          Stack({ alignContent: Alignment.Bottom }) {
            Column() {
            Row() {
              Text('乌鸡记账').fontSize(24).minFontSize(12).maxFontSize(24).maxLines(1)
                .fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).flexShrink(1)
              Column() {
                this.LedgerChip()
              }.margin({ left: 8 })
              Blank()
              Button() {
                SymbolGlyph($r('sys.symbol.magnifyingglass')).fontSize(22).fontColor([$r('app.color.text_primary')])
              }.width(44).height(44).backgroundColor(Color.Transparent).accessibilityText('搜索账单')
                .onClick(() => { this.pathStack.pushPathByName('SearchPage', undefined); })
              Stack({ alignContent: Alignment.Center }) {
                Button({ type: ButtonType.Circle }) {
                  SymbolGlyph($r('sys.symbol.bell'))
                    .fontSize(22).fontColor([$r('app.color.text_primary')])
                    .rotate({ angle: this.bellRotate, centerX: '50%', centerY: '15%' })
                }
                .width(44).height(44).padding(0).backgroundColor(Color.Transparent)
                .accessibilityText(this.unreadCount > 0 ? '提醒中心，' + this.unreadCount + '条未读' : '提醒中心')
                .onClick(() => { this.openReminderCenter(); })
                if (this.unreadCount > 0) {
                  Text(this.unreadCount > 99 ? '99+' : `${this.unreadCount}`)
                    .fontSize(9)
                    .fontColor($r('app.color.text_white'))
                    .backgroundColor($r('app.color.expense_red'))
                    .borderRadius(8)
                    .constraintSize({ minWidth: 14 })
                    .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                    .translate({ x: 11, y: -10 }).hitTestBehavior(HitTestMode.None)
                    .scale({ x: this.badgeScale, y: this.badgeScale })
                    .transition(TransitionEffect.OPACITY
                      .animation({ curve: AnimationConfig.SPRING })
                      .combine(TransitionEffect.scale({ x: 0.3, y: 0.3 })))
                }
              }
              .width(44)
              .height(44)
              .bindSheet($$this.showReminderSheet, this.ReminderSheetBuilder(), nativeSheet({
                onAppear: () => { this.startReminderPulse(); },
                onDisappear: () => { this.onReminderSheetGone(); },
                preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
                width: this.isWideScreen ? 584 : undefined,
                height: this.isWideScreen ? 460 : SheetSize.MEDIUM,
                dragBar: true,
                showClose: true,
                backgroundColor: $r('app.color.glass_bg'),
                blurStyle: BlurStyle.COMPONENT_THICK
              }))
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.ellipsis_circle')).fontSize(22).fontColor([$r('app.color.text_primary')])
              }.width(44).height(44).padding(0).backgroundColor(Color.Transparent)
                .accessibilityText('导入、导出与备份').attributeModifier(PRESS_FEEDBACK)
                .bindMenu([
                  {
                    value: '导出账单', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_up_right')),
                    action: () => { this.showExportSheet = true; }
                  },
                  {
                    value: '导入微信账单', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.message')),
                    action: () => {
                      this.importBillsFromFile('wechat');
                    }
                  },
                  {
                    value: '导入支付宝账单', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.wallet')),
                    action: () => {
                      this.importBillsFromFile('alipay');
                    }
                  },
                  {
                    value: '备份数据', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.square_and_arrow_down')),
                    action: () => { this.exportData(); }
                  },
                  {
                    value: '恢复数据', symbolIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_counterclockwise')),
                    action: () => { this.importData(); }
                  }
                ], this.headerMenu)
              if (this.isWideScreen) {
                Row() {
                  this.NewBillButton()
                }.margin({ left: 16 })
              }
            }
            .width('100%')
            .padding({ left: this.isWideScreen ? 24 : 16, right: this.isWideScreen ? 24 : 12,
              top: this.statusBarVp + 10, bottom: this.isWideScreen ? 16 : 12 })
            this.HomeBody()
            }.height('100%').width('100%').constraintSize({ maxWidth: this.isWideScreen ? 1184 : '100%' })
          }.width('100%').height('100%')
            .translate({ x: this.enteringTab === 0 ? this.tabOffset : 0 })
            .opacity(this.enteringTab === 0 ? this.tabStartOpacity : 1)
        }
        .tabBar(this.mainTabStyle('记账', $r('sys.symbol.house')))

        // ============================================
        // ========== 统计页（Tab 1）==========
        // ============================================
        TabContent() {
          Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            // 顶部玻璃栏：初始全透明，随内容滚动渐显毛玻璃+发丝线（系统应用式透明过渡）
            Column() {
            Row()
              .width('100%')
              .height(this.statusBarVp + 10)
              .backgroundColor(Color.Transparent)
              .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
              .flexShrink(0)

            Row() {
              Text('收支复盘')
                .fontSize(24).minFontSize(16).maxFontSize(24).maxLines(1).flexShrink(1)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Column() {
                this.LedgerChip()
              }.margin({ left: 8, right: 8 })
              Blank()
              Row() {
                SymbolGlyph($r('sys.symbol.doc_plaintext'))
                  .fontSize(16)
                  .fontColor([this.brandMain])
                Text('报告')
                  .fontSize(13)
                  .fontColor(this.brandMain)
                  .margin({ left: 4 })
              }
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .backgroundColor($r('app.color.category_btn_bg'))
              .borderRadius(16)
              .attributeModifier(PRESS_FEEDBACK)
              .bindMenu(this.reportMenuBuilder, this.headerMenu)
            }
            .width('100%')
            .margin({ top: 10, bottom: 4 })

            if (this.isWideScreen) {
              Row({ space: 18 }) {
                Column() {
                  this.PeriodPick()
                }.layoutWeight(46)
                Column() {
                  this.PeriodNav()
                }.layoutWeight(54)
              }.width('100%').margin({ top: 8 })
            } else {
              this.PeriodPick()
              this.PeriodNav()
            }
            }
            .width('100%')
            .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])

            Scroll(this.statsScrollScroller) {
              Column() {
                if (this.isWideScreen) {
                  Row({ space: 18 }) {
                    Column() {
                      this.PeriodOverview()
                    }.layoutWeight(46)
                    Column() {
                      this.TrendPanels()
                    }.layoutWeight(54)
                  }.width('100%').alignItems(VerticalAlign.Top)
                } else {
                  this.PeriodOverview()
                  this.TrendPanels()
                }
                // 尾部占位：避开悬浮页签栏（栏高 56 + 底边距 navBarVp + 呼吸空间）
                Row()
                  .width('100%')
                  .height(this.navBarVp + (this.isWideScreen ? 84 : 68))
              }
              .width('100%')
              .padding({ bottom: 0 })
              .opacity(this.statReady ? this.statContentOpacity : 0)
              .scale({ x: this.statContentScale, y: this.statContentScale })
            }
            .align(Alignment.Top)
            .margin({ top: this.isWideScreen ? 12 : 0 })
            .width('100%')
            .layoutWeight(1)
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
          }
          .width('100%')
          .height('100%')
          .padding({ left: 20, right: 20})
          .backgroundColor(Color.Transparent)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .constraintSize({ maxWidth: this.isWideScreen ? 1184 : '100%' })
          }.width('100%').height('100%')
            .translate({ x: this.enteringTab === 1 ? this.tabOffset : 0 })
            .opacity(this.enteringTab === 1 ? this.tabStartOpacity : 1)
        }
        .onWillShow(() => { this.prepareStats(); })
        .tabBar(this.mainTabStyle('统计', $r('sys.symbol.signal')))

        // ============================================
        // ========== 账单页（Tab 2）==========
        // ============================================
        TabContent() {
          Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            // 顶部玻璃栏：初始全透明，随内容滚动渐显毛玻璃+发丝线（系统应用式透明过渡）
            Column() {
            Row()
              .width('100%')
              .height(this.statusBarVp + 10)
              .backgroundColor(Color.Transparent)
              .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
              .flexShrink(0)

            Row() {
              Text('账单')
                .fontSize(24).minFontSize(16).maxFontSize(24).maxLines(1).flexShrink(1)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Column() {
                this.LedgerChip()
              }
              .margin({ left: 10, right: 8 })
              Blank()

              Button() {
                SymbolGlyph($r('sys.symbol.plus')).fontSize(18).fontColor([Color.White])
              }.backgroundColor(this.brandDeep).width(38).height(38).margin({ right: 8 })
                .accessibilityText('记一笔').onClick(() => { this.addFromBillView(); })

              // 视图切换：列表 / 日历（系统 TabSegmentButtonV2 图标分段）
              Row() {
                AppSegment({
                  items: this.billViewItems,
                  trackColor: $r('app.color.card_bg'), selectedFill: this.brandTint, selectedTextColor: this.brandMain,
                  selected: this.billViewMode === 'calendar' ? 1 : 0,
                  segmentHeight: 38,
                  segmentRadius: 19,
                  segmentPadding: 3,
                  itemHeight: 32,
                  itemRadius: 17,
                  symbolSize: 18,
                  onSelect: (index: number) => {
                    this.switchBillViewMode(index === 0 ? 'list' : 'calendar');
                  }
                })
              }
              .width(this.isWideScreen ? 118 : 96)

            }
            .width('100%')
            .margin({ top: 10, bottom: 12 })
            }
            .width('100%')
            .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])

            if (this.billViewMode === 'list') {
            Row({ space: this.isWideScreen ? 18 : 0 }) {
              if (this.isWideScreen) {
                Scroll() {
                  Column({ space: 14 }) {
                    MonthDesk({
                      title: '按日查账', year: this.billViewYear, month: this.billViewMonth, today: this.planDay,
                      selected: this.billFilterDateStart === this.billFilterDateEnd ? this.billFilterDateStart : 0,
                      cents: this.calendarTotals(this.billViewYear, this.billViewMonth), showMoney: this.planMoneyVisible,
                      pick: (day: number) => { this.selectDeskDay(day, false); },
                      shift: (step: number) => {
                        this.billFilterDateStart = 0;
                        this.billFilterDateEnd = 0;
                        this.switchBillMonth(step);
                      }
                    })
                    if (this.billSummaryPinned) {
                      this.BillSummaryCard()
                    }
                  }.width('100%').padding({ bottom: this.navBarVp + (this.isWideScreen ? 84 : 68) })
                }.height('100%').layoutWeight(43).align(Alignment.Top).scrollBar(BarState.Off)
              }
            Column() {
            // 月份切换 + 筛选入口（仅列表模式）：从标题栏移到内容区顶部，避免与日历视图切换控件冲突
            Row() {
              // 筛选：类型/分类/来源/金额区间/日期范围（跨月）；有条件生效时高亮
              Button() {
                Row({ space: 4 }) {
                  SymbolGlyph($r('sys.symbol.line_3_horizontal'))
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor([this.hasActiveBillFilters() ? this.brandMain : $r('app.color.text_secondary')])
                  Text('筛选')
                    .fontSize(13)
                    .fontWeight(this.hasActiveBillFilters() ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(this.hasActiveBillFilters() ? this.brandMain : $r('app.color.text_secondary'))
                }
              }
              .backgroundColor($r('app.color.card_bg'))
              .border({
                width: 1,
                color: this.hasActiveBillFilters() ? this.brandMain : $r('app.color.border_color')
              })
              .borderRadius(19)
              .height(38)
              .padding({ left: 14, right: 14 })
              .margin({ right: 8 })
              .onClick(() => { this.showBillFilterSheet = true; })
              .bindSheet($$this.showBillFilterSheet, this.BillFilterBuilder(), nativeSheet({
                preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
                width: this.isWideScreen ? 584 : undefined,
                maskColor: '#65050914',
                detents: [SheetSize.MEDIUM, SheetSize.LARGE],
                showClose: true
              }))

              Blank()

              Row() {
                SymbolGlyph($r('sys.symbol.chevron_left'))
                  .fontSize(18)
                  .fontWeight(FontWeight.Medium)
                  .fontColor([this.brandMain])
                  .visibility(this.billFilterRangeActive() ? Visibility.None : Visibility.Visible)
                  .accessibilityText('上个月')
                  .onClick(() => { this.goBillPrevMonth(); })
                  .padding({ left: 10, right: 4, top: 8, bottom: 8 })

                Text(this.getBillViewRangeLabel())
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .constraintSize({ minWidth: 84, maxWidth: 155 })
                  .minFontSize(10).maxFontSize(14).maxLines(1)
                  .textAlign(TextAlign.Center)
                  .onClick(() => {
                    // 自定义范围生效时点击标题回到筛选面板调整
                    if (this.billFilterRangeActive()) {
                      this.showBillFilterSheet = true;
                      return;
                    }
                    this.monthPickerController = new CustomDialogController({
                      builder: MonthPickerDialog({
                        selectedDate: new Date(this.billViewYear, this.billViewMonth - 1, 1),
                        onConfirm: (year: number, month: number) => {
                          const delta: number = (year * 12 + month) - (this.billViewYear * 12 + this.billViewMonth);
                          this.switchBillMonth(delta, year, month);
                        }
                      }),
                      autoCancel: true,
                      alignment: DialogAlignment.Center,
                      customStyle: true,
                      maskColor: 'rgba(0, 0, 0, 0.4)'
                    });
                    this.monthPickerController.open();
                  })

                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(18)
                  .fontWeight(FontWeight.Medium)
                  .fontColor([this.brandMain])
                  .visibility(this.billFilterRangeActive() ? Visibility.None : Visibility.Visible)
                  .accessibilityText('下个月')
                  .onClick(() => { this.goBillNextMonth(); })
                  .padding({ left: 4, right: 10, top: 8, bottom: 8 })
              }
              .height(38)
              .borderRadius(19)
              .border({ width: 1, color: $r('app.color.border_color') })
              .backgroundColor($r('app.color.card_bg'))
            }
            .width('100%')
            .margin({ bottom: 12 })

            if (this.hasActiveBillFilters()) {
              Row() {
                Text(this.billFilterType + (this.billFilterCategories.length ? ' · ' + this.billFilterCategories.join('、') : '') +
                  (this.billFilterTag ? ' · #' + this.billFilterTag : '') + '  ·  ' + this.getBillViewBills().length + ' 笔')
                  .fontSize(13).fontColor($r('app.color.text_primary')).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                Text('清除筛选  ×').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.brandMain)
                  .padding(10).attributeModifier(PRESS_FEEDBACK).onClick(() => { this.clearBillFilters(); })
              }.width('100%').padding({ left: 12, right: 2 }).backgroundColor($r('app.color.category_btn_bg')).borderRadius(14)
            }
            // 标签筛选（无标签时隐藏）
            if (this.getAllTags().length > 0) {
              Scroll() {
                Row() {
                  ForEach(this.getAllTags(), (tag: string) => {
                    Text('#' + tag)
                      .fontSize(13)
                      .fontColor(this.billFilterTag === tag ? this.brandMain : $r('app.color.text_secondary'))
                      .fontWeight(this.billFilterTag === tag ? FontWeight.Bold : FontWeight.Normal)
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .borderRadius(8)
                      .backgroundColor(this.billFilterTag === tag ? $r('app.color.category_btn_bg') : Color.Transparent)
                      .onClick(() => {
                        this.billFilterTag = this.billFilterTag === tag ? '' : tag;
                      })
                      .flexShrink(0)
                  }, (tag: string) => tag)
                }
                .padding({ left: 4, right: 4 })  // Row 的 padding
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
              .height(40)
              .padding({ bottom: 0 })
              .translate({ x: this.billContentShiftX })
              .opacity(this.billContentAlpha)
            }

            Row()
              .width('100%')
              .height(8)

            // ===== 汇总卡片：固定时常驻顶部，未固定时作为列表首项随账单滚动 =====
            if (!this.isWideScreen && this.billSummaryPinned) {
              Column() {
                this.BillSummaryCard()
              }
              .width('100%')
              .translate({ x: this.billContentShiftX })
              .opacity(this.billContentAlpha)
            }

            // ===== 按日期分组的账单列表：首屏骨架 → 空状态 → 真实列表 =====
            if (!this.firstLoadDone) {
              // 首屏加载中：骨架屏占位
              Scroll() {
                BillListSkeleton()
              }
              .width('100%')
              .layoutWeight(1)
              .align(Alignment.Top)
              .scrollBar(BarState.Off)
              .edgeEffect(EdgeEffect.None)
              .translate({ x: this.billContentShiftX })
              .opacity(this.billContentAlpha)
            } else if (this.getBillViewBills().length === 0) {
              // 本月无账单：空状态引导（有筛选条件时提示调整筛选）
              Column() {
                EmptyState({
                  emptyTitle: this.hasActiveBillFilters() ? '没有符合条件的账单' : '本月暂无账单',
                  emptySubtitle: this.hasActiveBillFilters() ? '试试调整筛选条件或查看全部账单' : '记录第一笔，开始看清每一分开销',
                  iconTint: this.brandMain
                })

                Button(this.hasActiveBillFilters() ? '清除筛选' : '记一笔')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_white'))
                  .backgroundColor(this.brandMain)
                  .height(36)
                  .borderRadius(18)
                  .padding({ left: 20, right: 20 })
                  .accessibilityText(this.hasActiveBillFilters() ? '清除筛选' : '记一笔')
                  .onClick(() => {
                    hapticTick();
                    if (this.hasActiveBillFilters()) this.clearBillFilters();
                    else this.openAddDialog();
                  })
              }
              .width('100%')
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
              .translate({ x: this.billContentShiftX })
              .opacity(this.billContentAlpha)
            } else {
            List({ scroller: this.billListScroller, space: 12 }) {
              // 未固定时：汇总卡作为列表第一项，下滑即滚走，账单可视面积更大
              if (!this.billSummaryPinned) {
                ListItem() {
                  Column() {
                    this.BillSummaryCard()
                  }
                  .width('100%')
                }
              }
              ForEach(this.getBillDayGroups(), (group: DayBillGroup) => {
                ListItem() {
                  Column() {
                    // 卡片头：左日期 右当日收支
                    Row() {
                      Text(this.formatBillDayHeader(group.date))
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_secondary'))
                      Blank()
                      Text(this.getBillDaySummaryText(group))
                        .fontSize(13)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, top: 12, bottom: 6 })

                    // 当日账单
                    ForEach(group.bills, (item: BillItem, idx: number) => {
                      Column() {
                        if (idx > 0) {
                          Divider().color($r('app.color.border_color')).strokeWidth(0.5)
                        }
                        this.ActivityRow(item, false)
                      }.width('100%').padding({ left: 16, right: 12 })
                    }, (item: BillItem) => item.id + '_' + this.refreshKey)
                  }
                  .width('100%')
                  .backgroundColor($r('app.color.card_bg'))
                  .borderRadius(18)
                  .shadow({ radius: 20, color: $r('app.color.shadow_color'), offsetX: 0, offsetY: 8 }).border({ width: 1, color: $r('app.color.border_color') })
                }
                .transition(this.itemTransitionEffect)
              }, (group: DayBillGroup) => group.date + '_' + this.refreshKey + '_' +
                group.bills.map((bill: BillItem) => bill.id).join(','))

              // 尾部占位：滚动尽头末卡完全露出悬浮页签栏上方（栏体贴底后视区更深）
              ListItem() {
                Column()
                  .width('100%')
                  .height(190)
              }
              .backgroundColor(Color.Transparent)
            }
            .width('100%')
            .height('100%')
            .layoutWeight(1)
            .backgroundColor(Color.Transparent)
            .scrollBar(BarState.Off)
            .margin({ bottom: 16 })
            .translate({ x: this.billContentShiftX })
            .opacity(this.billContentAlpha)
            .edgeEffect(EdgeEffect.Spring)
            .chainAnimation(true)
            }
            }.layoutWeight(57).height('100%')
            }.alignItems(VerticalAlign.Top).width('100%')
            .layoutWeight(1)
            .transition(segmentSwap(-1))
            } else {
              // 日历形式
              Column() {
                CalendarTab({
                  bills: this.ledgerBills, embedded: true,
                  initialMonth: new Date(this.billViewYear, this.billViewMonth - 1, 1).getTime(),
                  onMonthChanged: (year: number, month: number) => {
                    this.billViewYear = year;
                    this.billViewMonth = month;
                    if (this.billFilterRangeActive()) this.clearBillFilters();
                  }
                })
              }
              .width('100%')
              .layoutWeight(1)
              .transition(segmentSwap(1))
            }
          }
          .width('100%')
          .height('100%')
          .padding({ left: 20, right: 20 })
          .backgroundColor(Color.Transparent)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .constraintSize({ maxWidth: this.isWideScreen ? 1184 : '100%' })
          }.width('100%').height('100%')
            .translate({ x: this.enteringTab === 2 ? this.tabOffset : 0 })
            .opacity(this.enteringTab === 2 ? this.tabStartOpacity : 1)
        }
        .tabBar(this.mainTabStyle('账单', $r('sys.symbol.doc_text')))


        // ============================================
        // ========== 财富页面（Tab 3） ==========
        // ============================================
        TabContent() {
          Stack({ alignContent: Alignment.Bottom }) {
            Column() {
              WealthTab({
                bills: this.bills,
                active: this.currentTabIndex === 3,
                dayStart: this.planDay,
                revision: this.refreshKey + this.budgetRevision,
                totalAsset: this.totalAsset,
                planned: this.campus.cycle.payday > 0,
                cash: this.currentCash(),
                savingsReserve: this.campus.cycle.savings,
                accountRevision: this.accountRevision,
                onPlanChanged: () => { this.loadCampusBudget(); },
                openPlan: () => { this.openPlanner(false); },
                onVisibility: (visible: boolean) => { this.planMoneyVisible = visible; },
                navPathStack: this.pathStack,
                onAssetsChanged: () => { this.loadTotalAsset(); },
                onWealthDataChanged: () => { this.loadReminderData(); }
              })
                .width('100%')
                .height('100%')
            }
            .width('100%')
            .height('100%')
            .constraintSize({ maxWidth: this.isWideScreen ? 1184 : '100%' })
          }.width('100%').height('100%')
            .translate({ x: this.enteringTab === 3 ? this.tabOffset : 0 })
            .opacity(this.enteringTab === 3 ? this.tabStartOpacity : 1)
        }
        .tabBar(this.mainTabStyle('财富', $r('sys.symbol.wallet')))


        // ============================================
        // ========== 我的页面（Tab 4） ==========
        // ============================================
        TabContent() {
          Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            // 顶部玻璃栏：初始全透明，随内容滚动渐显毛玻璃+发丝线（系统应用式透明过渡）
            Column() {
            // 状态栏占位
            Row()
              .width('100%')
              .height(this.statusBarVp + 10)
              .backgroundColor(Color.Transparent)
              .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
              .flexShrink(0)
            Row() {
              Text('我的')
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Blank()
            }
            .width('100%')
            .margin({ top: 10, bottom: 8 })
            }
            .width('100%')
            .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])

            // 可滚动内容
            if (this.isWideScreen) {
              Row({ space: 18 }) {
                Scroll() {
                  Column() {
                    this.PersonalOverview()
                    this.ProfileFooter()
                  }.width('100%').padding({ bottom: this.navBarVp + (this.isWideScreen ? 84 : 68) })
                }.layoutWeight(47).height('100%').align(Alignment.Top).scrollBar(BarState.Off)
                Scroll(this.profileScrollScroller) {
                  Column() {
                    this.PersonalSettings()
                  }.width('100%').padding({ top: 12, bottom: this.navBarVp + (this.isWideScreen ? 84 : 68) })
                }.layoutWeight(53).height('100%').align(Alignment.Top).scrollBar(BarState.Auto)
              }.layoutWeight(1).width('100%').alignItems(VerticalAlign.Top)
            } else {
              Scroll(this.profileScrollScroller) {
                Column() {
                  this.PersonalOverview()
                  this.PersonalSettings()
                  this.ProfileFooter()
                }.width('100%').padding({ bottom: this.navBarVp + (this.isWideScreen ? 84 : 68) })
              }.width('100%').layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
            }
          }
          .width('100%')
          .height('100%')
          .padding({ left: 20, right: 20 })
          .backgroundColor(Color.Transparent)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .constraintSize({ maxWidth: this.isWideScreen ? 1184 : '100%' })
          }.width('100%').height('100%')
            .translate({ x: this.enteringTab === 4 ? this.tabOffset : 0 })
            .opacity(this.enteringTab === 4 ? this.tabStartOpacity : 1)
        }
        .tabBar(this.mainTabStyle('我的', $r('sys.symbol.person')))
  }

  // ---------- 主界面 ----------
  build() {
    // Navigation 重构：主界面为 NavBar（Stack 模式），子页面经系统路由表（router_map.json）压入
    Navigation(this.pathStack) {
    Stack() {
      // 中性底色让账单和预算承担视觉层级，沉浸光感由悬浮栏提供。
      Column().width('100%').height('100%')
        .backgroundColor($r('app.color.bg_main'))
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Column() {
      if (deviceInfo.sdkApiVersion >= 26 && deviceInfo.apiAvailable('26.0.0')) {
        // 鸿蒙 7 原生悬浮栏，底栏触感与内容转场分开处理。
        Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex, controller: this.mainTabs }) {
          this.MainPanels()
        }
        .width('100%').height('100%').barHeight(56).barOverlap(true)
        .vertical(false)
        .barFloatingStyle({
          barWidth: { mediumBarWidth: 468, largeBarWidth: 520 },
          barSideMargin: 16, barBottomMargin: this.navBarVp,
          maskHeight: this.supportsLight ? 0 : this.navBarVp + 72,
          systemMaterial: this.supportsLight ? new uiMaterial.ImmersiveMaterial({
            style: uiMaterial.ImmersiveStyle.THIN,
            materialColor: withAlpha(this.brandMain, '12'),
            interactive: true, applyShadow: true,
            lightEffect: { color: withAlpha(this.currentColorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ?
              this.brandDeep : this.brandLight, '58') }
          }) : undefined
        })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .animationMode(AnimationMode.CONTENT_FIRST_WITH_JUMP)
        .animationDuration(MotionDuration.SLOW)
        .onTabBarClick((index: number) => { this.queueTabClick(index); })
        .onContentWillChange((_from: number, to: number) => this.pendingTabClick !== to)
        .onAnimationStart((_from: number, to: number) => { this.beginTabMotion(to); })
        .onAnimationEnd(() => { this.tabInMotion = false; })
        .onChange((index: number) => { this.changeMainTab(index); })
      } else if (deviceInfo.sdkApiVersion >= 23) {
        HdsTabs({ barPosition: BarPosition.End, index: this.currentTabIndex, controller: this.mainTabs as HdsTabsController }) {
          this.MainPanels()
        }

        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .barOverlap(true)
        .vertical(false)
        .barFloatingStyle(this.getTabBarFloatingStyle())
        // 手机与平板横屏统一底部悬浮胶囊：高度 56，悬浮于手势条之上
        .barHeight(56)
        .animationDuration(MotionDuration.SLOW)
        .onTabBarClick((index: number) => { this.queueTabClick(index); })
        .onContentWillChange((_from: number, to: number) => this.pendingTabClick !== to)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onAnimationStart((_from: number, to: number) => { if (to === 1) this.prepareStats(); })
        .onChange((index: number) => { this.changeMainTab(index); })
      } else {
        Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex, controller: this.mainTabs }) {
          this.MainPanels()
        }
        .width('100%').height('100%').barHeight(56).barOverlap(true)
        .barBackgroundColor($r('app.color.card_bg'))
        .animationMode(deviceInfo.sdkApiVersion >= 15 ? AnimationMode.CONTENT_FIRST_WITH_JUMP : AnimationMode.CONTENT_FIRST)
        .animationDuration(MotionDuration.SLOW)
        .onTabBarClick((index: number) => { this.queueTabClick(index); })
        .onContentWillChange((_from: number, to: number) => this.pendingTabClick !== to)
        .onAnimationStart((_from: number, to: number) => { this.beginTabMotion(to); })
        .onAnimationEnd(() => { this.tabInMotion = false; })
        .onChange((index: number) => { this.changeMainTab(index); })
      }
    }
      .bindSheet($$this.showActionSheet, this.ActionSheetBuilder(), nativeSheet({
        onDisappear: () => { this.onBillSheetGone(); },
        preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
        width: this.isWideScreen ? 584 : undefined,
        maskColor: '#65050914',
        keyboardAvoidMode: this.isWideScreen ? SheetKeyboardAvoidMode.TRANSLATE_AND_SCROLL : SheetKeyboardAvoidMode.RESIZE_ONLY,
        height: this.isWideScreen ? 620 : SheetSize.LARGE,
        dragBar: true,
        showClose: true,
        backgroundColor: $r('app.color.glass_bg'),
        blurStyle: BlurStyle.COMPONENT_THICK
      }))
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    // 全屏沉浸式：状态栏避让由各 Tab 顶部占位条内部消化，背景延伸到状态栏下；
    // 底部悬浮页签栏抬到手势条上方（barBottomMargin = navBarVp），栏更高且不与小横杠重叠

      Column()
        .width(0)
        .height(0)
        .bindSheet($$this.showPlanner, this.PlannerSheet(), nativeSheet({
          preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
          width: this.isWideScreen ? 584 : undefined,
          maskColor: '#65050914',
          keyboardAvoidMode: this.isWideScreen ? SheetKeyboardAvoidMode.TRANSLATE_AND_SCROLL : SheetKeyboardAvoidMode.RESIZE_ONLY,
          height: this.isWideScreen ? 620 : SheetSize.LARGE,
          dragBar: true,
          showClose: true,
          backgroundColor: $r('app.color.card_bg')
        }))

      Column()
        .width(0).height(0)
        .bindSheet($$this.showDetailSheet, this.BillDetailBuilder(), nativeSheet({
          preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
          width: this.isWideScreen ? 520 : undefined,
          height: SheetSize.FIT_CONTENT,
          dragBar: true, showClose: true,
          maskColor: '#65050914', backgroundColor: $r('app.color.card_bg'),
          onDisappear: () => { this.onDetailSheetGone(); }
        }))

      Column()
        .width(0).height(0)
        .bindSheet($$this.showExportSheet, this.ExportSheetBuilder(), nativeSheet({
          preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
          width: this.isWideScreen ? 480 : undefined,
          height: SheetSize.FIT_CONTENT,
          dragBar: true, showClose: true,
          maskColor: '#65050914', backgroundColor: $r('app.color.card_bg'),
          onDisappear: () => { this.onExportSheetGone(); }
        }))

      // 账本切换 / 编辑账单弹层宿主（同一节点链式绑定多个 bindSheet 时只有第一个生效，
      // 故各自挂到独立的零尺寸节点上）
      Column()
        .width(0)
        .height(0)
        .bindSheet($$this.showLedgerSheet, this.LedgerSheetBuilder(), nativeSheet({
          preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
          width: this.isWideScreen ? 480 : undefined,
          maskColor: '#65050914',
          // 旋转过程中已打开的弹层仍可切换到居中布局；长列表由 List 滚动。
          height: this.isWideScreen ? 468 :
            (this.ledgers.length <= 2 ? 188 + Math.max(1, this.ledgers.length) * 80 : SheetSize.MEDIUM),
          dragBar: true,
          showClose: true,
          backgroundColor: $r('app.color.glass_bg'),
          blurStyle: BlurStyle.COMPONENT_THICK
        }))

      Column()
        .width(0)
        .height(0)
        .bindSheet($$this.showEditSheet, this.EditSheetBuilder(), nativeSheet({
          preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
          width: this.isWideScreen ? 584 : undefined,
          maskColor: '#65050914',
          keyboardAvoidMode: this.isWideScreen ? SheetKeyboardAvoidMode.TRANSLATE_AND_SCROLL : SheetKeyboardAvoidMode.RESIZE_ONLY,
          height: this.isWideScreen ? 620 : SheetSize.LARGE,
          dragBar: true,
          showClose: true,
          backgroundColor: $r('app.color.glass_bg'),
          blurStyle: BlurStyle.COMPONENT_THICK
        }))

      // 报销包导出弹层宿主（独立零尺寸节点，避免 bindSheet 链式覆盖）
      Column()
        .width(0)
        .height(0)
        .bindSheet($$this.showExpensePackSheet, this.ExpensePackSheetBuilder(), nativeSheet({
          preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
          width: this.isWideScreen ? 584 : undefined,
          maskColor: '#65050914',
          height: this.isWideScreen ? 620 : SheetSize.LARGE,
          dragBar: true,
          showClose: true,
          backgroundColor: $r('app.color.glass_bg'),
          blurStyle: BlurStyle.COMPONENT_THICK
        }))

      if (this.isPrivacyLocked) {
        this.PrivacyLockOverlayBuilder()
      }
    }
    .width('100%')
    .height('100%')
    }
    // 主页面内部已经按窗口宽度分栏，Navigation 保持 Stack 模式。
    // 平板仍用 Stack 全宽推入子页，宽屏布局由原生页签栏适配
    .mode(NavigationMode.Stack)
    .onNavBarStateChange((visible: boolean) => {
      if (this.navBarVisible === visible) return;
      this.navBarVisible = visible;
      if (!visible) {
        this.cancelTabClick();
        this.stopStatReveal();
        this.stopReminderPulse();
      } else if (this.pageVisible) {
        this.resumeHome();
      }
    })
    .hideTitleBar(true)
  }

}

// CSV 字段转义：包含逗号/引号/换行时用双引号包裹
function escapeCsvField(value: string): string {
  if (value.indexOf(',') !== -1 || value.indexOf('"') !== -1 ||
    value.indexOf('\n') !== -1 || value.indexOf('\r') !== -1) {
    return '"' + value.split('"').join('""') + '"';
  }
  return value;
}

// 导入任务 worker 用的账本摘要
interface LedgerBrief {
  id: number;
  name: string;
  categories: Array<string>;
}

// 导入任务 worker 的返回结果
interface ImportWorkerResult {
  newBills: Array<BillItem>;
  importedCount: number;
  mergedJson: string;
  refundRecordsJson: string;                  // 更新后的退款记录 JSON
  refundNettedCount: number;                  // 成功抵扣的退款笔数
  refundUnmatchedCount: number;               // 未匹配到原账单的退款笔数
  existingUpdates: Array<ExistingBillUpdate>; // 被退款抵扣的既有账单
}

// 统一的账单导入任务：文件解析、查重、分类匹配、组装、合并序列化全部在 worker 线程执行。
// 注意：@Concurrent 函数只能使用入参、局部变量和 import 的模块，
// 因此 CSV/Excel 解析、分类猜测等辅助逻辑全部以局部函数形式内联实现
@Concurrent
async function importBillsInWorker(
  fileContent: ArrayBuffer,
  format: string,
  existingBillsJson: string,
  ledgers: Array<LedgerBrief>,
  defaultCategories: Array<string>,
  currentLedgerId: number,
  defaultLedgerId: number,
  refundRecordsJson: string
): Promise<ImportWorkerResult> {
  const existingBills: Array<BillItem> = JSON.parse(existingBillsJson) as Array<BillItem>;
  let refundRecords: Array<RefundRecord> = [];
  try {
    refundRecords = JSON.parse(refundRecordsJson) as Array<RefundRecord>;
  } catch (e) {
    refundRecords = [];
  }

  // 每条账单独立归属其账本：查重与退款抵扣只针对当前账本的账单，
  // 其他账本已有的同款账单不阻止导入到当前账本
  const inCurrentLedger = (b: BillItem): boolean => {
    return (b.ledgerId !== undefined ? b.ledgerId : defaultLedgerId) === currentLedgerId;
  };
  // 按「金额|名称」建日期索引，O(1) 定位候选再做 60 秒窗口比对，
  // 替代原来每条导入账单全量扫描 this.bills 的 O(n×m) 做法
  const dateMap: Map<string, Array<number>> = new Map();
  for (let i: number = 0; i < existingBills.length; i++) {
    const bill: BillItem = existingBills[i];
    if (!inCurrentLedger(bill)) {
      continue;
    }
    const key: string = bill.amount + '|' + bill.name + (bill.counterparty ? '|' + bill.counterparty : '');
    const dates: Array<number> | undefined = dateMap.get(key);
    if (dates !== undefined) {
      dates.push(bill.date);
    } else {
      const first: Array<number> = [bill.date];
      dateMap.set(key, first);
    }
  }
  const isDuplicate = (date: number, amount: number, name: string): boolean => {
    const dates: Array<number> | undefined = dateMap.get(amount + '|' + name);
    if (dates === undefined) {
      return false;
    }
    for (let i: number = 0; i < dates.length; i++) {
      if (Math.abs(dates[i] - date) < 60000) {
        return true;
      }
    }
    return false;
  };
  // 接受的账单也记入索引，保证同一文件内部的重复行同样被跳过
  const rememberDate = (date: number, amount: number, name: string): void => {
    const key: string = amount + '|' + name;
    const dates: Array<number> | undefined = dateMap.get(key);
    if (dates !== undefined) {
      dates.push(date);
    } else {
      const first: Array<number> = [date];
      dateMap.set(key, first);
    }
  };

  const findLedgerById = (id: number): LedgerBrief | undefined => {
    for (let i: number = 0; i < ledgers.length; i++) {
      if (ledgers[i].id === id) {
        return ledgers[i];
      }
    }
    return undefined;
  };
  const categoriesOf = (ledger: LedgerBrief | undefined): Array<string> => {
    if (ledger !== undefined && ledger.categories.length > 0) {
      return ledger.categories;
    }
    return defaultCategories;
  };
  const fallbackCategory = (want: string, cats: Array<string>): string => {
    if (cats.indexOf(want) !== -1) {
      return want;
    }
    if (cats.indexOf('其他') !== -1) {
      return '其他';
    }
    if (cats.length > 0) {
      return cats[0];
    }
    return '其他';
  };
  // 根据关键词猜测账单分类（导入微信账单时使用）
  const guessCategoryLocal = (name: string, transType: string, counterparty: string): string => {
    const combined: string = (counterparty + ' ' + name).toLowerCase();
    const transLower: string = transType.toLowerCase();

    if (transLower.includes('理财通') || transLower.includes('零钱通') ||
      transLower.includes('提现') || transLower.includes('充值') ||
      transLower.includes('转入') || transLower.includes('转出') ||
      transLower.includes('购买理财通') || transLower.includes('理财通赎回')) {
      return '其他';
    }

    if (combined.includes('电影') || combined.includes('影院') || combined.includes('ktv') ||
      combined.includes('游戏') || combined.includes('游乐') || combined.includes('公园') ||
      combined.includes('门票') || combined.includes('演出') || combined.includes('游乐园') ||
      combined.includes('密室') || combined.includes('剧本杀') || combined.includes('滑雪') ||
      combined.includes('温泉') || combined.includes('动物园') || combined.includes('博物馆') ||
      combined.includes('展览') || combined.includes('迪士尼') || combined.includes('欢乐谷') ||
      combined.includes('长隆') || combined.includes('猫眼') || combined.includes('淘票票')) {
      return '娱乐';
    }

    if (combined.includes('餐厅') || combined.includes('饭') || combined.includes('咖啡') ||
      combined.includes('奶茶') || combined.includes('茶') || combined.includes('甜') ||
      combined.includes('火锅') || combined.includes('面') || combined.includes('粉') ||
      combined.includes('外卖') || combined.includes('美团') || combined.includes('饿了么') ||
      combined.includes('快餐') || combined.includes('汉堡') || combined.includes('炸鸡') ||
      combined.includes('寿司') || combined.includes('料理') || combined.includes('烤肉') ||
      combined.includes('食堂') || combined.includes('美食') || combined.includes('甜品') ||
      combined.includes('面包') || combined.includes('早点') || combined.includes('夜宵') ||
      combined.includes('小吃') || combined.includes('煲') || combined.includes('粥') ||
      combined.includes('水饺') || combined.includes('馄饨') || combined.includes('麻辣烫') ||
      combined.includes('自助') || combined.includes('海鲜') || combined.includes('茶餐厅') ||
      combined.includes('西餐') || combined.includes('蜜雪冰城') || combined.includes('瑞幸') ||
      combined.includes('星巴克') || combined.includes('海底捞') || combined.includes('太二') ||
      combined.includes('喜茶') || combined.includes('奈雪') || combined.includes('肯德基') ||
      combined.includes('麦当劳') || combined.includes('酒')) {
      return '餐饮';
    }

    if (combined.includes('打车') || combined.includes('滴滴') || combined.includes('出租车') ||
      combined.includes('地铁') || combined.includes('公交') || combined.includes('交通') ||
      combined.includes('火车') || combined.includes('高铁') || combined.includes('中铁') ||
      combined.includes('机票') || combined.includes('航班') || combined.includes('出行') ||
      combined.includes('停车') || combined.includes('etc') || combined.includes('加油') ||
      combined.includes('骑行') || combined.includes('单车') || combined.includes('铁路') ||
      combined.includes('花小猪') || combined.includes('摆渡') || combined.includes('巴士') ||
      combined.includes('客车')) {
      return '交通';
    }

    if (combined.includes('超市') || combined.includes('便利店') || combined.includes('购物') ||
      combined.includes('淘宝') || combined.includes('京东') || combined.includes('拼多多') ||
      combined.includes('天猫') || combined.includes('商场') || combined.includes('百货') ||
      combined.includes('折扣') || combined.includes('专卖店') || combined.includes('商城') ||
      combined.includes('电商') || combined.includes('网购') || combined.includes('山姆') ||
      combined.includes('沃尔玛') || combined.includes('家乐福') || combined.includes('永旺') ||
      combined.includes('屈臣氏') || combined.includes('名创') || combined.includes('优衣库') ||
      combined.includes('nike') || combined.includes('adidas')) {
      return '购物';
    }

    if (combined.includes('医院') || combined.includes('诊所') || combined.includes('药房') ||
      combined.includes('体检') || combined.includes('医疗') || combined.includes('牙科') ||
      combined.includes('口腔') || combined.includes('疾病') || combined.includes('门诊') ||
      combined.includes('挂号') || combined.includes('医保') || combined.includes('康复')) {
      return '医疗';
    }

    if (combined.includes('学校') || combined.includes('培训') || combined.includes('教育') ||
      combined.includes('大学') || combined.includes('学院') || combined.includes('文化') ||
      combined.includes('考试') || combined.includes('课程') || combined.includes('书店') ||
      combined.includes('课外') || combined.includes('辅导') || combined.includes('文具') ||
      combined.includes('教材') || combined.includes('图书') || combined.includes('自习')) {
      return '教育';
    }

    if (transLower.includes('商户消费') || transLower.includes('扫二维码付款')) {
      if (combined.includes('水电') || combined.includes('燃气') || combined.includes('物业') ||
        combined.includes('话费') || combined.includes('宽带') || combined.includes('充值')) {
        return '其他';
      }
      return '其他';
    }

    if (transLower.includes('转账')) {
      if (combined.includes('饭') || combined.includes('餐') || combined.includes('外卖')) {
        return '餐饮';
      }
      if (combined.includes('车') || combined.includes('打车') || combined.includes('滴滴')) {
        return '交通';
      }
      return '其他';
    }

    return '其他';
  };

  // ===== 退款抵扣 =====
  // 文件内识别到的退款行（先抵扣本文件内的原支出，再抵扣既有账单）
  const parsedRefunds: Array<ParsedRefund> = [];
  // 导出把退款折叠进原支出行（收/支=支出但状态为退款）的行，跳过不记支出
  const foldedRefunds: Array<ParsedRefund> = [];
  // 未在文件内匹配到原账单、待抵扣既有账单的退款
  const pendingRefunds: Array<ParsedRefund> = [];
  let refundNettedCount: number = 0;
  let refundUnmatchedCount: number = 0;

  const refundKey = (r: ParsedRefund): string => {
    return r.source + '|' + (r.source === '微信' ? r.counterparty : r.product);
  };
  // 退款与账单名称匹配：微信按交易对方/商品包含，支付宝按商品说明相等或互含
  const refundMatchesBill = (r: ParsedRefund, billName: string): boolean => {
    if (r.source === '微信') {
      if (r.counterparty !== '' && billName.indexOf(r.counterparty) !== -1) {
        return true;
      }
      if (r.product !== '' && billName.indexOf(r.product) !== -1) {
        return true;
      }
      return false;
    }
    if (r.product === '' || billName === '') {
      return false;
    }
    return billName === r.product || billName.indexOf(r.product) !== -1 || r.product.indexOf(billName) !== -1;
  };
  // 退款与折叠退款行的匹配（双方都有交易对方/商品原文；订单号相同直接命中）
  const refundMatchesFolded = (r: ParsedRefund, f: ParsedRefund): boolean => {
    if (r.orderNo !== '' && f.orderNo !== '' && r.orderNo === f.orderNo) {
      return true;
    }
    if (r.counterparty !== '' && f.counterparty !== '' && r.counterparty === f.counterparty) {
      return true;
    }
    if (r.product !== '' && f.product !== '' &&
      (r.product === f.product || r.product.indexOf(f.product) !== -1 || f.product.indexOf(r.product) !== -1)) {
      return true;
    }
    return false;
  };
  // 退款与账单的订单号比对：双方都有订单号时精确判定；任一方缺失返回 -1（回退名称匹配）
  // 返回 1 = 同一订单，0 = 不同订单，-1 = 无法用订单号判定
  const refundOrderCmp = (r: ParsedRefund, orderNo: string): number => {
    if (r.orderNo === '' || orderNo === '') {
      return -1;
    }
    return r.orderNo === orderNo ? 1 : 0;
  };
  // 退款记录影响下的原账单净金额：重复导入旧文件时，原行金额需扣掉此前已抵扣的退款
  // 订单号优先匹配（清理过的名称可能不一致），其次按日期+名称匹配
  const applyRefundHistory = (date: number, amount: number, name: string, orderNo: string): number => {
    let refundedSum: number = 0;
    for (let i: number = 0; i < refundRecords.length; i++) {
      const rec: RefundRecord = refundRecords[i];
      const orderHit: boolean = orderNo !== '' && rec.orderNo !== undefined && rec.orderNo === orderNo;
      const nameHit: boolean = rec.billDate === date && rec.billName === name;
      if (orderHit || nameHit) {
        refundedSum += rec.amount;
      }
    }
    if (refundedSum <= 0) {
      return amount;
    }
    return Math.round((amount - refundedSum) * 100) / 100;
  };
  // 幂等：该退款此前导入时已抵扣过既有账单（有持久化记录），本次不再抵扣
  const refundAlreadyApplied = (r: ParsedRefund): boolean => {
    const key: string = refundKey(r);
    for (let k: number = 0; k < refundRecords.length; k++) {
      const rec: RefundRecord = refundRecords[k];
      if (rec.refundDate === r.date && Math.abs(rec.amount - r.amount) < 0.005 && rec.key === key) {
        return true;
      }
    }
    return false;
  };

  const newBills: Array<BillItem> = [];
  // 导入账单的主键必须是整数且全局唯一：
  // 原先用 `idBase + Math.random() * 1000 + 下标` 会产出浮点数 id，
  // 且随机量无法排除与既有账单撞号。这里取「当前时间 / 既有最大 id」的较大值起步，
  // 再按下标递增，既保证大于任何历史 id（回收站恢复不会冲突），也保证批次内互不重复
  let maxExistingId: number = 0;
  for (let i: number = 0; i < existingBills.length; i++) {
    if (existingBills[i].id > maxExistingId) {
      maxExistingId = existingBills[i].id;
    }
  }
  const idBase: number = Math.max(Date.now(), maxExistingId) + 1;
  let importedCount: number = 0;

  if (format !== 'wechat') {
    // CSV 文件：优先识别支付宝账单（官方导出为 GBK 编码，兼容 UTF-8），未命中时按本应用导出格式（utf-8）解析
    // 本应用导出格式：日期,类型,分类,用途,金额,账本
    // 按逗号拆分一行 CSV，支持双引号包裹的字段与转义引号（局部内联）
    const splitCsvLineLocal = (line: string): Array<string> => {
      const result: Array<string> = [];
      let current: string = '';
      let inQuotes: boolean = false;
      for (let i: number = 0; i < line.length; i++) {
        const ch: string = line.charAt(i);
        if (inQuotes) {
          if (ch === '"') {
            if (i + 1 < line.length && line.charAt(i + 1) === '"') {
              current += '"';
              i++;
            } else {
              inQuotes = false;
            }
          } else {
            current += ch;
          }
        } else {
          if (ch === '"') {
            inQuotes = true;
          } else if (ch === ',') {
            result.push(current);
            current = '';
          } else {
            current += ch;
          }
        }
      }
      result.push(current);
      return result;
    };
    const decodeWith = (encoding: string): string => {
      const dec: util.TextDecoder = util.TextDecoder.create(encoding, { ignoreBOM: true });
      return dec.decodeToString(new Uint8Array(fileContent), { stream: false });
    };
    let utf8Text: string = decodeWith('utf-8');
    if (utf8Text.length > 0 && utf8Text.charCodeAt(0) === 0xFEFF) {
      utf8Text = utf8Text.substring(1);
    }
    // 支付宝表头特征：同时含「交易时间」与「收/支」（新旧版本导出均满足，新版可能没有「交易分类」列）
    const looksLikeAlipay = (t: string): boolean => {
      return t.indexOf('交易时间') !== -1 && (t.indexOf('收/支') !== -1 || t.indexOf('收支') !== -1);
    };
    let alipayText: string = '';
    let gbkText: string = '';
    try {
      gbkText = decodeWith('gbk');
    } catch (e) {
      gbkText = '';
    }
    if (looksLikeAlipay(gbkText)) {
      alipayText = gbkText;
    } else if (looksLikeAlipay(utf8Text)) {
      alipayText = utf8Text;
    }

    if (alipayText !== '') {
      // 支付宝账单解析（参考微信导入：先定位表头行，再按表头列名取列，兼容不同导出版本的列差异）
      // 清理商品说明中疑似订单号的长数字段（如 -美团App-260916112007...）
      const cleanAlipayDesc = (desc: string): string => {
        const segs: Array<string> = desc.split('-');
        const kept: Array<string> = [];
        for (let s: number = 0; s < segs.length; s++) {
          const digits: string = segs[s].replace(/[^0-9]/g, '');
          if (digits.length >= 10) {
            continue;
          }
          kept.push(segs[s]);
        }
        return kept.join('-').trim();
      };
      const alipayRows: Array<CsvBillRow> = [];
      const lines: Array<string> = alipayText.split('\n');
      let headerFound: boolean = false;
      let timeCol: number = -1;
      let catCol: number = -1;
      let descCol: number = -1;
      let dirCol: number = -1;
      let amountCol: number = -1;
      let statusCol: number = -1;
      let merchantCol: number = -1;
      for (let li: number = 0; li < lines.length; li++) {
        const line: string = lines[li].trim();
        if (line.length === 0) {
          continue;
        }
        const fields: Array<string> = splitCsvLineLocal(line);
        for (let fi: number = 0; fi < fields.length; fi++) {
          fields[fi] = fields[fi].trim();
        }
        if (!headerFound) {
          // 表头行示例：交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注
          let hTime: number = -1;
          let hCat: number = -1;
          let hDesc: number = -1;
          let hDir: number = -1;
          let hAmount: number = -1;
          let hStatus: number = -1;
          let hMerchant: number = -1;
          for (let fi: number = 0; fi < fields.length; fi++) {
            const h: string = fields[fi];
            if (h.indexOf('交易时间') !== -1) {
              hTime = fi;
            } else if (h.indexOf('分类') !== -1) {
              hCat = fi;
            } else if (h.indexOf('商品') !== -1) {
              hDesc = fi;
            } else if (h.indexOf('收/支') !== -1 || h.indexOf('收支') !== -1) {
              hDir = fi;
            } else if (h.indexOf('金额') !== -1) {
              hAmount = fi;
            } else if (h.indexOf('状态') !== -1) {
              hStatus = fi;
            } else if (h.indexOf('商家订单') !== -1 || h.indexOf('商户订单') !== -1) {
              hMerchant = fi;
            }
          }
          if (hTime !== -1 && hDir !== -1 && hAmount !== -1) {
            headerFound = true;
            timeCol = hTime;
            catCol = hCat;
            descCol = hDesc;
            dirCol = hDir;
            amountCol = hAmount;
            statusCol = hStatus;
            merchantCol = hMerchant;
          }
          continue;
        }
        if (fields.length <= timeCol || fields.length <= dirCol || fields.length <= amountCol) {
          continue;
        }
        const typeStr: string = fields[dirCol];
        const catStr: string = catCol !== -1 && fields.length > catCol ? fields[catCol] : '';
        const statusStr: string = statusCol !== -1 && fields.length > statusCol ? fields[statusCol] : '';
        const isRefundRow: boolean = catStr.indexOf('退款') !== -1 || statusStr.indexOf('退款') !== -1;
        const date: Date = new Date(fields[timeCol].replace(/\//g, '-'));
        if (isNaN(date.getTime())) {
          continue;
        }
        const amount: number = parseFloat(fields[amountCol].replace(/[^0-9.]/g, ''));
        if (isNaN(amount) || amount === 0) {
          continue;
        }
        // 原支出行状态标注退款：导出把退款折叠进原行，不记支出
        if (typeStr === '支出' && statusStr.indexOf('退款') !== -1) {
          const foldedDesc: string = cleanAlipayDesc(descCol !== -1 && fields.length > descCol ? fields[descCol] : '');
          const folded: ParsedRefund = {
            date: date.getTime(),
            amount: Math.abs(amount),
            counterparty: '',
            product: foldedDesc,
            source: '支付宝',
            orderNo: merchantCol !== -1 && fields.length > merchantCol ? fields[merchantCol] : ''
          };
          foldedRefunds.push(folded);
          continue;
        }
        // 退款行（「不计收支」或「收入」但带退款标记）：收集待抵扣，不作为收入导入
        if (isRefundRow && typeStr !== '支出') {
          const refundDesc: string = cleanAlipayDesc(descCol !== -1 && fields.length > descCol ? fields[descCol] : '');
          const refund: ParsedRefund = {
            date: date.getTime(),
            amount: Math.abs(amount),
            counterparty: '',
            product: refundDesc,
            source: '支付宝',
            orderNo: merchantCol !== -1 && fields.length > merchantCol ? fields[merchantCol] : ''
          };
          parsedRefunds.push(refund);
          continue;
        }
        if (typeStr !== '收入' && typeStr !== '支出') {
          // 跳过「不计收支」等非收支流水
          continue;
        }
        if (statusStr !== '' && statusStr.indexOf('成功') === -1) {
          // 跳过交易关闭等未完成交易
          continue;
        }
        const desc: string = cleanAlipayDesc(descCol !== -1 && fields.length > descCol ? fields[descCol] : '');
        // 名称仅使用商品说明，不导入对方账号
        let name: string = desc;
        if (name === '') {
          name = '支付宝账单';
        }
        alipayRows.push({
          date: date.getTime(),
          type: typeStr === '收入' ? '收入' : '支出',
          category: catCol !== -1 && fields.length > catCol ? fields[catCol] : '',
          name: name,
          amount: Math.abs(amount),
          ledgerName: '',
          refundAmount: 0,
          orderNo: merchantCol !== -1 && fields.length > merchantCol ? fields[merchantCol] : '',
          source: '',
          tags: []
        });
      }
      // 退款抵扣：优先抵扣本文件内的原支出（保留账单记录，全额退款也保留为 0 元账单），
      // 其次确认折叠退款行，其余留待抵扣既有账单
      parsedRefunds.sort((a: ParsedRefund, b: ParsedRefund): number => a.date - b.date);
      for (let ri: number = 0; ri < parsedRefunds.length; ri++) {
        const r: ParsedRefund = parsedRefunds[ri];
        // 幂等：该退款此前已抵扣过既有账单（有记录），本次不再重复抵扣
        if (refundAlreadyApplied(r)) {
          continue;
        }
        let bestIdx: number = -1;
        // 第一优先：商家订单号相同的行（同一笔订单的退款）
        for (let i: number = 0; i < alipayRows.length; i++) {
          const row: CsvBillRow = alipayRows[i];
          if (row.type !== '支出' || row.date > r.date || row.amount + row.refundAmount + 0.005 < r.amount) {
            continue;
          }
          if (refundOrderCmp(r, row.orderNo) !== 1) {
            continue;
          }
          if (bestIdx === -1 || row.date > alipayRows[bestIdx].date) {
            bestIdx = i;
          }
        }
        // 第二优先：名称匹配（双方订单号不同则排除，避免误抵其他订单）
        if (bestIdx === -1) {
          for (let i: number = 0; i < alipayRows.length; i++) {
            const row: CsvBillRow = alipayRows[i];
            if (row.type !== '支出' || row.date > r.date || row.amount + row.refundAmount + 0.005 < r.amount) {
              continue;
            }
            if (refundOrderCmp(r, row.orderNo) === 0) {
              continue;
            }
            if (!refundMatchesBill(r, row.name)) {
              continue;
            }
            if (bestIdx === -1 || row.date > alipayRows[bestIdx].date) {
              bestIdx = i;
            }
          }
        }
        if (bestIdx !== -1) {
          const row: CsvBillRow = alipayRows[bestIdx];
          row.refundAmount = Math.round((row.refundAmount + r.amount) * 100) / 100;
          row.amount = Math.round((row.amount - r.amount) * 100) / 100;
          if (row.amount < 0) {
            row.amount = 0;
          }
          refundNettedCount++;
          continue;
        }
        let foldedHit: boolean = false;
        for (let fi: number = 0; fi < foldedRefunds.length; fi++) {
          const f: ParsedRefund = foldedRefunds[fi];
          if (f.date <= r.date && Math.abs(f.amount - r.amount) < 0.005 && refundMatchesFolded(r, f)) {
            foldedHit = true;
            break;
          }
        }
        if (foldedHit) {
          refundNettedCount++;
          continue;
        }
        pendingRefunds.push(r);
      }
      if (alipayRows.length === 0 && parsedRefunds.length === 0 && foldedRefunds.length === 0) {
        throw new Error('支付宝账单中未解析到有效交易记录（需为「收入/支出」且交易成功的记录）');
      }
      // 支付宝「交易分类」→ 应用分类的粗映射，未命中再走关键词猜测
      const mapAlipayCategory = (cat: string): string => {
        if (cat.indexOf('餐饮') !== -1 || cat.indexOf('食物') !== -1 || cat.indexOf('饮料') !== -1) {
          return '餐饮';
        }
        if (cat.indexOf('交通') !== -1 || cat.indexOf('出行') !== -1) {
          return '交通';
        }
        if (cat.indexOf('服饰') !== -1 || cat.indexOf('百货') !== -1 || cat.indexOf('日用') !== -1) {
          return '购物';
        }
        if (cat.indexOf('娱乐') !== -1 || cat.indexOf('休闲') !== -1 || cat.indexOf('文化') !== -1 ||
          cat.indexOf('住宿') !== -1 || cat.indexOf('旅游') !== -1) {
          return '娱乐';
        }
        if (cat.indexOf('医疗') !== -1 || cat.indexOf('健康') !== -1) {
          return '医疗';
        }
        if (cat.indexOf('教育') !== -1) {
          return '教育';
        }
        return '';
      };
      const currentCats: Array<string> = categoriesOf(findLedgerById(currentLedgerId));
      for (let i: number = 0; i < alipayRows.length; i++) {
        const row: CsvBillRow = alipayRows[i];
        // 重复导入旧文件时，扣掉此前已抵扣的退款再查重/入库
        const effectiveAmount: number = applyRefundHistory(row.date, row.amount, row.name, row.orderNo);
        if (effectiveAmount < 0.005 && row.refundAmount <= 0) {
          // 此前已被退款完全抵扣（账单已按 0 元入库），跳过
          continue;
        }
        const importAmount: number = effectiveAmount < 0 ? 0 : effectiveAmount;
        if (isDuplicate(row.date, importAmount, row.name)) {
          continue;
        }
        const mapped: string = mapAlipayCategory(row.category);
        const guessed: string = mapped !== '' ? mapped : guessCategoryLocal(row.name, row.category, row.name);
        // 猜测分类不在当前账本分类中时回退
        const category: string = fallbackCategory(guessed, currentCats);
        newBills.push({
          id: idBase + importedCount,
          name: row.name,
          amount: importAmount,
          type: row.type,
          date: row.date,
          category: category,
          source: '支付宝',
          ledgerId: currentLedgerId,
          refundAmount: row.refundAmount > 0 ? row.refundAmount : undefined,
          originalAmount: row.refundAmount > 0 ? Math.round((row.amount + row.refundAmount) * 100) / 100 : undefined,
          orderNo: row.orderNo !== '' ? row.orderNo : undefined
        });
        rememberDate(row.date, importAmount, row.name);
        importedCount++;
      }
    } else {
      // 本应用导出格式：日期,类型,分类,用途,金额,账本,资金来源,标签,已退款,订单号
      // 后四列为后加列，老版本导出文件只有前六列，这里按下标存在性读取以保持兼容
      const rows: Array<CsvBillRow> = [];
      const lines: Array<string> = utf8Text.split('\n');
      let headerFound: boolean = false;
      for (let i: number = 0; i < lines.length; i++) {
        const line: string = lines[i].trim();
        if (line.length === 0) {
          continue;
        }
        const fields: Array<string> = splitCsvLineLocal(line);
        if (fields[0] === '日期' && fields[1] === '类型') {
          headerFound = true;
          continue;
        }
        if (!headerFound) {
          // 未找到本应用导出表头前不接收数据行，避免其他来源的 CSV 被误按本格式解析
          continue;
        }
        if (fields.length < 5) {
          continue;
        }
        const date: Date = new Date(fields[0]);
        if (isNaN(date.getTime())) {
          continue;
        }
        const amount: number = parseFloat(fields[4]);
        if (isNaN(amount) || amount === 0) {
          continue;
        }
        const type: '收入' | '支出' = fields[1] === '收入' ? '收入' : '支出';
        // 标签列允许为空；老版本文件没有这几列时统一回退到空值导入
        const tagRaw: string = fields.length > 7 ? fields[7] : '';
        const tagList: string[] = [];
        if (tagRaw.length > 0) {
          const parts: string[] = tagRaw.split(';');
          for (let ti: number = 0; ti < parts.length; ti++) {
            const one: string = parts[ti].trim();
            if (one.length > 0) {
              tagList.push(one);
            }
          }
        }
        const refundRaw: number = fields.length > 8 ? parseFloat(fields[8]) : 0;
        const timestamp = Number(fields[15]);
        const row: CsvBillRow = {
          date: fields[15] && Number.isFinite(new Date(timestamp).getTime()) ? timestamp : date.getTime(),
          type: type,
          category: fields[2],
          name: fields[3],
          amount: Math.abs(amount),
          ledgerName: fields.length > 5 ? fields[5] : '',
          refundAmount: refundRaw > 0 ? refundRaw : 0,
          orderNo: fields.length > 9 ? fields[9] : '',
          source: fields.length > 6 ? fields[6] : '',
          tags: tagList,
          txnType: fields.length > 10 && fields[10].trim().length > 0 ? fields[10].trim() : undefined,
          transferTo: fields.length > 11 && fields[11].trim().length > 0 ? fields[11].trim() : undefined,
          counterparty: fields[12]?.trim() || undefined,
          noBalanceEffect: fields[13] === '1' ? true : undefined,
          splitId: fields[14] && Number.isSafeInteger(Number(fields[14])) ? Number(fields[14]) : undefined
        };
        rows.push(row);
      }
      if (rows.length === 0) {
        throw new Error('未识别到有效的账单数据，请确认选择的是支付宝账单（CSV）或微信账单（Excel）文件');
      }
      for (let i: number = 0; i < rows.length; i++) {
        const row: CsvBillRow = rows[i];
        const identity = row.name + (row.counterparty ? '|' + row.counterparty : '');
        if (isDuplicate(row.date, row.amount, identity)) {
          continue;
        }
        // 账单独立归属账本：无论文件里记录的是哪个账本，一律导入当前账本
        const ledgerId: number = currentLedgerId;
        // 分类不在目标账本分类中时回退
        const category: string = fallbackCategory(row.category, categoriesOf(findLedgerById(ledgerId)));
        // 资金来源为空说明是老版本导出文件或外部 CSV，回退到原来的占位值
        const source: string = row.source.trim().length > 0 ? row.source : 'CSV导入';
        newBills.push({
          id: idBase + importedCount,
          name: row.name,
          amount: row.amount,
          type: row.type,
          date: row.date,
          category: category,
          source: source,
          ledgerId: ledgerId,
          tags: row.tags.length > 0 ? row.tags : undefined,
          refundAmount: row.refundAmount > 0 ? row.refundAmount : undefined,
          originalAmount: row.refundAmount > 0 ? Math.round((row.amount + row.refundAmount) * 100) / 100 : undefined,
          orderNo: row.orderNo !== '' ? row.orderNo : undefined,
          txnType: row.txnType,
          transferTo: row.transferTo,
          counterparty: row.counterparty,
          noBalanceEffect: row.noBalanceEffect,
          splitId: row.splitId
        });
        rememberDate(row.date, row.amount, identity);
        importedCount++;
      }
    }
  } else {
    // 微信 Excel 账单（解析逻辑局部内联）
    const ExcelJS = await import('@archermind/exceljs');
    const workbook: ExcelJS.Workbook = new ExcelJS.Workbook();
    await workbook.xlsx.read(fileContent);
    const worksheet: ExcelJS.Worksheet | undefined = workbook.getWorksheet(1);
    const parsedData: Array<ParsedBillData> = [];
    if (worksheet) {
      const getCellValue = (row: ExcelJS.Row, col: number): string => {
        const cell: ExcelJS.Cell = row.getCell(col);
        if (!cell) return '';
        const value: string | number | Date | undefined = cell.value as string | number | Date | undefined;
        if (value === null || value === undefined) return '';
        if (value instanceof Date) {
          // ExcelJS 把日期单元格读成 UTC 时间戳，其 UTC 分量才是表格中显示的墙上时间；
          // 直接 String() 再解析会 +8 小时，晚间账单会漂移到第二天。这里取 UTC 分量重建本地时间
          const pad2 = (n: number): string => n < 10 ? '0' + n : '' + n;
          return value.getUTCFullYear() + '-' + pad2(value.getUTCMonth() + 1) + '-' + pad2(value.getUTCDate()) +
            ' ' + pad2(value.getUTCHours()) + ':' + pad2(value.getUTCMinutes()) + ':' + pad2(value.getUTCSeconds());
        }
        return String(value).trim();
      };
      let headerRowIndex: number = -1;
      const rowCount: number = worksheet.actualRowCount;
      for (let i: number = 1; i <= rowCount; i++) {
        const row: ExcelJS.Row = worksheet.getRow(i);
        const cell1: string = getCellValue(row, 1);
        const fullRow: string = getCellValue(row, 1) + getCellValue(row, 2) + getCellValue(row, 3) + getCellValue(row, 4);
        if (cell1.includes('交易时间') ||
          fullRow.includes('交易时间交易类型交易对方') ||
          fullRow.includes('交易时间交易类型交易对方商品收/支金额(元)')) {
          headerRowIndex = i;
          break;
        }
      }
      if (headerRowIndex !== -1) {
        for (let i: number = headerRowIndex + 1; i <= rowCount; i++) {
          const row: ExcelJS.Row = worksheet.getRow(i);
          const timeStr: string = getCellValue(row, 1);
          const transType: string = getCellValue(row, 2);
          const counterparty: string = getCellValue(row, 3);
          const name: string = getCellValue(row, 4);
          const typeStr: string = getCellValue(row, 5);
          const amountStr: string = getCellValue(row, 6);
          const statusStr: string = getCellValue(row, 8); // 当前状态
          const merchantNo: string = getCellValue(row, 10); // 商户单号（退款按订单匹配用）

          if (!timeStr || !amountStr) continue;

          const cleanAmountStr: string = amountStr.replace(/[^0-9.-]/g, '');
          const amount: number = parseFloat(cleanAmountStr);
          if (isNaN(amount) || amount === 0) continue;

          const rowDate: Date = new Date(timeStr);
          if (isNaN(rowDate.getTime())) continue;

          const isRefundRow: boolean = transType.indexOf('退款') !== -1 || statusStr.indexOf('退款') !== -1;
          // 原支出行状态标注退款：导出把退款折叠进原行，不记支出
          if (typeStr === '支出' && statusStr.indexOf('退款') !== -1) {
            const folded: ParsedRefund = {
              date: rowDate.getTime(),
              amount: Math.abs(amount),
              counterparty: counterparty,
              product: name,
              source: '微信',
              orderNo: merchantNo
            };
            foldedRefunds.push(folded);
            continue;
          }
          // 退款行（收/支为「/」「收入」等但带退款标记）：收集待抵扣，不单独入账
          if (isRefundRow && typeStr !== '支出') {
            const refund: ParsedRefund = {
              date: rowDate.getTime(),
              amount: Math.abs(amount),
              counterparty: counterparty,
              product: name,
              source: '微信',
              orderNo: merchantNo
            };
            parsedRefunds.push(refund);
            continue;
          }
          if (typeStr !== '收入' && typeStr !== '支出') continue;

          const item: ParsedBillData = {
            timeStr: timeStr,
            transType: transType,
            counterparty: counterparty,
            name: name,
            typeStr: typeStr,
            amount: Math.abs(amount),
            refundAmount: 0,
            orderNo: merchantNo
          };
          parsedData.push(item);
        }
      }
    }
    // 退款抵扣：优先抵扣本文件内的原支出（保留账单记录，全额退款也保留为 0 元账单），
    // 其次确认折叠退款行，其余留待抵扣既有账单
    parsedRefunds.sort((a: ParsedRefund, b: ParsedRefund): number => a.date - b.date);
    for (let ri: number = 0; ri < parsedRefunds.length; ri++) {
      const r: ParsedRefund = parsedRefunds[ri];
      // 幂等：该退款此前已抵扣过既有账单（有记录），本次不再重复抵扣
      if (refundAlreadyApplied(r)) {
        continue;
      }
      let bestIdx: number = -1;
      // 第一优先：商户单号相同的行（同一笔订单的退款）
      for (let i: number = 0; i < parsedData.length; i++) {
        const item: ParsedBillData = parsedData[i];
        if (item.typeStr !== '支出') {
          continue;
        }
        const itemDate: Date = new Date(item.timeStr);
        if (isNaN(itemDate.getTime()) || itemDate.getTime() > r.date ||
          item.amount + item.refundAmount + 0.005 < r.amount) {
          continue;
        }
        if (refundOrderCmp(r, item.orderNo) !== 1) {
          continue;
        }
        if (bestIdx === -1 || itemDate.getTime() > new Date(parsedData[bestIdx].timeStr).getTime()) {
          bestIdx = i;
        }
      }
      // 第二优先：名称匹配（双方订单号不同则排除，避免误抵其他订单）
      if (bestIdx === -1) {
        for (let i: number = 0; i < parsedData.length; i++) {
          const item: ParsedBillData = parsedData[i];
          if (item.typeStr !== '支出') {
            continue;
          }
          const itemDate: Date = new Date(item.timeStr);
          if (isNaN(itemDate.getTime()) || itemDate.getTime() > r.date ||
            item.amount + item.refundAmount + 0.005 < r.amount) {
            continue;
          }
          if (refundOrderCmp(r, item.orderNo) === 0) {
            continue;
          }
          const matched: boolean =
            (r.counterparty !== '' && item.counterparty !== '' && r.counterparty === item.counterparty) ||
            (r.product !== '' && item.name !== '' &&
              (r.product === item.name || r.product.indexOf(item.name) !== -1 || item.name.indexOf(r.product) !== -1));
          if (!matched) {
            continue;
          }
          if (bestIdx === -1 || itemDate.getTime() > new Date(parsedData[bestIdx].timeStr).getTime()) {
            bestIdx = i;
          }
        }
      }
      if (bestIdx !== -1) {
        const item: ParsedBillData = parsedData[bestIdx];
        item.refundAmount = Math.round((item.refundAmount + r.amount) * 100) / 100;
        item.amount = Math.round((item.amount - r.amount) * 100) / 100;
        if (item.amount < 0) {
          item.amount = 0;
        }
        refundNettedCount++;
        continue;
      }
      let foldedHit: boolean = false;
      for (let fi: number = 0; fi < foldedRefunds.length; fi++) {
        const f: ParsedRefund = foldedRefunds[fi];
        if (f.date <= r.date && Math.abs(f.amount - r.amount) < 0.005 && refundMatchesFolded(r, f)) {
          foldedHit = true;
          break;
        }
      }
      if (foldedHit) {
        refundNettedCount++;
        continue;
      }
      pendingRefunds.push(r);
    }
    const currentCats: Array<string> = categoriesOf(findLedgerById(currentLedgerId));
    for (let i: number = 0; i < parsedData.length; i++) {
      const item: ParsedBillData = parsedData[i];
      const date: Date = new Date(item.timeStr);
      if (isNaN(date.getTime())) {
        continue;
      }
      let finalName: string = '';
      if (item.counterparty && item.transType) {
        finalName = item.counterparty + ' - ' + item.transType;
      } else if (item.counterparty) {
        finalName = item.counterparty;
      } else if (item.transType) {
        finalName = item.transType;
      } else {
        finalName = item.name || '微信账单';
      }
      const finalType: '收入' | '支出' = item.typeStr === '收入' ? '收入' : '支出';
      // 重复导入旧文件时，扣掉此前已抵扣的退款再查重/入库
      const effectiveAmount: number = applyRefundHistory(date.getTime(), item.amount, finalName, item.orderNo);
      if (effectiveAmount < 0.005 && item.refundAmount <= 0) {
        // 此前已被退款完全抵扣（账单已按 0 元入库），跳过
        continue;
      }
      const importAmount: number = effectiveAmount < 0 ? 0 : effectiveAmount;
      if (isDuplicate(date.getTime(), importAmount, finalName)) {
        continue;
      }
      const guessed: string = guessCategoryLocal(item.name || '', item.transType, item.counterparty || '');
      // 猜测分类不在当前账本分类中时回退
      const category: string = fallbackCategory(guessed, currentCats);
      newBills.push({
        id: idBase + importedCount,
        name: finalName,
        amount: importAmount,
        type: finalType,
        date: date.getTime(),
        category: category,
        source: '微信',
        ledgerId: currentLedgerId,
        refundAmount: item.refundAmount > 0 ? item.refundAmount : undefined,
        originalAmount: item.refundAmount > 0 ? Math.round((item.amount + item.refundAmount) * 100) / 100 : undefined,
        orderNo: item.orderNo !== '' ? item.orderNo : undefined
      });
      rememberDate(date.getTime(), effectiveAmount, finalName);
      importedCount++;
    }
  }

  // ===== 既有账单抵扣（退款不在本文件内时，抵扣此前导入的原账单） =====
  const existingUpdates: Array<ExistingBillUpdate> = [];
  const REFUND_MATCH_WINDOW_MS: number = 90 * 24 * 60 * 60 * 1000;
  for (let ri: number = 0; ri < pendingRefunds.length; ri++) {
    const r: ParsedRefund = pendingRefunds[ri];
    // 幂等：该退款此前导入时已抵扣过，跳过
    if (refundAlreadyApplied(r)) {
      continue;
    }
    // 在既有支出中找原账单：退款前 90 天内、累计退款不超原支付，订单号优先匹配，名称兜底，取最近的一笔
    let best: BillItem | undefined = undefined;
    // 第一优先：商户单号/商家订单号相同的账单（同一笔订单）
    for (let k: number = 0; k < existingBills.length; k++) {
      const b: BillItem = existingBills[k];
      if (!inCurrentLedger(b)) {
        continue;
      }
        if (b.type !== '支出') {
          continue;
        }
        if (b.date > r.date || r.date - b.date > REFUND_MATCH_WINDOW_MS) {
          continue;
        }
        const bOriginal: number = b.originalAmount !== undefined ? b.originalAmount : b.amount;
      const bRefunded: number = b.refundAmount !== undefined ? b.refundAmount : 0;
      if (bOriginal - bRefunded + 0.005 < r.amount) {
        continue;
      }
      if (refundOrderCmp(r, b.orderNo !== undefined ? b.orderNo : '') !== 1) {
        continue;
      }
      if (best === undefined || b.date > best.date || (b.date === best.date && b.amount > best.amount)) {
        best = b;
      }
    }
    // 第二优先：名称匹配（双方订单号都存在但不同则排除，避免误抵其他订单）
    if (best === undefined) {
      for (let k: number = 0; k < existingBills.length; k++) {
        const b: BillItem = existingBills[k];
        if (!inCurrentLedger(b)) {
          continue;
        }
        if (!countsAsExpense(b.type, b.txnType)) {
          continue;
        }
        if (b.date > r.date || r.date - b.date > REFUND_MATCH_WINDOW_MS) {
          continue;
        }
        const bOriginal: number = b.originalAmount !== undefined ? b.originalAmount : b.amount;
        const bRefunded: number = b.refundAmount !== undefined ? b.refundAmount : 0;
        if (bOriginal - bRefunded + 0.005 < r.amount) {
          continue;
        }
        if (refundOrderCmp(r, b.orderNo !== undefined ? b.orderNo : '') === 0) {
          continue;
        }
        if (!refundMatchesBill(r, b.name)) {
          continue;
        }
        if (best === undefined || b.date > best.date || (b.date === best.date && b.amount > best.amount)) {
          best = b;
        }
      }
    }
    if (best === undefined) {
      refundUnmatchedCount++;
      continue;
    }
    const originalAmount: number = best.originalAmount !== undefined ? best.originalAmount : best.amount;
    const newRefundTotal: number = Math.round(((best.refundAmount !== undefined ? best.refundAmount : 0) + r.amount) * 100) / 100;
    let newAmount: number = Math.round((originalAmount - newRefundTotal) * 100) / 100;
    if (newAmount < 0) {
      newAmount = 0;
    }
    const record: RefundRecord = {
      refundDate: r.date,
      amount: r.amount,
      key: refundKey(r),
      billDate: best.date,
      billName: best.name,
      billId: best.id,
      orderNo: r.orderNo
    };
    refundRecords.push(record);
    // 同步更新查重索引中的金额键，保证重复导入时按净额查重
    const oldKey: string = best.amount + '|' + best.name;
    const oldDates: Array<number> | undefined = dateMap.get(oldKey);
    if (oldDates !== undefined) {
      const idx: number = oldDates.indexOf(best.date);
      if (idx !== -1) {
        oldDates.splice(idx, 1);
      }
      if (oldDates.length === 0) {
        dateMap.delete(oldKey);
      }
    }
    rememberDate(best.date, newAmount, best.name);
    best.amount = newAmount;
    best.refundAmount = newRefundTotal;
    best.originalAmount = originalAmount;
    const update: ExistingBillUpdate = {
      id: best.id,
      amount: newAmount,
      refundAmount: newRefundTotal,
      originalAmount: originalAmount
    };
    existingUpdates.push(update);
     refundNettedCount++;
  }

  // 合并结果的序列化也在 worker 完成（主线程不再对大数组做 JSON.stringify）
  const mergedJson: string = JSON.stringify(existingBills.concat(newBills));
  const result: ImportWorkerResult = {
    newBills: newBills,
    importedCount: importedCount,
    mergedJson: mergedJson,
    refundRecordsJson: JSON.stringify(refundRecords),
    refundNettedCount: refundNettedCount,
    refundUnmatchedCount: refundUnmatchedCount,
    existingUpdates: existingUpdates
  };
  return result;
  
}
