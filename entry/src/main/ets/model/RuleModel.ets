/**
 * 规则数据模型
 * 对应《软件需求说明书》3.2 规则语义与表 6-1 实体 Rule / RuleCondition / RuleAction
 *
 * 放置路径：entry/src/main/ets/model/RuleModel.ets
 */

import { ActionProperty, PropertyLabel } from './DeviceModel';

/** 条件可读取的环境字段（3+1 项：温度、湿度、光照、人体存在） */
export enum ConditionField {
  TEMPERATURE = 'temperature',
  HUMIDITY = 'humidity',
  LUX = 'lux',
  PRESENCE = 'presence'
}

export enum Operator {
  GT = 'gt',
  GTE = 'gte',
  LT = 'lt',
  LTE = 'lte',
  EQ = 'eq',
  NE = 'ne'
}

/** 多条件组合方式：全部满足 / 任一满足 */
export enum LogicMode {
  AND = 'and',
  OR = 'or'
}

export class FieldLabel {
  static label(field: ConditionField): string {
    switch (field) {
      case ConditionField.TEMPERATURE:
        return '温度';
      case ConditionField.HUMIDITY:
        return '湿度';
      case ConditionField.LUX:
        return '光照';
      case ConditionField.PRESENCE:
        return '人体存在';
      default:
        return '未知字段';
    }
  }

  static unit(field: ConditionField): string {
    switch (field) {
      case ConditionField.TEMPERATURE:
        return '℃';
      case ConditionField.HUMIDITY:
        return '%';
      case ConditionField.LUX:
        return 'lux';
      case ConditionField.PRESENCE:
        return '';
      default:
        return '';
    }
  }
}

export class OperatorLabel {
  static label(op: Operator): string {
    switch (op) {
      case Operator.GT:
        return '大于';
      case Operator.GTE:
        return '大于等于';
      case Operator.LT:
        return '小于';
      case Operator.LTE:
        return '小于等于';
      case Operator.EQ:
        return '等于';
      case Operator.NE:
        return '不等于';
      default:
        return '未知比较';
    }
  }
}

/** 单条条件：字段 + 比较符 + 目标值 */
export class RuleCondition {
  field: ConditionField;
  op: Operator;
  /** PRESENCE 用 1 表示有人、0 表示无人 */
  value: number;

  constructor(field: ConditionField, op: Operator, value: number) {
    this.field = field;
    this.op = op;
    this.value = value;
  }

  static temperatureAbove(value: number): RuleCondition {
    return new RuleCondition(ConditionField.TEMPERATURE, Operator.GT, value);
  }

  static luxBelow(value: number): RuleCondition {
    return new RuleCondition(ConditionField.LUX, Operator.LT, value);
  }

  static presence(value: boolean): RuleCondition {
    return new RuleCondition(ConditionField.PRESENCE, Operator.EQ, value ? 1 : 0);
  }

  describe(): string {
    const unit: string = FieldLabel.unit(this.field);
    if (this.field === ConditionField.PRESENCE) {
      return this.value === 1 ? '检测到有人' : '检测到无人';
    }
    return `${FieldLabel.label(this.field)}${OperatorLabel.label(this.op)}${this.value}${unit}`;
  }
}

/** 单条动作：对某设备的某属性写入某值 */
export class RuleAction {
  deviceId: string;
  property: ActionProperty;
  /** POWER 用 1/0；其余为量程值，越界由引擎限幅（E001） */
  value: number;

  constructor(deviceId: string, property: ActionProperty, value: number) {
    this.deviceId = deviceId;
    this.property = property;
    this.value = value;
  }

  static power(deviceId: string, on: boolean): RuleAction {
    return new RuleAction(deviceId, ActionProperty.POWER, on ? 1 : 0);
  }

  static brightness(deviceId: string, value: number): RuleAction {
    return new RuleAction(deviceId, ActionProperty.BRIGHTNESS, value);
  }

  static targetTemp(deviceId: string, value: number): RuleAction {
    return new RuleAction(deviceId, ActionProperty.TARGET_TEMP, value);
  }

  static openness(deviceId: string, value: number): RuleAction {
    return new RuleAction(deviceId, ActionProperty.OPENNESS, value);
  }

  static fanLevel(deviceId: string, value: number): RuleAction {
    return new RuleAction(deviceId, ActionProperty.FAN_LEVEL, value);
  }

  describe(deviceName: string): string {
    if (this.property === ActionProperty.POWER) {
      return `${deviceName}${this.value >= 1 ? '开启' : '关闭'}`;
    }
    return `${deviceName}${PropertyLabel.label(this.property)} → ${this.value}`;
  }

  clone(): RuleAction {
    return new RuleAction(this.deviceId, this.property, this.value);
  }
}

/** 规则实体 */
export class Rule {
  ruleId: string;
  name: string;
  enabled: boolean;
  /** 优先级 1—10，数值越大越优先 */
  priority: number;
  logic: LogicMode;
  conditions: RuleCondition[];
  actions: RuleAction[];
  /** 创建时间戳，用于同优先级时的"后建优先"裁决 */
  createdAt: number;

  constructor(ruleId: string, name: string, priority: number, logic: LogicMode,
              conditions: RuleCondition[], actions: RuleAction[], createdAt: number) {
    this.ruleId = ruleId;
    this.name = name;
    this.enabled = true;
    this.priority = priority;
    this.logic = logic;
    this.conditions = conditions;
    this.actions = actions;
    this.createdAt = createdAt;
  }

  /** 是否含双条件（评分要求至少 1 条双条件规则） */
  hasMultipleConditions(): boolean {
    return this.conditions.length >= 2;
  }

  /** 条件是否为有效集合（空条件规则不参与求值，见 T-06） */
  isValid(): boolean {
    return this.conditions.length > 0 && this.actions.length > 0;
  }

  describeConditions(): string {
    if (this.conditions.length === 0) {
      return '无条件';
    }
    const joiner: string = this.logic === LogicMode.AND ? ' 且 ' : ' 或 ';
    const parts: string[] = [];
    for (let i = 0; i < this.conditions.length; i++) {
      parts.push(this.conditions[i].describe());
    }
    return parts.join(joiner);
  }
}
