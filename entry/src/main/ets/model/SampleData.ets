/**
 * 内置示例数据：4 台设备 + 5 条示例规则（R1—R5）
 * 对应《软件需求说明书》附录 A 规则集，其中 R2 与 R4 为同级冲突演示用例
 *
 * 放置路径：entry/src/main/ets/model/SampleData.ets
 */

import { Device, DeviceType } from './DeviceModel';
import { Rule, RuleCondition, RuleAction, LogicMode, ConditionField, Operator } from './RuleModel';

export class DeviceIds {
  static readonly LIGHT: string = 'light_01';
  static readonly AC: string = 'ac_01';
  static readonly CURTAIN: string = 'curtain_01';
  static readonly FAN: string = 'fan_01';
}

export class SampleData {
  /** 四类设备，初次启动写入 RDB */
  static devices(): Device[] {
    const light: Device = new Device(DeviceIds.LIGHT, DeviceType.LIGHT, '宿舍主灯');
    light.power = false;
    light.brightness = 0;

    const ac: Device = new Device(DeviceIds.AC, DeviceType.AIR_CONDITIONER, '空调');
    ac.power = false;
    ac.targetTemp = 24;

    const curtain: Device = new Device(DeviceIds.CURTAIN, DeviceType.CURTAIN, '窗帘');
    curtain.openness = 0;

    const fan: Device = new Device(DeviceIds.FAN, DeviceType.FRESH_AIR, '新风机');
    fan.power = false;
    fan.fanLevel = 1;

    return [light, ac, curtain, fan];
  }

  /** 5 条内置规则，createdAt 递增以模拟"创建先后" */
  static rules(): Rule[] {
    const base: number = 1700000000000;

    // R1 天黑开灯：光照 < 100 → 开灯、亮度 60，优先级 3
    const r1: Rule = new Rule('rule_r1', '天黑开灯', 3, LogicMode.AND,
      [new RuleCondition(ConditionField.LUX, Operator.LT, 100)],
      [RuleAction.power(DeviceIds.LIGHT, true), RuleAction.brightness(DeviceIds.LIGHT, 60)],
      base + 1);

    // R2 高温制冷：温度 > 26 → 空调 24℃，优先级 5
    const r2: Rule = new Rule('rule_r2', '高温制冷', 5, LogicMode.AND,
      [new RuleCondition(ConditionField.TEMPERATURE, Operator.GT, 26)],
      [RuleAction.power(DeviceIds.AC, true), RuleAction.targetTemp(DeviceIds.AC, 24)],
      base + 2);

    // R3 无人节能：无人 且 光照 > 300 → 关灯、关空调，优先级 8（双条件）
    const r3: Rule = new Rule('rule_r3', '无人节能', 8, LogicMode.AND,
      [new RuleCondition(ConditionField.PRESENCE, Operator.EQ, 0),
       new RuleCondition(ConditionField.LUX, Operator.GT, 300)],
      [RuleAction.power(DeviceIds.LIGHT, false), RuleAction.power(DeviceIds.AC, false)],
      base + 3);

    // R4 低温制热：温度 < 16 → 空调 22℃，优先级 5（与 R2 同级，用于冲突演示）
    const r4: Rule = new Rule('rule_r4', '低温制热', 5, LogicMode.AND,
      [new RuleCondition(ConditionField.TEMPERATURE, Operator.LT, 16)],
      [RuleAction.power(DeviceIds.AC, true), RuleAction.targetTemp(DeviceIds.AC, 22)],
      base + 4);

    // R5 恒温舒适：18—26 ℃ → 空调 25℃，优先级 2
    const r5: Rule = new Rule('rule_r5', '恒温舒适', 2, LogicMode.AND,
      [new RuleCondition(ConditionField.TEMPERATURE, Operator.GTE, 18),
       new RuleCondition(ConditionField.TEMPERATURE, Operator.LTE, 26)],
      [RuleAction.power(DeviceIds.AC, true), RuleAction.targetTemp(DeviceIds.AC, 25)],
      base + 5);

    return [r1, r2, r3, r4, r5];
  }

  /** 两组场景预设：白天自习 / 夜间睡眠 */
  static scenarioNight(): number[] {
    // 温度、湿度、光照、人体存在（1/0）
    return [22, 45, 20, 1];
  }

  static scenarioDayStudy(): number[] {
    return [26, 55, 800, 1];
  }
}
