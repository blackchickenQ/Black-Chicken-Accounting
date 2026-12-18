// pages/SplitBillPage.ets
// AA 分账：一次消费按人数/自定义金额分摊，算清谁该给谁多少；可一键生成往来账。
import { nativeSheet } from '../common/NativeSheet';
import dataPreferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';
import { BrandSignals, DeviceSignals } from '../common/V2Signals';
import { SegmentButtonV2ItemOptions } from '@kit.ArkUI';
import { AppChip } from '../common/AppChip';
import { AppSegment } from '../common/AppSegment';
import { SplitMember, SplitRecord, amountInCents, splitShares, splitDebts } from '../common/CampusFlows';
import { SPLIT_KEY, currentLedger, postSplit, commitStrings } from '../common/LedgerPosting';
import { CampusHeader, CampusEmptyCard } from './CampusPageParts';
import { PRESS_FEEDBACK, RevealBox, CARD_FEEDBACK, staggerDelay, popIn } from '../common/Motion';

@ComponentV2
struct SplitBillPage {
  pathStack: NavPathStack = new NavPathStack();
  @Local brandSignals: BrandSignals = BrandSignals.connect();
  @Computed get brandMain(): string { return this.brandSignals.main; }
  @Local devSignals: DeviceSignals = DeviceSignals.connect();
  @Computed get isWideScreen(): boolean { return this.devSignals.isWideScreen; }
  @Computed get navBarVp(): number { return this.devSignals.navBarVp; }

  @Local records: SplitRecord[] = [];
  @Local busy: boolean = false;
  @Local ledgerId: number = 1;
  @Local loaded: boolean = false;
  @Local showEditor: boolean = false;
  @Local inputTitle: string = '';
  @Local inputTotal: string = '';
  @Local inputName: string = '';
  @Local memberNames: string[] = [];
  @Local payer: string = '';
  @Local self: string = '我';
  private modes: SegmentButtonV2ItemOptions[] = [{ text: '平均分' }, { text: '自定义金额' }];
  @Local equalSplit: boolean = true;
  @Local customShares: string[] = [];

  aboutToAppear(): void {
    this.loadAll();
  }

