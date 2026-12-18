import { PRESS_FEEDBACK } from '../common/Motion';

// 与各工具页一致，跨账本展示待办。这里的金额不加入生活费余额。
@Component
export struct CampusInbox {
  @Prop receivable: number = 0;
  @Prop payable: number = 0;
  @Prop expected: number = 0;
  @Prop reimburse: number = 0;
  @Prop wide: boolean = false;
  @Prop visibleMoney: boolean = false;
  @Prop brandMain: string = '';
  open: (route: string) => void = () => {};

  private amount(value: number): string {
    return this.visibleMoney ? '¥' + value.toFixed(2) : '¥••••';
  }

  private hint(route: string): string {
    if (route === 'PendingPage') return this.receivable + this.payable > 0 ? '去结算' : '已结清';
    if (route === 'ExpectedIncomePage') return this.expected > 0 ? this.amount(this.expected) : '记一笔';
    if (route === 'ReimbursePage') return this.reimburse > 0 ? this.amount(this.reimburse) : '登记垫付';
    return '算一算';
  }

  private active(route: string): boolean {
    return (route === 'PendingPage' && this.receivable + this.payable > 0) ||
      (route === 'ExpectedIncomePage' && this.expected > 0) ||
      (route === 'ReimbursePage' && this.reimburse > 0);
  }

  @Builder
  Entry(label: string, icon: Resource, route: string) {
    Column({ space: 5 }) {
      SymbolGlyph(icon).fontSize(21).fontColor([this.brandMain])
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary')).maxLines(1)
      Text(this.hint(route)).fontSize(12).maxLines(1)
        .minFontSize(9).maxFontSize(12).textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(this.active(route) ? this.brandMain : $r('app.color.text_secondary'))
    }
    .layoutWeight(1).padding({ top: 8, bottom: 8, left: 2, right: 2 })
    .attributeModifier(PRESS_FEEDBACK).accessibilityGroup(true)
    .onClick(() => { this.open(route); })
  }

  build() {
    Column({ space: 6 }) {
      Row() {
        Text('校园往来').fontSize(17).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
        Blank()
        if (this.wide && (this.receivable > 0 || this.payable > 0)) {
          Row({ space: 10 }) {
            Text('待收 ' + this.amount(this.receivable)).fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.brandMain)
              .maxLines(1).minFontSize(10).maxFontSize(13).flexShrink(1)
            Divider().vertical(true).height(12).color($r('app.color.border_color'))
            Text('待还 ' + this.amount(this.payable)).fontSize(13).fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary')).maxLines(1).minFontSize(10).maxFontSize(13).flexShrink(1)
            SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(12).fontColor([$r('app.color.text_secondary')])
          }.height(38).borderRadius(19).padding({ left: 14, right: 10 }).constraintSize({ maxWidth: '72%' })
            .backgroundColor($r('app.color.category_btn_bg')).attributeModifier(PRESS_FEEDBACK)
            .accessibilityGroup(true).accessibilityDescription('全部账本的待收待还')
            .onClick(() => { this.open('PendingPage'); })
        } else {
          Text('全部账本').fontSize(12).fontColor($r('app.color.text_secondary'))
        }
      }.width('100%').padding({ left: 8, right: 8 })
      Row() {
        this.Entry('AA 分账', $r('sys.symbol.person_2'), 'SplitBillPage')
        this.Entry('往来账', $r('sys.symbol.arrow_left_arrow_right'), 'PendingPage')
        this.Entry('预期收入', $r('sys.symbol.hourglass'), 'ExpectedIncomePage')
        this.Entry('报销', $r('sys.symbol.doc_zipper'), 'ReimbursePage')
      }.width('100%')
      if (!this.wide && (this.receivable > 0 || this.payable > 0)) {
        Row({ space: 8 }) {
          Text('待收 ' + this.amount(this.receivable)).fontWeight(FontWeight.Medium)
            .fontSize(14).minFontSize(10).maxFontSize(14).maxLines(1).layoutWeight(1).fontColor(this.brandMain)
          Divider().vertical(true).height(14).color($r('app.color.border_color'))
          Text('待还 ' + this.amount(this.payable)).fontWeight(FontWeight.Medium)
            .fontSize(14).minFontSize(10).maxFontSize(14).maxLines(1).layoutWeight(1)
            .fontColor($r('app.color.text_primary'))
          SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([$r('app.color.text_secondary')])
        }.padding({ left: 12, right: 10 }).height(46).width('100%').borderRadius(14)
          .backgroundColor($r('app.color.category_btn_bg')).attributeModifier(PRESS_FEEDBACK)
          .accessibilityGroup(true).onClick(() => { this.open('PendingPage'); })
      }
    }.padding({ top: this.wide ? 10 : 16, bottom: 10, left: 10, right: 10 }).width('100%')
      .backgroundColor($r('app.color.card_bg')).borderRadius(22)
  }
}
