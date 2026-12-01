/**
 * 规则编辑页：新增 / 修改一条规则（最多两个条件、一个动作）
 * 放置路径：entry/src/main/ets/pages/RuleEditPage.ets
 */

import { router } from '@kit.ArkUI';
import { SmartDormViewModel } from '../viewmodel/SmartDormViewModel';
import { Device, DeviceTypeUtil, ActionProperty, PropertyLabel } from '../model/DeviceModel';
import { Rule, RuleCondition, RuleAction, LogicMode, ConditionField, Operator } from '../model/RuleModel';

interface RuleEditParams {
  ruleId: string;
}

const FIELD_VALUES: ConditionField[] = [ConditionField.TEMPERATURE, ConditionField.HUMIDITY,
  ConditionField.LUX, ConditionField.PRESENCE];
const FIELD_LABELS: string[] = ['温度', '湿度', '光照', '人体存在'];
const OP_VALUES: Operator[] = [Operator.GT, Operator.GTE, Operator.LT, Operator.LTE, Operator.EQ];
const OP_LABELS: string[] = ['大于', '大于等于', '小于', '小于等于', '等于'];

@Entry
@Component
struct RuleEditPage {
  @State ruleName: string = '';
  @State priorityText: string = '3';
  @State fieldIndex: number = 0;
  @State opIndex: number = 0;
  @State valueText: string = '0';
  @State useSecond: boolean = false;
  @State fieldIndex2: number = 0;
  @State opIndex2: number = 0;
  @State valueText2: string = '0';
  @State deviceIndex: number = 0;
  @State propertyIndex: number = 0;
  @State actionValueText: string = '1';
  @State tip: string = '';
  @State editing: boolean = false;

  private vm: SmartDormViewModel = SmartDormViewModel.get();
  private originRuleId: string = '';
  private devices: Device[] = [];

  aboutToAppear(): void {
    this.devices = this.vm.deviceList();
    const params: RuleEditParams = router.getParams() as RuleEditParams;
    if (params !== undefined && params.ruleId !== undefined && params.ruleId.length > 0) {
      this.originRuleId = params.ruleId;
      this.editing = true;
      const rule: Rule | undefined = this.vm.findRule(params.ruleId);
      if (rule !== undefined) {
        this.ruleName = rule.name;
        this.priorityText = `${rule.priority}`;
        if (rule.conditions.length > 0) {
          const first: RuleCondition = rule.conditions[0];
          this.fieldIndex = RuleEditPage.fieldIndexOf(first.field);
          this.opIndex = RuleEditPage.opIndexOf(first.op);
          this.valueText = `${first.value}`;
        }
        if (rule.conditions.length > 1) {
          this.useSecond = true;
          const second: RuleCondition = rule.conditions[1];
          this.fieldIndex2 = RuleEditPage.fieldIndexOf(second.field);
          this.opIndex2 = RuleEditPage.opIndexOf(second.op);
          this.valueText2 = `${second.value}`;
        }
        if (rule.actions.length > 0) {
          const action: RuleAction = rule.actions[0];
          this.deviceIndex = this.indexOfDevice(action.deviceId);
          this.propertyIndex = this.indexOfProperty(action.property);
          this.actionValueText = `${action.value}`;
        }
      }
    }
  }

  private static fieldIndexOf(field: ConditionField): number {
    for (let i = 0; i < FIELD_VALUES.length; i++) {
      if (FIELD_VALUES[i] === field) {
        return i;
      }
    }
    return 0;
  }

  private static opIndexOf(op: Operator): number {
    for (let i = 0; i < OP_VALUES.length; i++) {
      if (OP_VALUES[i] === op) {
        return i;
      }
    }
    return 0;
  }

  private indexOfDevice(deviceId: string): number {
    for (let i = 0; i < this.devices.length; i++) {
      if (this.devices[i].deviceId === deviceId) {
        return i;
      }
    }
    return 0;
  }

  private indexOfProperty(property: ActionProperty): number {
    const props: ActionProperty[] = this.currentPropertyOptions();
    for (let i = 0; i < props.length; i++) {
      if (props[i] === property) {
        return i;
      }
    }
    return 0;
  }

