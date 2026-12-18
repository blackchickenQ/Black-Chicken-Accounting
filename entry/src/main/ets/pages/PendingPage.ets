// pages/PendingPage.ets
// 往来账：汇总「借出 / 借入 / 还款」后每个人的应收、应付，帮助大学生管清同学间欠款。
import { nativeSheet } from '../common/NativeSheet';
import dataPreferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import { MotionCurves, RevealBox, CARD_FEEDBACK, staggerDelay, contentSwap, popIn } from '../common/Motion';
import { BrandSignals, DeviceSignals } from '../common/V2Signals';
import { BalanceRow, PendingEntry, PersonPending, pendingTotals, amountInCents } from '../common/CampusFlows';
import { LedgerRef, Payment, settle } from '../common/LedgerPosting';
import { AppChip } from '../common/AppChip';
import { AppSegment } from '../common/AppSegment';
import { SegmentButtonV2ItemOptions } from '@kit.ArkUI';
import { BillItem } from './Index';
import { CampusHeader, CampusEmptyState, CampusSummary } from './CampusPageParts';

@ComponentV2
struct PendingPage {
  pathStack: NavPathStack = new NavPathStack();
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Local devSignals: DeviceSignals = DeviceSignals.connect();
  @Computed get isWideScreen(): boolean { return this.devSignals.isWideScreen; }
  @Computed get navBarVp(): number { return this.devSignals.navBarVp; }
  @Local people: PersonPending[] = [];
  @Local totalReceivable: number = 0;
  @Local totalPayable: number = 0;
  @Local loaded: boolean = false;

  @Local ledgers: LedgerRef[] = [];
  @Local sources: string[] = [];
  @Local selectedSource: string = '';
  @Local paying: boolean = false;
  @Local showPayment: boolean = false;
  @Local selectedPerson: string = '';
  @Local selectedLedger: number = 1;
  @Local collecting: boolean = true;
  @Local limit: number = 0;
  @Local inputAmount: string = '';
  @Local tab: number = 0;
  @Local expanded: string[] = [];
  @Local loadFailed: boolean = false;
  private tabs: SegmentButtonV2ItemOptions[] = [{ text: '未结清' }, { text: '已结清' }, { text: '全部' }];

  @Computed get filtered(): PersonPending[] {
    return this.people.filter((p: PersonPending) => this.tab === 2 ||
      (this.tab === 0 ? p.receivable + p.payable > 0 : p.receivable + p.payable === 0));
  }

  async aboutToAppear(): Promise<void> {
    await this.loadPending();
  }

