import { AppChip } from '../common/AppChip';
import { amountInCents } from '../common/CampusFlows';
import { popIn } from '../common/Motion';

@ComponentV2
export struct IncomingSheet {
  @Param reimbursement: boolean = false;
  @Param editing: boolean = false;
  @Param busy: boolean = false;
  @Param brandMain: string = '';
  @Param accounts: string[] = [];
  @Param initialName: string = '';
  @Param initialAmount: string = '';
  @Param initialSource: string = '';
  @Param initialDate: number = 0;
  @Param initialNote: string = '';
  @Event cancel: () => void = () => {};
  @Event save: (name: string, amount: string, date: number, source: string, note: string) => void = () => {};
  @Local name: string = '';
  @Local money: string = '';
  @Local pickedAt: number = 0;
  @Local accountName: string = '';
  @Local noteText: string = '';

  aboutToAppear(): void {
    this.name = this.initialName;
    this.money = this.initialAmount;
    this.pickedAt = this.initialDate;
    this.accountName = this.accounts.includes(this.initialSource) ? this.initialSource : '';
    this.noteText = this.initialNote;
  }

  private dateLabel(): string {
    if (!this.pickedAt) return '还没确定';
    const day = new Date(this.pickedAt);
    return day.getFullYear() + '年' + (day.getMonth() + 1) + '月' + day.getDate() + '日';
  }

  build() {
    Column({ space: 14 }) {
      Text(this.reimbursement ? '登记报销' : (this.editing ? '编辑预期收入' : '添加预期收入'))
        .fontSize(21).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start).padding({ right: 44 }).constraintSize({ minHeight: 36 })
      Scroll() {
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            Text('¥').fontSize(24).fontWeight(FontWeight.Medium).fontColor(this.brandMain)
            TextInput({ text: this.money, placeholder: '0.00' }).height(58).fontSize(28)
              .backgroundColor(Color.Transparent).type(InputType.NUMBER_DECIMAL).layoutWeight(1)
              .padding(0).accessibilityText('金额，单位元').onChange((value: string) => { this.money = value; })
          }.width('100%').padding({ left: 16, right: 12 }).backgroundColor($r('app.color.category_btn_bg')).borderRadius(16)
          if (this.money.length > 0 && amountInCents(this.money) <= 0) {
            Text('金额需大于零，最多两位小数').fontSize(13).fontColor($r('app.color.expense_red'))
          }
          TextInput({ text: this.name, placeholder: this.reimbursement ? '报销项目，如社团物料' : '收入名称，如家教工资' })
            .height(48).fontSize(16).backgroundColor($r('app.color.category_btn_bg')).borderRadius(14)
            .onChange((value: string) => { this.name = value; })
          Row({ space: 8 }) {
            Text(this.reimbursement ? '垫付日期' : '预计到账').fontSize(15).fontColor($r('app.color.text_primary'))
            Blank()
            Button(this.dateLabel(), { buttonStyle: ButtonStyleMode.TEXTUAL })
              .fontColor(this.brandMain).fontSize(14).height(44).padding(4)
              .onClick(() => {
                this.getUIContext().showDatePickerDialog({
                  selected: this.pickedAt ? new Date(this.pickedAt) : new Date(),
                  onDateAccept: (date: Date) => {
                    this.pickedAt = new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
                  }
                });
              })
            if (this.pickedAt > 0 && !this.reimbursement) {
              Button('清除', { buttonStyle: ButtonStyleMode.TEXTUAL }).height(44).padding(6)
                .fontSize(13).fontColor($r('app.color.text_secondary')).onClick(() => { this.pickedAt = 0; })
            }
          }.width('100%')
          Text('到账账户').fontSize(15).fontWeight(FontWeight.Medium).fontColor($r('app.color.text_primary'))
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.accounts, (account: string) => {
              AppChip({ label: account, selected: this.accountName === account, brandMain: this.brandMain,
                chipHeight: 38, onTap: () => { this.accountName = account; } })
            }, (account: string) => account)
          }.width('100%')
          if (!this.accountName) {
            Text('原账户不可用，请重新选择').fontSize(13).fontColor($r('app.color.expense_red'))
          }
          if (!this.reimbursement) {
            TextInput({ placeholder: '备注（选填）', text: this.noteText }).height(46).fontSize(15)
              .backgroundColor($r('app.color.category_btn_bg')).borderRadius(14)
              .onChange((value: string) => { this.noteText = value; })
          }
          Text(this.reimbursement ? '这里只登记待报销款，垫付支出需单独记账。' : '确认到账后才会增加余额和收入。')
            .fontSize(13).lineHeight(20).fontColor($r('app.color.text_secondary'))
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).width('100%').align(Alignment.Top).scrollBar(BarState.Auto)
      Row({ space: 12 }) {
        Button('取消').height(48).layoutWeight(1).fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.category_btn_bg')).onClick(() => { this.cancel(); })
        Button(this.busy ? '保存中…' : '保存').height(48).layoutWeight(2).backgroundColor(this.brandMain).fontColor(Color.White)
          .enabled(this.name.trim().length > 0 && amountInCents(this.money) > 0 && this.accountName.length > 0)
          .onClick(() => { this.save(this.name.trim(), this.money, this.pickedAt, this.accountName, this.noteText.trim()); })
      }.width('100%')
    }.width('100%').height('100%').padding(20).enabled(!this.busy)
      .transition(popIn(40))
  }
}