  /** 当前选中设备支持的属性列表 */
  private currentPropertyOptions(): ActionProperty[] {
    if (this.deviceIndex < 0 || this.deviceIndex >= this.devices.length) {
      return [ActionProperty.POWER];
    }
    return this.devices[this.deviceIndex].supportedProperties();
  }

  private propertyLabels(): string[] {
    const props: ActionProperty[] = this.currentPropertyOptions();
    const labels: string[] = [];
    for (let i = 0; i < props.length; i++) {
      labels.push(PropertyLabel.label(props[i]));
    }
    return labels;
  }

  private deviceLabels(): string[] {
    const labels: string[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      labels.push(`${this.devices[i].name}（${DeviceTypeUtil.label(this.devices[i].type)}）`);
    }
    return labels;
  }

  private async save(): Promise<void> {
    if (this.ruleName.length === 0) {
      this.tip = '请填写规则名称';
      return;
    }
    const priority: number = Number(this.priorityText);
    if (isNaN(priority) || priority < 1 || priority > 10) {
      this.tip = '优先级需为 1—10 的整数';
      return;
    }
    const value1: number = Number(this.valueText);
    if (isNaN(value1)) {
      this.tip = '条件值必须是数字（人体存在填 1 或 0）';
      return;
    }
    const conditions: RuleCondition[] = [
      new RuleCondition(FIELD_VALUES[this.fieldIndex], OP_VALUES[this.opIndex], value1)
    ];
    if (this.useSecond) {
      const value2: number = Number(this.valueText2);
      if (isNaN(value2)) {
        this.tip = '第二个条件值必须是数字';
        return;
      }
      conditions.push(new RuleCondition(FIELD_VALUES[this.fieldIndex2], OP_VALUES[this.opIndex2], value2));
    }
    const props: ActionProperty[] = this.currentPropertyOptions();
    if (this.propertyIndex < 0 || this.propertyIndex >= props.length) {
      this.tip = '请选择动作属性';
      return;
    }
    const actionValue: number = Number(this.actionValueText);
    if (isNaN(actionValue)) {
      this.tip = '动作值必须是数字（开关填 1 或 0）';
      return;
    }
    if (this.devices.length === 0) {
      this.tip = '设备列表为空';
      return;
    }

    const deviceId: string = this.devices[this.deviceIndex].deviceId;
    const ruleId: string = this.editing && this.originRuleId.length > 0
      ? this.originRuleId
      : `rule_${Date.now()}`;
    const createdAt: number = this.editing ? Date.now() - 1000 : Date.now();

    const rule: Rule = new Rule(ruleId, this.ruleName, priority, LogicMode.AND, conditions,
      [new RuleAction(deviceId, props[this.propertyIndex], actionValue)], createdAt);
    await this.vm.saveRule(rule);
    router.back();
  }

  @Builder
  conditionBlock(index: number, fieldIdx: number, opIdx: number, value: string) {
    Column() {
      Row() {
        Select(this.fieldOptions())
          .selected(fieldIdx)
          .value(FIELD_LABELS[fieldIdx])
          .layoutWeight(1)
          .onSelect((selected: number) => {
            if (index === 0) {
              this.fieldIndex = selected;
            } else {
              this.fieldIndex2 = selected;
            }
          })
        Select(this.opOptions())
          .selected(opIdx)
          .value(OP_LABELS[opIdx])
          .layoutWeight(1)
          .margin({ left: 8 })
          .onSelect((selected: number) => {
            if (index === 0) {
              this.opIndex = selected;
            } else {
              this.opIndex2 = selected;
            }
          })
      }
      .width('100%')

      TextInput({ text: value, placeholder: '人体存在填 1=有人 / 0=无人' })
        .type(InputType.Number)
        .height(38)
        .margin({ top: 8 })
        .onChange((text: string) => {
          if (index === 0) {
            this.valueText = text;
          } else {
            this.valueText2 = text;
          }
        })
    }
    .width('100%')
  }

  private fieldLabels(): string[] {
    return FIELD_LABELS;
  }

  private toOptions(labels: string[]): SelectOption[] {
    const options: SelectOption[] = [];
    for (let i = 0; i < labels.length; i++) {
      const option: SelectOption = { value: labels[i] };
      options.push(option);
    }
    return options;
  }

  private fieldOptions(): SelectOption[] {
    return this.toOptions(FIELD_LABELS);
  }

  private opOptions(): SelectOption[] {
    return this.toOptions(OP_LABELS);
  }

