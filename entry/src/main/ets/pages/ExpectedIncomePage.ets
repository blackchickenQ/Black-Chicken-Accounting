// pages/ExpectedIncomePage.ets
// 预期收入：家教、勤工助学、奖学金等到账前先记在这里；到账后一键转为真实收入账单。
// 预期收入不计入余额与收支统计，避免把还没拿到的钱当成可用资金。
import { nativeSheet } from '../common/NativeSheet';
import dataPreferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import { BrandSignals, DeviceSignals } from '../common/V2Signals';
import { IncomingSheet } from './IncomingSheet';
import { amountInCents, BalanceRow } from '../common/CampusFlows';
import { EXPECTED_KEY, ExpectedIncome, currentLedger, commitStrings, receiveFunds } from '../common/LedgerPosting';
import { CampusHeader, CampusEmptyState, CampusSummary } from './CampusPageParts';
import { RevealBox, CARD_FEEDBACK, staggerDelay } from '../common/Motion';

@ComponentV2
struct ExpectedIncomePage {
  pathStack: NavPathStack = new NavPathStack();
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Local devSignals: DeviceSignals = DeviceSignals.connect();
  @Computed get isWideScreen(): boolean { return this.devSignals.isWideScreen; }
  @Computed get navBarVp(): number { return this.devSignals.navBarVp; }

  @Local items: ExpectedIncome[] = [];
  @Local total: number = 0;
  @Local busy: boolean = false;
  @Local ledgerId: number = 1;
  @Local loaded: boolean = false;
  @Local showEditor: boolean = false;
  @Local editId: number = 0;
  @Local inputName: string = '';
  @Local inputAmount: string = '';
  @Local inputNote: string = '';
  @Local expectedDate: number = 0;
  @Local sourceOptions: string[] = ['现金', '微信', '支付宝', '银行卡'];
  @Local selectedSource: string = '微信';

  aboutToAppear(): void {
    this.loadAll();
  }

