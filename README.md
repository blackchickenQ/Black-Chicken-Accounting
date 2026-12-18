# 乌鸡记账 · Black Chicken Accounting

面向大学生日常生活的 HarmonyOS 个人财务应用：把「钱花在哪、还能花多少、跟同学谁欠谁」一次记清楚。

- 包名：`com.bcq.myapplication`
- 版本：1.6.0（versionCode 1000007）
- 目标平台：HarmonyOS（`targetSdkVersion 26.0.0`，`compatibleSdkVersion 5.0.2(14)`）
- 设备形态：手机 / 平板

## 功能亮点

### 记账
- 支出、收入、账户间转账三类基础记录；转出/转入账户分开选择，对调一键完成
- 资金往来独立建模：借出、借入、收回、归还、报销、退款、手续费，均不计入收支统计
- 记一笔支持分类快选、账户快选、标签、小票 OCR 识别、语音记账、消费地点记录
- 未保存内容自动暂存草稿，下次打开原样恢复
- 撤销与回收站：删除的账单可恢复，恢复时按业务类型正确回滚账户余额

### 校园场景
- **AA 分账**：按人数平分或逐人填金额，登记垫付方向后可一键生成往来账
- **往来账**：按「人 + 账本」汇总应收应付，支持分次结清，不与收支统计混算
- **报销台账**：先登记垫付，报销到账后再确认，避免把「还没报销回来的钱」当成已花掉
- **预期收入**：家教工资、勤工助学补贴、奖学金等到账前先记账，确认到账才计入余额
- **生活费与月预算**：按学期/月度规划，支援结余结转与预算日历

### 账务与资产
- 多账本管理，账单跨账本隔离统计
- 账户体系（现金/微信/支付宝/银行卡/理财等 8 类），支持初始余额与按账单校准
- 储蓄目标、资产总览、净资产趋势
- 统计报表：周报、月报、年报、分类占比、日历热力

### 数据与安全
- CSV 导入导出（含业务类型、转入账户、往来对象等扩展列）
- 微信账单 / 支付宝账单导入，整库备份与恢复
- 隐私锁（应用回前台自动重新锁定）、桌面小组件、记账提醒
- 成就系统与游戏化激励（等级、XP、珍宝）

## 技术栈

- **语言 / UI**：ArkTS + ArkUI（声明式）
- **状态管理 V2**：`@ComponentV2` / `@Local` / `@Param` / `@Event` / `@Computed` / `@Monitor`，跨页面信号通过 `AppStorageV2` 桥接（`common/V2Signals.ets`）
- **路由**：`Navigation` + 系统路由表（`resources/base/profile/router_map.json`，`NavDestination`）
- **存储**：`@ohos.data.preferences`（无损本地化，无数据库依赖）
- **系统能力**：`@kit.UIDesignKit`（沉浸光感材质）、`@kit.CoreFileKit`（文件选择/分享）、`@kit.MediaKit`、通知与提醒、`@kit.ArkTS`（taskpool/util）
- **表格导出**：`@archermind/exceljs`
- **动效体系**：`common/Motion.ets` 统一提供弹簧曲线令牌（`MotionCurves`）、时长令牌（`MotionDuration`）、按压回弹（`BounceTouch` / `PRESS_FEEDBACK`）、入场包装（`RevealBox`）、数值脉冲（`PulseOnChange`）与内容切换过渡（`panelSwap` / `segmentSwap` / `contentSwap` / `popIn`）

## 目录结构

```
AppScope/                         应用级配置与图标
entry/
  src/main/
    ets/
      entryability/               主 Ability、隐私锁、启动流程
      entryformability/           桌面小组件
      common/                     业务模型与通用组件
        TxnType.ets               交易类型与统一统计口径（核心）
        AccountType.ets           账户类型与推导
        CampusFlows.ets           分账 / 往来账 / 报销的纯逻辑
        LedgerPosting.ets         台账落库与账户余额更新
        CampusBudget.ets          校园预算规划
        LivingPlan.ets            生活费与结余结转
        Motion.ets                动效令牌与动效组件
        AppChip.ets / AppSegment.ets  统一选项控件
      pages/
        Index.ets                 首页 / 记账主界面（账单、预算、最近账单）
        CalendarTab.ets           日历账单
        WealthTab.ets             财富与储蓄
        PendingPage.ets           往来账
        SplitBillPage.ets         AA 分账
        ReimbursePage.ets         报销台账
        ExpectedIncomePage.ets    预期收入
        ...                       报表、账本、分类、标签、回收站等
    resources/                    多语言、颜色、图标、路由表
  src/test/                       单元测试（校园预算、分账逻辑、生活费结转）
```

## 构建与运行

1. 安装 **DevEco Studio 26.0**（含 HarmonyOS SDK API 26）
2. 用 DevEco Studio 打开工程根目录，等待 `ohpm` 依赖同步
3. 配置签名：`build-profile.json5` 中的 `signingConfigs` 需要替换为你自己的证书（`.p12` / `.p7b` / `.cer`），签名信息不要提交到仓库
4. 连接真机或模拟器后运行：

```bash
hvigorw assembleHap --mode module -p product=default
```

或在 DevEco Studio 中直接点击 Run。

> 本项目未使用任何服务端接口，所有账单数据保存在设备本地 preferences 中，卸载或清空应用数据会丢失记录，请定期使用「备份数据」导出。

## 统计口径约定

- 仅「支出 / 收入」计入收支统计；转账、借出借入、收还款、报销、退款、手续费一律不计入
- 统一判定集中在 `common/TxnType.ets`（`countsAsIncome` / `countsAsExpense` / `isTransfer` / `isFundFlow`），所有报表、日历、小组件、成就均调用同一套函数
- 账户余额由「初始余额 + 账单流水」推导，支持手动校准

## 开发约定

- ArkTS 严格模式：禁止 `any` / `unknown`、`as` 断言、动态属性访问与结构化类型
- 状态管理一代一 struct：V1 装饰器与 V2 装饰器不混用
- 页面内局部动效统一走 `common/Motion.ets` 的令牌与组件，`NavDestination` 页面不再叠加整页转场

## License

未声明开源协议，代码仅供学习参考。
