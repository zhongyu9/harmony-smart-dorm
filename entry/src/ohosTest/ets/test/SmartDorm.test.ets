/**
 * 8 条自动化测试（T-01—T-08）
 * 放置路径：entry/src/ohosTest/ets/test/SmartDorm.test.ets
 *
 * 运行方式：DevEco Studio 右键本文件 → Run，或命令行 hvigorw --mode module -p product=default
 * -p module=entry@ohosTest test
 * 需要先创建模拟器或连接真机（测试用例运行在设备侧）。
 */

import { describe, it, expect } from '@ohos/hypium';
import { RuleRepository } from '../../../main/ets/data/RuleRepository';
import { RuleEngine } from '../../../main/ets/engine/RuleEngine';
import { ConditionEvaluator } from '../../../main/ets/engine/ConditionEvaluator';
import { Device, DeviceType, ActionProperty, DeviceCapability } from '../../../main/ets/model/DeviceModel';
import { Environment } from '../../../main/ets/model/Environment';
import {
  Rule, RuleCondition, RuleAction, LogicMode, ConditionField, Operator
} from '../../../main/ets/model/RuleModel';
import { SampleData, DeviceIds } from '../../../main/ets/model/SampleData';

function buildEnv(temperature: number, humidity: number, lux: number, presence: boolean): Environment {
  return new Environment(temperature, humidity, lux, presence);
}

function buildDevices(): Device[] {
  return SampleData.devices();
}

