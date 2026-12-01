/**
 * 冲突裁决器（纯函数）
 * 对应《软件需求说明书》3.3 四层裁决
 *   第 1 层：优先级降序（数值大优先）
 *   第 2 层：同优先级按 createdAt 后建优先
 *   第 3 层：同设备同属性，排序靠前者生效
 *   第 4 层：其余写入 ExecutionLog.overridden，含 reason
 *
 * 放置路径：entry/src/main/ets/engine/ConflictResolver.ets
 */

import { ActionProperty, PropertyLabel } from '../model/DeviceModel';
import { RuleAction } from '../model/RuleModel';

/** 待裁决的候选动作，携带来源规则的裁决依据 */
export class CandidateAction {
  ruleId: string;
  ruleName: string;
  priority: number;
  createdAt: number;
  /** 全局顺序：规则下标 * 100 + 动作下标，用于第 3 层稳定排序 */
  order: number;
  action: RuleAction;

  constructor(ruleId: string, ruleName: string, priority: number, createdAt: number, order: number,
              action: RuleAction) {
    this.ruleId = ruleId;
    this.ruleName = ruleName;
    this.priority = priority;
    this.createdAt = createdAt;
    this.order = order;
    this.action = action;
  }

  key(): string {
    return `${this.action.deviceId}|${this.action.property}`;
  }
}

export class OverrideEntry {
  candidate: CandidateAction;
  /** lower_priority：优先级更低被覆盖；later_created：同优先级但创建更早 */
  reason: string;

  constructor(candidate: CandidateAction, reason: string) {
    this.candidate = candidate;
    this.reason = reason;
  }

  describe(): string {
    return `${this.candidate.ruleName} 对 ${this.candidate.action.deviceId}.${PropertyLabel.label(this.candidate.action.property)} ` +
      `= ${this.candidate.action.value} 被覆盖（${this.reason === 'lower_priority' ? '优先级更低' : '同优先级创建更早'})`;
  }
}

export class ResolveResult {
  applied: CandidateAction[];
  overridden: OverrideEntry[];

  constructor() {
    this.applied = [];
    this.overridden = [];
  }
}

export class ConflictResolver {
  /** 四层裁决主入口 */
  static resolve(candidates: CandidateAction[]): ResolveResult {
    const result: ResolveResult = new ResolveResult();
    if (candidates.length === 0) {
      return result;
    }

    const sorted: CandidateAction[] = candidates.slice();
    sorted.sort((a: CandidateAction, b: CandidateAction): number => {
      if (a.priority !== b.priority) {
        return b.priority - a.priority;
      }
      if (a.createdAt !== b.createdAt) {
        return b.createdAt - a.createdAt;
      }
      return a.order - b.order;
    });

    const winners: Map<string, CandidateAction> = new Map<string, CandidateAction>();
    for (let i = 0; i < sorted.length; i++) {
      const current: CandidateAction = sorted[i];
      const key: string = current.key();
      const winner: CandidateAction | undefined = winners.get(key);
      if (winner === undefined) {
        winners.set(key, current);
        result.applied.push(current);
      } else {
        const reason: string = current.priority === winner.priority ? 'later_created' : 'lower_priority';
        result.overridden.push(new OverrideEntry(current, reason));
      }
    }
    return result;
  }

  /** 判定同一组动作是否属于"同设备同属性"，供测试与 UI 说明使用 */
  static sameTarget(a: CandidateAction, b: CandidateAction): boolean {
    return a.action.deviceId === b.action.deviceId && a.action.property === b.action.property;
  }
}
