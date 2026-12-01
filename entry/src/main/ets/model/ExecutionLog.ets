/**
 * 执行记录模型
 * 对应《软件需求说明书》3.3 冲突裁决与表 6-1 实体 ExecutionLog
 *
 * 放置路径：entry/src/main/ets/model/ExecutionLog.ets
 */

import { ActionProperty, PropertyLabel } from './DeviceModel';
import { Environment } from './Environment';

/** 单条动作记录：既可表示已生效，也可表示被覆盖 */
export class ActionRecord {
  deviceId: string;
  deviceName: string;
  property: ActionProperty;
  /** 规则给出的原始值 */
  rawValue: number;
  /** 实际写入值（限幅后） */
  finalValue: number;
  ruleId: string;
  ruleName: string;
  applied: boolean;
  /** 被覆盖原因：lower_priority / later_created，生效时为 applied */
  reason: string;

  constructor(deviceId: string, deviceName: string, property: ActionProperty, rawValue: number,
              finalValue: number, ruleId: string, ruleName: string, applied: boolean, reason: string) {
    this.deviceId = deviceId;
    this.deviceName = deviceName;
    this.property = property;
    this.rawValue = rawValue;
    this.finalValue = finalValue;
    this.ruleId = ruleId;
    this.ruleName = ruleName;
    this.applied = applied;
    this.reason = reason;
  }

  describe(): string {
    const valueText: string = this.property === ActionProperty.POWER
      ? (this.finalValue >= 1 ? '开' : '关')
      : `${this.finalValue}`;
    return `${this.deviceName}.${PropertyLabel.label(this.property)}=${valueText}（规则 ${this.ruleName}）`;
  }

  reasonLabel(): string {
    if (this.reason === 'lower_priority') {
      return '优先级更低';
    }
    if (this.reason === 'later_created') {
      return '同优先级、创建更早';
    }
    if (this.reason === 'applied') {
      return '已生效';
    }
    return this.reason;
  }
}

/** 一次求值产生的完整执行日志 */
export class ExecutionLog {
  logId: string;
  /** 时间戳（毫秒） */
  timestamp: number;
  environment: Environment;
  matchedRuleIds: string[];
  applied: ActionRecord[];
  overridden: ActionRecord[];
  warnings: string[];

  constructor(logId: string, timestamp: number, environment: Environment, matchedRuleIds: string[],
              applied: ActionRecord[], overridden: ActionRecord[], warnings: string[]) {
    this.logId = logId;
    this.timestamp = timestamp;
    this.environment = environment;
    this.matchedRuleIds = matchedRuleIds;
    this.applied = applied;
    this.overridden = overridden;
    this.warnings = warnings;
  }

  static create(environment: Environment, matchedRuleIds: string[], applied: ActionRecord[],
                overridden: ActionRecord[], warnings: string[]): ExecutionLog {
    const logId: string = `log_${Date.now()}_${Math.floor(Math.random() * 1000)}`;
    return new ExecutionLog(logId, Date.now(), Environment.copyOf(environment),
      matchedRuleIds, applied, overridden, warnings);
  }

  /** 供日志列表使用的单行摘要 */
  summary(): string {
    if (this.matchedRuleIds.length === 0) {
      return '无规则命中';
    }
    return `命中 ${this.matchedRuleIds.length} 条规则，生效 ${this.applied.length} 个动作，覆盖 ${this.overridden.length} 个`;
  }

  /** 时间显示用（yyyy-MM-dd HH:mm:ss） */
  timeText(): string {
    const d: Date = new Date(this.timestamp);
    const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
    return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ` +
      `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
  }
}