export default function smartDormTest() {

  describe('SmartDormRuleEngine', () => {

    // T-01 单条件命中
    it('T01_single_condition_hit', 0, () => {
      const env: Environment = buildEnv(22, 50, 80, true);
      const devices: Device[] = buildDevices();
      const rules: Rule[] = [
        new Rule('r_dark', '天黑开灯', 3, LogicMode.AND,
          [new RuleCondition(ConditionField.LUX, Operator.LT, 100)],
          [RuleAction.power(DeviceIds.LIGHT, true), RuleAction.brightness(DeviceIds.LIGHT, 60)], 1000)
      ];
      const result = RuleEngine.evaluate(env, rules, devices);
      expect(result.matchedRuleIds.length).assertEqual(1);
      expect(result.matchedRuleIds[0]).assertEqual('r_dark');
      const light: Device | undefined = result.devices.find((d: Device) => d.deviceId === DeviceIds.LIGHT);
      expect(light !== undefined).assertTrue();
      if (light !== undefined) {
        expect(light.power).assertTrue();
        expect(light.brightness).assertEqual(60);
      }
    });

    // T-02 双条件 AND：两个条件必须同时满足
    it('T02_double_condition_and', 0, () => {
      const rules: Rule[] = [
        new Rule('r_saving', '无人节能', 8, LogicMode.AND,
          [new RuleCondition(ConditionField.PRESENCE, Operator.EQ, 0),
           new RuleCondition(ConditionField.LUX, Operator.GT, 300)],
          [RuleAction.power(DeviceIds.LIGHT, false)], 1000)
      ];
      // 无人 + 光照 500 → 命中
      const hit: boolean = ConditionEvaluator.evaluateRule(rules[0], buildEnv(25, 50, 500, false));
      // 有人 + 光照 500 → 不命中
      const miss: boolean = ConditionEvaluator.evaluateRule(rules[0], buildEnv(25, 50, 500, true));
      // 无人 + 光照 200 → 不命中
      const miss2: boolean = ConditionEvaluator.evaluateRule(rules[0], buildEnv(25, 50, 200, false));
      expect(hit).assertTrue();
      expect(miss).assertFalse();
      expect(miss2).assertFalse();
    });

    // T-03 同级冲突裁决：同优先级按创建时间后建优先
    it('T03_conflict_same_priority', 0, () => {
      const env: Environment = buildEnv(28, 50, 400, true);
      const devices: Device[] = buildDevices();
      const rules: Rule[] = [
        new Rule('r_early', '先建规则', 5, LogicMode.AND,
          [new RuleCondition(ConditionField.TEMPERATURE, Operator.GT, 20)],
          [RuleAction.targetTemp(DeviceIds.AC, 24)], 1000),
        new Rule('r_late', '后建规则', 5, LogicMode.AND,
          [new RuleCondition(ConditionField.TEMPERATURE, Operator.GT, 20)],
          [RuleAction.targetTemp(DeviceIds.AC, 22)], 2000)
      ];
      const result = RuleEngine.evaluate(env, rules, devices);
      const ac: Device | undefined = result.devices.find((d: Device) => d.deviceId === DeviceIds.AC);
      expect(ac !== undefined).assertTrue();
      if (ac !== undefined) {
        // 后建的 r_late 生效 → 22
        expect(ac.targetTemp).assertEqual(22);
      }
      expect(result.overridden.length).assertEqual(1);
      expect(result.overridden[0].reason).assertEqual('later_created');
    });

    // T-04 阈值等号边界：25.9 / 26 / 26.1 对 GT 26
    it('T04_threshold_boundary', 0, () => {
      const condition: RuleCondition = new RuleCondition(ConditionField.TEMPERATURE, Operator.GT, 26);
      expect(ConditionEvaluator.evaluateCondition(condition, buildEnv(25.9, 50, 300, true))).assertFalse();
      expect(ConditionEvaluator.evaluateCondition(condition, buildEnv(26, 50, 300, true))).assertFalse();
      expect(ConditionEvaluator.evaluateCondition(condition, buildEnv(26.1, 50, 300, true))).assertTrue();
    });

    // T-05 限幅越界：亮度 120→100、温度 10→16、开合度 −5→0、风量 5→3
    it('T05_clamp_out_of_range', 0, () => {
      const env: Environment = buildEnv(25, 50, 400, true);
      const devices: Device[] = buildDevices();
      const rules: Rule[] = [
        new Rule('r_clamp', '越界动作', 6, LogicMode.AND,
          [new RuleCondition(ConditionField.LUX, Operator.GT, 100)],
          [RuleAction.brightness(DeviceIds.LIGHT, 120), RuleAction.targetTemp(DeviceIds.AC, 10),
           RuleAction.openness(DeviceIds.CURTAIN, -5), RuleAction.fanLevel(DeviceIds.FAN, 5)], 1000)
      ];
      const result = RuleEngine.evaluate(env, rules, devices);
      const light: Device | undefined = result.devices.find((d: Device) => d.deviceId === DeviceIds.LIGHT);
      const ac: Device | undefined = result.devices.find((d: Device) => d.deviceId === DeviceIds.AC);
      const curtain: Device | undefined = result.devices.find((d: Device) => d.deviceId === DeviceIds.CURTAIN);
      const fan: Device | undefined = result.devices.find((d: Device) => d.deviceId === DeviceIds.FAN);
      if (light !== undefined) {
        expect(light.brightness).assertEqual(100);
      }
      if (ac !== undefined) {
        expect(ac.targetTemp).assertEqual(16);
      }
      if (curtain !== undefined) {
        expect(curtain.openness).assertEqual(0);
      }
      if (fan !== undefined) {
        expect(fan.fanLevel).assertEqual(3);
      }
      // 四条越界都应有 E001 告警
      let e001Count: number = 0;
      for (let i = 0; i < result.warnings.length; i++) {
        if (result.warnings[i].indexOf('E001') >= 0) {
          e001Count++;
        }
      }
      expect(e001Count).assertEqual(4);
    });

    // T-06 空规则集：不命中、设备状态不变
    it('T06_empty_rule_set', 0, () => {
      const env: Environment = buildEnv(25, 50, 400, true);
      const devices: Device[] = buildDevices();
      const before: Device[] = devices.map((d: Device) => d.clone());
      const result = RuleEngine.evaluate(env, [], devices);
      expect(result.matchedRuleIds.length).assertEqual(0);
      expect(result.applied.length).assertEqual(0);
      for (let i = 0; i < devices.length; i++) {
        expect(devices[i].power).assertEqual(before[i].power);
        expect(devices[i].brightness).assertEqual(before[i].brightness);
        expect(devices[i].targetTemp).assertEqual(before[i].targetTemp);
      }
    });

    // T-07 设备缺失：引用了不存在的设备 → E002，动作不生效
    it('T07_device_missing', 0, () => {
      const env: Environment = buildEnv(25, 50, 400, true);
      const devices: Device[] = buildDevices();
      const rules: Rule[] = [
        new Rule('r_ghost', '缺失设备规则', 4, LogicMode.AND,
          [new RuleCondition(ConditionField.LUX, Operator.GT, 100)],
          [RuleAction.power('ghost_01', true)], 1000)
      ];
      const result = RuleEngine.evaluate(env, rules, devices);
      expect(result.applied.length).assertEqual(0);
      expect(result.overridden.length).assertEqual(1);
      expect(result.overridden[0].reason).assertEqual('device_missing');
      expect(result.warnings[0].indexOf('E002') >= 0).assertTrue();
    });

    // T-08 数据层编解码：多条件与多动作经 JSON 编解码后能原样还原（持久化还原的关键路径）
    it('T08_rule_json_roundtrip', 0, () => {
      const conditions: RuleCondition[] = [
        new RuleCondition(ConditionField.PRESENCE, Operator.EQ, 0),
        new RuleCondition(ConditionField.LUX, Operator.GT, 300)
      ];
      const condText: string = RuleRepository.encodeConditions(conditions);
      const decoded: RuleCondition[] = RuleRepository.decodeConditions(condText);
      expect(decoded.length).assertEqual(2);
      expect(decoded[0].field).assertEqual(ConditionField.PRESENCE);
      expect(decoded[0].op).assertEqual(Operator.EQ);
      expect(decoded[0].value).assertEqual(0);
      expect(decoded[1].field).assertEqual(ConditionField.LUX);
      expect(decoded[1].op).assertEqual(Operator.GT);
      expect(decoded[1].value).assertEqual(300);
      // 条件列为空时解码为空数组，避免规则被判为不完整
      expect(RuleRepository.decodeConditions('').length).assertEqual(0);

      const actions: RuleAction[] = [
        RuleAction.power(DeviceIds.LIGHT, false),
        RuleAction.power(DeviceIds.AC, false)
      ];
      const actText: string = RuleRepository.encodeActions(actions);
      const decodedActions: RuleAction[] = RuleRepository.decodeActions(actText);
      expect(decodedActions.length).assertEqual(2);
      expect(decodedActions[0].deviceId).assertEqual(DeviceIds.LIGHT);
      expect(decodedActions[0].property).assertEqual(ActionProperty.POWER);
      expect(decodedActions[0].value).assertEqual(0);
      expect(decodedActions[1].deviceId).assertEqual(DeviceIds.AC);
      expect(RuleRepository.decodeActions('').length).assertEqual(0);
    });

  });
}
