/**
 * 规则引擎主流程（纯逻辑层，不依赖 UI 与数据库）
 * 对应《软件需求说明书》3.4 六步业务流程、表 7-1 业务接口
 *
 * evaluate() 的输入为环境 + 规则集 + 设备快照，输出为命中规则、生效动作、
 * 被覆盖动作、告警信息与设备新状态。设备对象内部先克隆再写入，
 * 调用方负责把结果持久化到 RDB，因此本类可以完全脱离 Ability 做单元测试。
 *
 * 放置路径：entry/src/main/ets/engine/RuleEngine.ets
 */

import { Device, DeviceCapability, ClampResult, PropertyLabel } from '../model/DeviceModel';
import { Environment } from '../model/Environment';
import { Rule } from '../model/RuleModel';
import { ActionRecord } from '../model/ExecutionLog';
import { CandidateAction, ConflictResolver, OverrideEntry, ResolveResult } from './ConflictResolver';
import { ConditionEvaluator } from './ConditionEvaluator';
import { ErrorCode } from '../common/ErrorCode';

export class RuleEvaluationResult {
  matchedRuleIds: string[];
  matchedRuleNames: string[];
  applied: ActionRecord[];
  overridden: ActionRecord[];
  warnings: string[];
  /** 求值后的设备快照（克隆副本，调用方直接落库） */
  devices: Device[];

  constructor() {
    this.matchedRuleIds = [];
    this.matchedRuleNames = [];
    this.applied = [];
    this.overridden = [];
    this.warnings = [];
    this.devices = [];
  }

  hasConflict(): boolean {
    return this.overridden.length > 0;
  }
}

export class RuleEngine {
  /**
   * 执行一次完整求值
   * @param env 环境数据（内部会就地修正越界字段并记录 E006 告警）
   * @param rules 规则集
   * @param devices 设备快照
   */
  static evaluate(env: Environment, rules: Rule[], devices: Device[]): RuleEvaluationResult {
    const result: RuleEvaluationResult = new RuleEvaluationResult();

    // 第 0 步：环境合法性校验（E006）
    const envWarnings: string[] = env.validateAndFix();
    for (let i = 0; i < envWarnings.length; i++) {
      result.warnings.push(envWarnings[i]);
    }

    // 设备克隆，避免改动调用方持有的对象
    const workingMap: Map<string, Device> = new Map<string, Device>();
    for (let i = 0; i < devices.length; i++) {
      workingMap.set(devices[i].deviceId, devices[i].clone());
    }

    // 第 1—2 步：条件求值，收集候选动作
    const candidates: CandidateAction[] = [];
    for (let i = 0; i < rules.length; i++) {
      const rule: Rule = rules[i];
      if (!rule.enabled) {
        continue;
      }
      if (!rule.isValid()) {
        result.warnings.push(`${ErrorCode.E003} 规则「${rule.name}」缺少条件或动作，已跳过`);
        continue;
      }
      if (!ConditionEvaluator.evaluateRule(rule, env)) {
        continue;
      }
      result.matchedRuleIds.push(rule.ruleId);
      result.matchedRuleNames.push(rule.name);
      for (let j = 0; j < rule.actions.length; j++) {
        candidates.push(new CandidateAction(rule.ruleId, rule.name, rule.priority, rule.createdAt,
          i * 100 + j, rule.actions[j]));
      }
    }

    // 第 3 步：冲突裁决
    const resolved: ResolveResult = ConflictResolver.resolve(candidates);

    // 第 4 步：设备校验 + 限幅 + 写值
    for (let i = 0; i < resolved.applied.length; i++) {
      const candidate: CandidateAction = resolved.applied[i];
      const device: Device | undefined = workingMap.get(candidate.action.deviceId);
      if (device === undefined) {
        result.warnings.push(`${ErrorCode.E002} 规则「${candidate.ruleName}」引用的设备 ${candidate.action.deviceId} 不存在`);
        result.overridden.push(RuleEngine.buildRecord(candidate, candidate.action.deviceId,
          candidate.action.value, false, 'device_missing'));
        continue;
      }
      if (!device.enabled) {
        result.warnings.push(`${ErrorCode.E002} 设备「${device.name}」已停用，动作被跳过`);
        result.overridden.push(RuleEngine.buildRecord(candidate, device.name,
          candidate.action.value, false, 'device_disabled'));
        continue;
      }
      if (!DeviceCapability.supports(device.type, candidate.action.property)) {
        result.warnings.push(`${ErrorCode.E002} 设备「${device.name}」不支持属性 ` +
          `${PropertyLabel.label(candidate.action.property)}，动作被跳过`);
        result.overridden.push(RuleEngine.buildRecord(candidate, device.name,
          candidate.action.value, false, 'property_unsupported'));
        continue;
      }
      const clamped: ClampResult = DeviceCapability.clampFor(device.type, candidate.action.property,
        candidate.action.value);
      if (clamped.clamped) {
        result.warnings.push(`${ErrorCode.E001} ${device.name}.${PropertyLabel.label(candidate.action.property)} ` +
          `原值 ${candidate.action.value} 越界，已限幅为 ${clamped.value}`);
      }
      device.writeProperty(candidate.action.property, clamped.value);
      result.applied.push(RuleEngine.buildRecord(candidate, device.name, clamped.value, true, 'applied'));
    }

    // 第 5 步：被覆盖动作入日志
    for (let i = 0; i < resolved.overridden.length; i++) {
      const entry: OverrideEntry = resolved.overridden[i];
      const deviceName: string = RuleEngine.deviceNameOf(workingMap, entry.candidate.action.deviceId);
      result.overridden.push(RuleEngine.buildRecord(entry.candidate, deviceName,
        entry.candidate.action.value, false, entry.reason));
    }

    result.devices = RuleEngine.snapshot(workingMap);
    return result;
  }

  private static buildRecord(candidate: CandidateAction, deviceName: string, finalValue: number,
                             applied: boolean, reason: string): ActionRecord {
    return new ActionRecord(candidate.action.deviceId, deviceName, candidate.action.property,
      candidate.action.value, finalValue, candidate.ruleId, candidate.ruleName, applied, reason);
  }

  /** 取设备显示名；设备不存在时退回 deviceId，保证日志可读 */
  private static deviceNameOf(map: Map<string, Device>, deviceId: string): string {
    const device: Device | undefined = map.get(deviceId);
    return device === undefined ? deviceId : device.name;
  }

  private static snapshot(map: Map<string, Device>): Device[] {
    const list: Device[] = [];
    map.forEach((value: Device) => {
      list.push(value.clone());
    });
    return list;
  }
}