  async loadAll(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      this.ledgerId = currentLedger(prefs).id;
      const raw = await prefs.get(EXPECTED_KEY, '[]') as string;
      const list = JSON.parse(raw) as ExpectedIncome[];
      list.sort((a: ExpectedIncome, b: ExpectedIncome) => {
        const da: number = a.expectedDate > 0 ? a.expectedDate : Number.MAX_SAFE_INTEGER;
        const db: number = b.expectedDate > 0 ? b.expectedDate : Number.MAX_SAFE_INTEGER;
        return da - db;
      });
      let sum: number = 0;
      for (const item of list) sum += item.amount;
      this.items = list;
      this.total = Math.round(sum * 100) / 100;
      const assetRaw = await prefs.get('asset_categories', '[]') as string;
      const assets = JSON.parse(assetRaw) as BalanceRow[];
      const options: string[] = [];
      for (const a of assets) options.push(a.name);
      if (options.length === 0) options.push('现金', '微信', '支付宝', '银行卡');
      this.sourceOptions = options;
      this.loaded = true;
    } catch (e) {
      console.error('加载预期收入失败', e);
      this.loaded = true;
    }
  }

  openAdd(): void {
    this.editId = 0;
    this.inputName = '';
    this.inputAmount = '';
    this.inputNote = '';
    this.expectedDate = 0;
    this.selectedSource = this.sourceOptions.length > 0 ? this.sourceOptions[0] : '现金';
    this.showEditor = true;
  }

  openEdit(item: ExpectedIncome): void {
    this.editId = item.id;
    this.inputName = item.name;
    this.inputAmount = item.amount.toString();
    this.inputNote = item.note;
    this.expectedDate = item.expectedDate;
    this.selectedSource = item.source;
    this.showEditor = true;
  }

  async submitEditor(): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const name: string = this.inputName.trim();
      const amount: number = amountInCents(this.inputAmount) / 100;
      if (name.length === 0) {
        this.getUIContext().getPromptAction().showToast({ message: '请填写收入名称', duration: 1500 });
        return;
      }
      if (!Number.isFinite(amount) || amount <= 0) {
        this.getUIContext().getPromptAction().showToast({ message: '请填写有效金额', duration: 1500 });
        return;
      }
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const list = JSON.parse(prefs.getSync(EXPECTED_KEY, '[]') as string) as ExpectedIncome[];
      const old = list.find((it: ExpectedIncome) => it.id === this.editId);
      if (this.editId && !old) {
        this.getUIContext().getPromptAction().showToast({ message: '这笔收入已处理' });
      } else {
        const now = Date.now();
        const item: ExpectedIncome = {
          id: old?.id ?? now, name, amount, source: this.selectedSource, ledgerId: old?.ledgerId ?? this.ledgerId,
          expectedDate: this.expectedDate, note: this.inputNote, createdAt: old?.createdAt ?? now
        };
        if (old) list[list.indexOf(old)] = item;
        else list.push(item);
        await commitStrings(prefs, [{ key: EXPECTED_KEY, value: JSON.stringify(list) }]);
      }
      this.showEditor = false;
      await this.loadAll();
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  async deleteItem(item: ExpectedIncome): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const result = await this.getUIContext().getPromptAction().showDialog({
        title: '删除预期收入',
        message: '删除「' + item.name + '」？不会影响已有账单。',
        buttons: [
          { text: '取消', color: $r('app.color.text_secondary') },
          { text: '删除', color: $r('app.color.expense_red') }
        ]
      });
      if (result.index !== 1) return;
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const list = JSON.parse(prefs.getSync(EXPECTED_KEY, '[]') as string) as ExpectedIncome[];
      await commitStrings(prefs, [{ key: EXPECTED_KEY,
        value: JSON.stringify(list.filter((it: ExpectedIncome) => it.id !== item.id)) }]);
      await this.loadAll();
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  async confirmReceived(item: ExpectedIncome): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const ledger = currentLedger(prefs, item.ledgerId);
      const result = await this.getUIContext().getPromptAction().showDialog({
        title: '确认到账 ¥' + item.amount.toFixed(2),
        message: item.name + '\n到账账户  ' + item.source + '\n记入账本  ' + ledger.name,
        buttons: [
          { text: '取消', color: $r('app.color.text_secondary') },
          { text: '已到账', color: this.brandMain }
        ]
      });
      if (result.index !== 1) return;
      const saved = await receiveFunds(prefs, item.id, false, ledger.id);
      await this.loadAll();
      this.getUIContext().getPromptAction().showToast({ message: saved ? '已记入' + item.source : '该记录已处理' });
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '到账未完成，请重试' });
    } finally {
      this.busy = false;
    }
  }

  private dateText(ts: number): string {
    if (ts <= 0) return '未设置到账日';
    const d: Date = new Date(ts);
    return (d.getMonth() + 1) + '月' + d.getDate() + '日预计到账';
  }

  @Builder
  EditorSheet() {
    IncomingSheet({
      brandMain: this.brandMain, busy: this.busy, accounts: this.sourceOptions,
      initialName: this.inputName, initialAmount: this.inputAmount, initialSource: this.selectedSource,
      initialDate: this.expectedDate, initialNote: this.inputNote, editing: this.editId > 0,
      cancel: () => { this.showEditor = false; },
      save: (name: string, amount: string, date: number, source: string, note: string) => {
        this.inputName = name;
        this.inputAmount = amount;
        this.selectedSource = source;
        this.expectedDate = date;
        this.inputNote = note;
        this.submitEditor();
      }
    })
  }

  build() {
    NavDestination() {
      Column() {
        CampusHeader({
          title: '预期收入', actionLabel: '添加预期收入', actionEnabled: this.loaded && !this.busy,
          onBack: () => { this.pathStack.pop(); },
          onAction: () => { this.openAdd(); }
        })
        CampusSummary({ label: '待到账合计', amount: this.total, note: '确认到账后才会计入余额' })

        if (this.loaded && this.items.length === 0) {
          CampusEmptyState({
            symbol: $r('sys.symbol.hourglass'),
            heading: '还没有待到账的收入',
            hint: '家教工资、勤工助学补贴和奖学金，都可以先记在这里。',
            actionLabel: '添加预期收入', actionEnabled: !this.busy,
            onAction: () => { this.openAdd(); }
          }).layoutWeight(1)
        } else {
          List({ space: 10 }) {
            Repeat<ExpectedIncome>(this.items)
              .each((row: RepeatItem<ExpectedIncome>) => {
                ListItem() {
                  RevealBox({ delayMs: staggerDelay(row.index, 40, 320), enterScale: 0.94, enterOffsetY: 18 }) {
                  Column() {
                    Row() {
                      Column() {
                        Text(row.item.name)
                          .fontSize(16)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                        Text(this.dateText(row.item.expectedDate) + ' · ' + row.item.source)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .margin({ top: 3 })
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)

                      Text('¥' + row.item.amount.toFixed(2))
                        .constraintSize({ maxWidth: '55%' }).minFontSize(11).maxFontSize(18).maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .margin({ left: 8 }).fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                    }
                    .width('100%')

                    if (row.item.note) {
                      Text(row.item.note).fontSize(13).fontColor($r('app.color.text_secondary'))
                        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).alignSelf(ItemAlign.Start)
                        .margin({ top: 6 })
                    }
                    Row() {
                      Button('确认到账').height(44).fontSize(14).enabled(!this.busy).fontColor(Color.White)
                        .backgroundColor(this.brandSignals.deep)
                        .onClick(() => { this.confirmReceived(row.item); })
                      Blank()
                      Button('编辑', { buttonStyle: ButtonStyleMode.TEXTUAL }).height(44).fontSize(14)
                        .fontColor($r('app.color.text_secondary'))
                        .onClick(() => { this.openEdit(row.item); })
                      Button('删除', { buttonStyle: ButtonStyleMode.TEXTUAL }).height(44).fontSize(14)
                        .fontColor($r('app.color.expense_red'))
                        .onClick(() => { this.deleteItem(row.item); })
                    }
                    .width('100%')
                    .margin({ top: 10 })
                  }
                  .width('100%')
                  .padding(16)
                  .backgroundColor($r('app.color.card_bg'))
                  .borderRadius(22)
                  .attributeModifier(CARD_FEEDBACK)
                  }
                }
              }).key((item: ExpectedIncome) => item.id.toString()).virtualScroll()

            ListItem() {
              Column().height(this.navBarVp + 8)
            }
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16 })
      .constraintSize({ maxWidth: this.isWideScreen ? 640 : '100%' })
      .backgroundColor($r('app.color.bg_main'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .bindSheet(!!this.showEditor, this.EditorSheet(), nativeSheet({
        preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
        width: this.isWideScreen ? 556 : undefined,
        height: this.isWideScreen ? 570 : SheetSize.LARGE,
        keyboardAvoidMode: this.isWideScreen ? SheetKeyboardAvoidMode.TRANSLATE_AND_SCROLL : SheetKeyboardAvoidMode.RESIZE_ONLY,
        maskColor: '#65050914',
        showClose: true, dragBar: true, backgroundColor: $r('app.color.card_bg'),
        onDisappear: () => { this.showEditor = false; }
      }))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bg_main'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}

@Builder
export function ExpectedIncomePageBuilder(name: string, param: object) {
  if (name === 'ExpectedIncomePage') {
    ExpectedIncomePage()
  }
}