  async loadAll(): Promise<void> {
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      this.ledgerId = currentLedger(prefs).id;
      const raw = await prefs.get(SPLIT_KEY, '[]') as string;
      const list = JSON.parse(raw) as SplitRecord[];
      list.sort((a: SplitRecord, b: SplitRecord) => b.date - a.date);
      this.records = list;
      this.loaded = true;
    } catch (e) {
      console.error('加载分账记录失败', e);
      this.loaded = true;
    }
  }

  private async readRecords(): Promise<SplitRecord[]> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const prefs = await dataPreferences.getPreferences(context, 'bill_data');
    const raw = await prefs.get(SPLIT_KEY, '[]') as string;
    return JSON.parse(raw) as SplitRecord[];
  }

  private async saveRecords(list: SplitRecord[]): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const prefs = await dataPreferences.getPreferences(context, 'bill_data');
    await commitStrings(prefs, [{ key: SPLIT_KEY, value: JSON.stringify(list) }]);
  }

  openAdd(name: string = ''): void {
    this.inputTitle = name;
    this.inputTotal = '';
    this.inputName = '';
    this.memberNames = ['我'];
    this.payer = '我';
    this.self = '我';
    this.equalSplit = true;
    this.customShares = [''];
    this.showEditor = true;
  }

  addMember(): void {
    const name: string = this.inputName.trim();
    if (name.length === 0) return;
    if (this.memberNames.includes(name)) {
      this.getUIContext().getPromptAction().showToast({ message: '成员已存在', duration: 1200 });
      return;
    }
    this.memberNames = [...this.memberNames, name];
    this.customShares = [...this.customShares, ''];
    if (!this.self || name === '我') this.self = name;
    if (this.payer.length === 0) this.payer = name;
    this.inputName = '';
  }

  removeMember(name: string): void {
    const idx: number = this.memberNames.indexOf(name);
    this.memberNames = this.memberNames.filter((item: string) => item !== name);
    this.customShares = this.customShares.filter((item: string, i: number) => i !== idx);
    if (this.self === name) this.self = this.memberNames[0] || '';
    if (this.payer === name) this.payer = this.memberNames.length > 0 ? this.memberNames[0] : '';
  }

  @Computed get preview(): SplitMember[] {
    return splitShares(this.memberNames, this.payer, amountInCents(this.inputTotal),
      this.equalSplit ? [] : this.customShares);
  }

  @Computed get difference(): number {
    let diff = amountInCents(this.inputTotal);
    for (const member of this.preview) diff -= Math.round(member.share * 100);
    return diff;
  }

  async submitEditor(): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const title: string = this.inputTitle.trim();
      const total: number = amountInCents(this.inputTotal) / 100;
      if (title.length === 0) {
        this.getUIContext().getPromptAction().showToast({ message: '请填写分账名称', duration: 1500 });
        return;
      }
      if (!Number.isFinite(total) || total <= 0) {
        this.getUIContext().getPromptAction().showToast({ message: '请填写有效金额', duration: 1500 });
        return;
      }
      if (this.memberNames.length < 2) {
        this.getUIContext().getPromptAction().showToast({ message: '至少添加两位成员', duration: 1500 });
        return;
      }
      if (this.inputName.trim().length) {
        this.getUIContext().getPromptAction().showToast({ message: '请先加入新成员或清空名字' });
        return;
      }
      if (!this.preview.length || this.difference !== 0) {
        this.getUIContext().getPromptAction().showToast({ message: '请检查分摊金额，合计需等于总额' });
        return;
      }
      const list = await this.readRecords();
      const now = Date.now();
      list.push({ id: now, title, total, payer: this.payer, self: this.self, ledgerId: this.ledgerId,
        members: this.preview, date: now, settled: false });
      await this.saveRecords(list);
      this.showEditor = false;
      await this.loadAll();
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  async removeRecord(record: SplitRecord): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const result = await this.getUIContext().getPromptAction().showDialog({
        title: '删除分账',
        message: '删除「' + record.title + '」？已生成的往来账不会自动删除。',
        buttons: [
          { text: '取消', color: $r('app.color.text_secondary') },
          { text: '删除', color: $r('app.color.expense_red') }
        ]
      });
      if (result.index !== 1) return;
      const list = await this.readRecords();
      await this.saveRecords(list.filter((it: SplitRecord) => it.id !== record.id));
      await this.loadAll();
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  private owesText(record: SplitRecord): string {
    const lines: string[] = [];
    for (const m of record.members) {
      if (m.name === record.payer) continue;
      const owe: number = Math.round((m.share - m.paid) * 100) / 100;
      if (owe > 0) {
        lines.push(m.name + ' 需付给 ' + record.payer + ' ¥' + owe.toFixed(2));
      }
    }
    return lines.length > 0 ? lines.join('\n') : '已结清';
  }

  async createPendingBills(record: SplitRecord, self: string): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prefs = await dataPreferences.getPreferences(context, 'bill_data');
      const ledger = currentLedger(prefs, record.ledgerId);
      const debts = splitDebts(record, self);
      if (!debts.length) {
        this.getUIContext().getPromptAction().showToast({ message: '你没有需要登记的往来款' });
        return;
      }
      let cents = 0;
      for (const debt of debts) cents += Math.round(debt.amount * 100);
      const result = await this.getUIContext().getPromptAction().showDialog({
        title: (self === record.payer ? '待收回 ¥' : '待归还 ¥') + (cents / 100).toFixed(2),
        message: record.title + ' · ' + ledger.name + '\n只登记你的往来款，结算时才变动余额。原始消费需单独记账。',
        buttons: [{ text: '取消', color: $r('app.color.text_secondary') }, { text: '登记往来', color: this.brandMain }]
      });
      if (result.index !== 1) return;
      const count = await postSplit(prefs, record.id, self);
      await this.loadAll();
      this.getUIContext().getPromptAction().showToast({
        message: count > 0 ? '已登记 ' + count + ' 笔往来款' : '已处理，请查看往来账'
      });
    } catch (e) {
      this.getUIContext().getPromptAction().showToast({ message: '登记失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  @Builder
  Scenario(name: string, icon: Resource) {
    Row({ space: 12 }) {
      Stack() {
        SymbolGlyph(icon).fontSize(19).fontColor([this.brandMain])
      }.width(36).height(36).borderRadius(12).backgroundColor(this.brandSignals.tint).accessibilityLevel('no')
      Text(name).fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(15).fontColor([$r('app.color.text_secondary')])
    }.width('100%').constraintSize({ minHeight: 58 }).padding({ left: 16, right: 16 })
      .attributeModifier(PRESS_FEEDBACK).accessibilityGroup(true).accessibilityText('新建' + name + '分账')
      .enabled(!this.busy).onClick(() => { this.openAdd(name); })
  }

  @Builder
  QuickStarts() {
    Column({ space: 10 }) {
      Text('按场景新建').fontSize(16).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary')).margin({ left: 6 })
      Column() {
        this.Scenario('宿舍聚餐', $r('sys.symbol.fork_knife'))
        Divider().strokeWidth(1).color($r('app.color.border_color')).margin({ left: 64, right: 16 })
        this.Scenario('宿舍采购', $r('sys.symbol.cart'))
        Divider().strokeWidth(1).color($r('app.color.border_color')).margin({ left: 64, right: 16 })
        this.Scenario('结伴出游', $r('sys.symbol.airplane'))
      }.width('100%').backgroundColor($r('app.color.card_bg')).borderRadius(22)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  MemberPicker(pickingSelf: boolean) {
    Column() {
      Text(pickingSelf ? '哪位是我' : '谁先垫付').fontSize(15).fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary')).margin({ bottom: 8 })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.memberNames, (name: string) => {
          AppChip({ label: name, selected: (pickingSelf ? this.self : this.payer) === name,
            brandMain: this.brandMain, chipHeight: 36, onTap: () => {
              if (pickingSelf) this.self = name;
              else this.payer = name;
            } }).margin({ right: 6, bottom: 6 })
        }, (name: string) => name)
      }.width('100%')
    }.alignItems(HorizontalAlign.Start).width('100%').margin({ top: 6 })
  }

  @Builder
  EditorSheet() {
    Column() {
      Text('新建分账').fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start).padding({ right: 44 }).constraintSize({ minHeight: 36 }).margin({ bottom: 14 })

      Scroll() {
        Column() {
          Row({ space: 8 }) {
            Text('¥').fontSize(24).fontWeight(FontWeight.Medium).fontColor(this.brandMain)
            TextInput({ text: this.inputTotal, placeholder: '总金额' }).height(58).fontSize(26)
              .backgroundColor(Color.Transparent).type(InputType.NUMBER_DECIMAL).layoutWeight(1)
              .padding(0).accessibilityText('分账总金额，单位元')
              .onChange((val: string) => { this.inputTotal = val; })
          }.width('100%').padding({ left: 16, right: 12 }).backgroundColor($r('app.color.category_btn_bg')).borderRadius(16)
          TextInput({ placeholder: '分账名称，如宿舍聚餐', text: this.inputTitle })
            .height(48).fontSize(16).borderRadius(14).accessibilityText('分账名称')
            .backgroundColor($r('app.color.category_btn_bg')).padding({ left: 16, right: 16 })
            .margin({ top: 12, bottom: 20 })
            .onChange((val: string) => { this.inputTitle = val; })

          Text('参与成员 · ' + this.memberNames.length + ' 人').fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary')).margin({ bottom: 10 })
          Row({ space: 10 }) {
            TextInput({ placeholder: '输入同学的名字', text: this.inputName })
              .height(46).fontSize(15).borderRadius(14).layoutWeight(1)
              .backgroundColor($r('app.color.category_btn_bg'))
              .padding({ left: 16, right: 12 })
              .onChange((val: string) => { this.inputName = val; })
              .onSubmit(() => { this.addMember(); })
            Button('加入')
              .height(46).fontSize(15).padding({ left: 20, right: 20 })
              .backgroundColor(this.brandSignals.tint).fontColor(this.brandMain).borderRadius(14)
              .enabled(this.inputName.trim().length > 0)
              .onClick(() => { this.addMember(); })
          }
          .width('100%')
          .margin({ bottom: 12 })

          if (this.memberNames.length > 0) {
            this.MemberPicker(false)
            if (!this.memberNames.includes('我')) {
              this.MemberPicker(true)
            }
            AppSegment({ items: this.modes, selected: this.equalSplit ? 0 : 1, segmentHeight: 44, itemHeight: 38,
              onSelect: (idx: number) => { this.equalSplit = idx === 0; } }).margin({ top: 14, bottom: 8 })
            ForEach(this.memberNames, (name: string, index: number) => {
              Row({ space: 8 }) {
                Text(name + (name === this.payer ? ' · 垫付' : '')).fontSize(14)
                  .fontColor($r('app.color.text_primary')).layoutWeight(1)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                if (this.equalSplit) {
                  Text(this.preview[index] ? '¥' + this.preview[index].share.toFixed(2) : '—')
                    .fontSize(16).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
                } else {
                  TextInput({ placeholder: '0.00', text: this.customShares[index] }).type(InputType.NUMBER_DECIMAL)
                    .height(44).width(112).fontSize(15).textAlign(TextAlign.End)
                    .accessibilityText(name + '的分摊金额，单位元')
                    .backgroundColor($r('app.color.category_btn_bg')).borderRadius(14)
                    .onChange((value: string) => {
                      const next = this.customShares.slice();
                      next[index] = value;
                      this.customShares = next;
                    })
                }
                Button('移除', { buttonStyle: ButtonStyleMode.TEXTUAL }).fontSize(13).padding(6)
                  .height(44).fontColor($r('app.color.text_secondary')).accessibilityText('移除' + name)
                  .onClick(() => { this.removeMember(name); })
              }.width('100%').constraintSize({ minHeight: 48 })
            }, (name: string, index: number) => index + ':' + name)
            if (!this.equalSplit && amountInCents(this.inputTotal) > 0) {
              Text(!this.preview.length ? '金额最多保留两位小数' : this.difference === 0 ? '分摊金额已对齐' :
                (this.difference > 0 ? '还需分配 ¥' : '超出 ¥') + (Math.abs(this.difference) / 100).toFixed(2))
                .fontSize(14).fontColor(this.difference === 0 ? this.brandMain : $r('app.color.expense_red'))
                .margin({ top: 4, bottom: 8 })
            }
          } else {
            Text('加入自己和同学，至少两人').fontSize(14).fontColor($r('app.color.text_secondary'))
          }
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).width('100%').align(Alignment.Top).scrollBar(BarState.Off).margin({ bottom: 10 })

      Row({ space: 12 }) {
        Button('取消').layoutWeight(1).height(48)
          .backgroundColor($r('app.color.category_btn_bg')).fontColor($r('app.color.text_primary'))
          .onClick(() => { this.showEditor = false; })
        Button(this.busy ? '保存中…' : '保存分账').layoutWeight(2).height(48)
          .backgroundColor(this.brandSignals.deep).fontColor(Color.White)
          .enabled(!this.busy).onClick(() => { this.submitEditor(); })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(20)
    .transition(popIn(40))
  }

  build() {
    NavDestination() {
      Column() {
        CampusHeader({
          title: 'AA 分账', actionLabel: '新建分账', actionEnabled: this.loaded && !this.busy,
          onBack: () => { this.pathStack.pop(); },
          onAction: () => { this.openAdd(); }
        })
        if (this.loaded && this.records.length === 0) {
          Scroll() {
            Column({ space: 20 }) {
              CampusEmptyCard({
                heading: '和同学一起分账',
                hint: '选好谁先垫付，可以按人数平分，也可以分别填写每个人的金额。',
                actionLabel: '新建分账', actionEnabled: !this.busy,
                onAction: () => { this.openAdd(); }
              })
              this.QuickStarts()
            }.width('100%').padding({ bottom: this.navBarVp + 16 })
          }.width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Off)
        } else {
          List({ space: 10 }) {
            Repeat<SplitRecord>(this.records)
              .each((row: RepeatItem<SplitRecord>) => {
                ListItem() {
                  RevealBox({ delayMs: staggerDelay(row.index, 40, 320), enterScale: 0.94, enterOffsetY: 18 }) {
                  Column() {
                    Row() {
                      Column() {
                        Text(row.item.title)
                          .fontSize(16).fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                        Text(row.item.payer + ' 垫付 · ' + row.item.members.length + ' 人')
                          .fontSize(12).fontColor($r('app.color.text_secondary'))
                          .margin({ top: 3 })
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)
                      Text('¥' + row.item.total.toFixed(2))
                        .fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                        .constraintSize({ maxWidth: '55%' }).minFontSize(11).maxFontSize(18).maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .margin({ left: 8 })
                    }
                    .width('100%')

                    Text(this.owesText(row.item))
                      .fontSize(14).lineHeight(22)
                      .fontColor($r('app.color.text_secondary'))
                      .alignSelf(ItemAlign.Start)
                      .margin({ top: 8 })

                    if (!row.item.self && row.item.posted) {
                      Text('旧版已登记为借出，请核对垫付方向').fontSize(13)
                        .fontColor($r('app.color.text_secondary')).alignSelf(ItemAlign.Start).margin({ top: 8 })
                    }
                    if (!row.item.self && !row.item.posted && !row.item.settled) {
                      Text('旧分账 · 选择自己后确认登记').fontSize(13).fontColor(this.brandMain)
                        .alignSelf(ItemAlign.Start).margin({ top: 12, bottom: 6 })
                      Flex({ wrap: FlexWrap.Wrap }) {
                        ForEach(row.item.members, (member: SplitMember) => {
                          AppChip({ label: member.name, selected: false, brandMain: this.brandMain, chipHeight: 36,
                            onTap: () => { this.createPendingBills(row.item, member.name); } }).margin({ right: 6, bottom: 6 })
                        }, (m: SplitMember) => m.name)
                      }.width('100%')
                    }
                    Row() {
                      if (row.item.posted || row.item.settled) {
                        Button('查看往来账', { buttonStyle: ButtonStyleMode.TEXTUAL }).fontSize(14)
                          .height(44).fontColor(this.brandMain)
                          .onClick(() => { this.pathStack.pushPathByName('PendingPage', undefined); })
                      } else if (row.item.self) {
                        Button(row.item.self === row.item.payer ? '登记待收款' : '登记待还款').height(44).fontSize(14)
                          .backgroundColor(this.brandSignals.deep).fontColor(Color.White).enabled(!this.busy)
                          .onClick(() => { this.createPendingBills(row.item, row.item.self || ''); })
                      }
                      Blank()
                      Button('删除', { buttonStyle: ButtonStyleMode.TEXTUAL }).height(44).fontSize(14).fontColor($r('app.color.expense_red'))
                        .onClick(() => { this.removeRecord(row.item); })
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
              }).key((record: SplitRecord) => record.id.toString()).virtualScroll()

            ListItem() { Column().height(this.navBarVp + 8) }
          }.width('100%').edgeEffect(EdgeEffect.Spring)
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }
      }
      .width('100%').height('100%')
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
export function SplitBillPageBuilder(name: string, param: object) {
  if (name === 'SplitBillPage') {
    SplitBillPage()
  }
}