  async loadPending(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const bills = JSON.parse(prefs.getSync('bills_key', '[]') as string) as BillItem[];
      this.ledgers = JSON.parse(prefs.getSync('ledgers_key', '[]') as string) as LedgerRef[];
      const accounts = JSON.parse(prefs.getSync('asset_categories', '[]') as string) as BalanceRow[];
      this.sources = accounts.length ? accounts.map((a: BalanceRow) => a.name) : ['现金', '微信', '支付宝', '银行卡'];
      const totals = pendingTotals(bills, true);
      this.totalReceivable = totals.receivable;
      this.totalPayable = totals.payable;
      this.people = totals.people;
      this.loadFailed = false;
    } catch (e) {
      this.loadFailed = true;
    } finally {
      this.loaded = true;
    }
  }

  private ledgerName(id: number): string {
    const ledger = this.ledgers.find((item: LedgerRef) => item.id === id);
    return ledger ? ledger.name : '默认账本';
  }

  private personKey(person: PersonPending): string {
    return person.ledgerId + ':' + person.name;
  }

  private openPayment(person: PersonPending, collecting: boolean): void {
    if (this.paying) return;
    this.selectedPerson = person.name;
    this.selectedLedger = person.ledgerId;
    this.collecting = collecting;
    this.limit = Math.round((collecting ? person.receivable : person.payable) * 100);
    this.inputAmount = (this.limit / 100).toFixed(2);
    this.selectedSource = this.sources.includes('微信') ? '微信' : this.sources[0];
    this.showPayment = true;
  }

  private async postPayment(): Promise<void> {
    if (this.paying) return;
    const cents = amountInCents(this.inputAmount);
    if (cents <= 0 || cents > this.limit) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入不超过待结金额的正数，最多两位小数' });
      return;
    }
    this.paying = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const payment: Payment = { person: this.selectedPerson, ledgerId: this.selectedLedger,
        collecting: this.collecting, source: this.selectedSource, cents, expectedCents: this.limit };
      const saved = await settle(prefs, payment);
      this.showPayment = false;
      await this.loadPending();
      this.getUIContext().getPromptAction().showToast({
        message: saved ? (this.collecting ? '已记录收回 ¥' : '已记录归还 ¥') + (cents / 100).toFixed(2) :
          '往来金额有变化，请重新核对'
      });
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '结算未保存，请重试' });
    } finally {
      this.paying = false;
    }
  }

  @Builder
  PaymentSheet() {
    Column({ space: 12 }) {
      Text((this.collecting ? '收回借款' : '归还借款') + ' · ' + (this.selectedPerson || '未填写对象'))
        .fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary')).padding({ right: 44 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      Scroll() {
        Column({ space: 14 }) {
          Text(this.ledgerName(this.selectedLedger) + ' · 待结 ¥' + (this.limit / 100).toFixed(2))
            .fontSize(14).fontColor($r('app.color.text_secondary'))
          TextInput({ placeholder: '实际结算金额', text: this.inputAmount })
            .type(InputType.NUMBER_DECIMAL).height(54).fontSize(22).accessibilityText('本次结算金额，元')
            .fontColor($r('app.color.text_primary')).backgroundColor($r('app.color.category_btn_bg'))
            .onChange((v: string) => { this.inputAmount = v; })
          Text(this.collecting ? '收款账户' : '付款账户').fontSize(15).fontColor($r('app.color.text_primary'))
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.sources, (name: string) => {
              AppChip({ label: name, selected: this.selectedSource === name, brandMain: this.brandMain, chipHeight: 36,
                onTap: () => { this.selectedSource = name; } })
            }, (name: string) => name)
          }.width('100%')
          Text('可以分次结清。只记录已发生的收付款，更新账户余额，不计入收支统计。')
            .fontSize(14).fontColor($r('app.color.text_secondary'))
        }.alignItems(HorizontalAlign.Start).width('100%')
      }.width('100%').layoutWeight(1).align(Alignment.Top)
      Button(this.paying ? '保存中…' : (this.collecting ? '确认已收款' : '确认已还款'))
        .height(48).width('100%').backgroundColor(this.brandSignals.deep).fontColor(Color.White)
        .onClick(() => { this.postPayment(); })
    }.padding(20).alignItems(HorizontalAlign.Start).width('100%').height('100%').enabled(!this.paying)
      .transition(popIn(40))
  }

  private statusText(person: PersonPending): string {
    if (person.receivable > 0 && person.payable > 0) {
      return '应收 ¥' + person.receivable.toFixed(2) + ' · 应付 ¥' + person.payable.toFixed(2);
    }
    if (person.receivable > 0) return '待收回 ¥' + person.receivable.toFixed(2);
    if (person.payable > 0) return '待偿还 ¥' + person.payable.toFixed(2);
    return '已结清';
  }

  private entryText(entry: PendingEntry): string {
    const d: Date = new Date(entry.date);
    return (d.getMonth() + 1) + '月' + d.getDate() + '日 · ' + entry.kind + ' ¥' + entry.amount.toFixed(2);
  }

  build() {
    NavDestination() {
      Column() {
        CampusHeader({
          title: '往来账', actionLabel: '刷新', refresh: true,
          onBack: () => { this.pathStack.pop(); },
          onAction: () => { this.loadPending(); }
        })
        CampusSummary({ label: '别人欠我', amount: this.totalReceivable,
          secondLabel: '我欠别人', secondAmount: this.totalPayable })

        AppSegment({ items: this.tabs, selected: this.tab, segmentHeight: 44, itemHeight: 38, labelSize: 14,
          onSelect: (idx: number) => { this.tab = idx; } }).margin({ bottom: 12 })
        if (this.loadFailed) {
          Button('加载失败，重新读取').onClick(() => { this.loadPending(); })
        } else if (this.loaded && this.filtered.length === 0) {
          CampusEmptyState({
            symbol: $r('sys.symbol.arrow_left_arrow_right'),
            heading: !this.people.length ? '还没有往来记录' : (this.tab === 0 ? '已经全部结清' : '暂无结清记录'),
            hint: !this.people.length ? '在「记一笔」里选择借出或借入，也可以从 AA 分账登记待收款或待还款。' :
              (this.tab === 0 ? '可以在「已结清」里查看之前的收付款。' : '收回或还清后，对应的往来记录会出现在这里。')
          }).layoutWeight(1)
        } else {
          List({ space: 10 }) {
            Repeat<PersonPending>(this.filtered)
              .each((row: RepeatItem<PersonPending>) => {
                ListItem() {
                  RevealBox({ delayMs: staggerDelay(row.index, 40, 320), enterScale: 0.94, enterOffsetY: 18 }) {
                  Column() {
                    Row() {
                      Column() {
                        Text((row.item.name || '未').substring(0, 1))
                          .fontSize(16)
                          .fontWeight(FontWeight.Bold)
                          .fontColor($r('app.color.text_white'))
                      }
                      .width(36)
                      .height(36)
                      .borderRadius(18)
                      .justifyContent(FlexAlign.Center)
                      .alignItems(HorizontalAlign.Center)
                      .backgroundColor(this.brandMain)

                      Column() {
                        Text((row.item.name || '未填写对象') + ' · ' + this.ledgerName(row.item.ledgerId))
                          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(16)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                        Text(this.statusText(row.item))
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .margin({ top: 3 })
                      }
                      .alignItems(HorizontalAlign.Start)
                      .margin({ left: 12 })
                      .layoutWeight(1)

                    }
                    .width('100%')
                    if (row.item.receivable > 0 || row.item.payable > 0) {
                      Row({ space: 10 }) {
                        if (row.item.receivable > 0) {
                          Button('记收回').height(44).layoutWeight(1).fontSize(15)
                            .backgroundColor(this.brandSignals.deep).fontColor(Color.White)
                            .onClick(() => { this.openPayment(row.item, true); })
                        }
                        if (row.item.payable > 0) {
                          Button('记归还').height(44).layoutWeight(1).fontSize(15)
                            .backgroundColor($r('app.color.category_btn_bg')).fontColor(this.brandMain)
                            .onClick(() => { this.openPayment(row.item, false); })
                        }
                      }.width('100%').margin({ top: 12 })
                    }
                    // 最近 3 条明细
                    ForEach(this.expanded.includes(this.personKey(row.item)) ? row.item.entries : row.item.entries.slice(0, 3), (entry: PendingEntry) => {
                      Row() {
                        Text(entry.label)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1)
                        Text(this.entryText(entry))
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .margin({ left: 8 })
                      }
                      .width('100%')
                      .margin({ top: 6 })
                      .transition(contentSwap())
                    }, (entry: PendingEntry) => entry.id.toString())
                    if (row.item.entries.length > 3) {
                      Button(this.expanded.includes(this.personKey(row.item)) ? '收起' : '全部 ' + row.item.entries.length + ' 笔')
                        .height(40).fontSize(14).fontColor(this.brandMain).backgroundColor(Color.Transparent)
                        .onClick(() => {
                          const key = this.personKey(row.item);
                          this.getUIContext().animateTo({ curve: MotionCurves.SOFT }, () => {
                            this.expanded = this.expanded.includes(key) ? this.expanded.filter(k => k !== key) : [...this.expanded, key];
                          });
                        })
                    }
                  }
                  .width('100%')
                  .padding(16)
                  .backgroundColor($r('app.color.card_bg'))
                  .borderRadius(22)
                  .attributeModifier(CARD_FEEDBACK)
                  }
                }
              }).key((person: PersonPending) => this.personKey(person)).virtualScroll()
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)

          Text('不同账本里的同名对象分开结算。收回和归还不会重复计入收支。')
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
            .padding({ top: 8, bottom: this.navBarVp + 8 })
        }
      }
      .width('100%')
      .height('100%')
      .bindSheet(!!this.showPayment, this.PaymentSheet(), nativeSheet({
        preferType: this.isWideScreen ? SheetType.CENTER : SheetType.BOTTOM,
        width: this.isWideScreen ? 556 : undefined,
        height: this.isWideScreen ? 420 : SheetSize.MEDIUM,
        detents: this.isWideScreen ? undefined : [SheetSize.MEDIUM, SheetSize.LARGE],
        keyboardAvoidMode: this.isWideScreen ? SheetKeyboardAvoidMode.TRANSLATE_AND_SCROLL : SheetKeyboardAvoidMode.RESIZE_ONLY,
        maskColor: '#65050914',
        showClose: true, dragBar: true, backgroundColor: $r('app.color.card_bg'),
        onDisappear: () => { this.showPayment = false; }
      }))
      .padding({ left: 16, right: 16 })
      .constraintSize({ maxWidth: this.isWideScreen ? 640 : '100%' })
      .backgroundColor($r('app.color.bg_main'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bg_main'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
    })
  }
}

// 系统路由表（router_map.json）构建入口
@Builder
export function PendingPageBuilder(name: string, param: object) {
  if (name === 'PendingPage') {
    PendingPage()
  }
}