  private deviceOptions(): SelectOption[] {
    return this.toOptions(this.deviceLabels());
  }

  private propertyOptions(): SelectOption[] {
    return this.toOptions(this.propertyLabels());
  }

  build() {
    Column() {
      Row() {
        Button('返回')
          .fontSize(12)
          .height(32)
          .backgroundColor('#F0F1F3')
          .fontColor('#333333')
          .onClick(() => {
            router.back();
          })
        Text(this.editing ? '编辑规则' : '新增规则').fontSize(18).fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A').layoutWeight(1).textAlign(TextAlign.Center)
        Button('保存')
          .fontSize(12)
          .height(32)
          .backgroundColor('#3B5BDB')
          .onClick(() => {
            this.save();
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 12, bottom: 12 })

      Scroll() {
        Column() {
          // 基本信息
          Column() {
            Text('基本信息').fontSize(15).fontWeight(FontWeight.Medium).width('100%')
            TextInput({ text: this.ruleName, placeholder: '规则名称，如 天黑开灯' })
              .height(40).margin({ top: 10 })
              .onChange((text: string) => {
                this.ruleName = text;
              })
            Row() {
              Text('优先级 1—10').fontSize(13).fontColor('#666666').width(100)
              TextInput({ text: this.priorityText })
                .type(InputType.Number).height(38).layoutWeight(1)
                .onChange((text: string) => {
                  this.priorityText = text;
                })
            }
            .width('100%').margin({ top: 10 })
          }
          .width('100%').padding(14).backgroundColor(Color.White).borderRadius(12)

          // 条件
          Column() {
            Text('条件（全部满足才触发）').fontSize(15).fontWeight(FontWeight.Medium).width('100%')
              .margin({ bottom: 10 })
            this.conditionBlock(0, this.fieldIndex, this.opIndex, this.valueText)
            Row() {
              Text('增加第二个条件').fontSize(13).fontColor('#666666').layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.useSecond })
                .onChange((isOn: boolean) => {
                  this.useSecond = isOn;
                })
            }
            .width('100%').margin({ top: 12 })

            if (this.useSecond) {
              Divider().margin({ top: 10, bottom: 10 })
              this.conditionBlock(1, this.fieldIndex2, this.opIndex2, this.valueText2)
            }
          }
          .width('100%').padding(14).margin({ top: 12 })
          .backgroundColor(Color.White).borderRadius(12)

          // 动作
          Column() {
            Text('动作').fontSize(15).fontWeight(FontWeight.Medium).width('100%')
              .margin({ bottom: 10 })
            Select(this.deviceOptions())
              .selected(this.deviceIndex)
              .value(this.deviceLabels().length > 0 ? this.deviceLabels()[this.deviceIndex] : '无设备')
              .width('100%')
              .onSelect((selected: number) => {
                this.deviceIndex = selected;
                this.propertyIndex = 0;
              })
            Select(this.propertyOptions())
              .selected(this.propertyIndex)
              .value(this.propertyLabels().length > 0 ? this.propertyLabels()[this.propertyIndex] : '开关')
              .width('100%')
              .margin({ top: 10 })
              .onSelect((selected: number) => {
                this.propertyIndex = selected;
              })
            TextInput({ text: this.actionValueText, placeholder: '开关填 1/0，其余填量程值' })
              .type(InputType.Number)
              .height(40).margin({ top: 10 })
              .onChange((text: string) => {
                this.actionValueText = text;
              })
            Text('范围：开关 0—1，亮度 0—100，温度 16—30，开合度 0—100，风量 1—3；' +
              '越界会被引擎限幅并记录 E001')
              .fontSize(11).fontColor('#999999').width('100%').margin({ top: 8 })
          }
          .width('100%').padding(14).margin({ top: 12 })
          .backgroundColor(Color.White).borderRadius(12)

          if (this.tip.length > 0) {
            Text(this.tip).fontSize(12).fontColor('#C0392B').width('100%').margin({ top: 10 })
          }

          Button(this.editing ? '保存修改' : '创建规则')
            .width('100%').height(44).margin({ top: 16, bottom: 24 })
            .backgroundColor('#3B5BDB')
            .onClick(() => {
              this.save();
            })
        }
        .padding({ left: 12, right: 12 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F6F8')
  }
}
