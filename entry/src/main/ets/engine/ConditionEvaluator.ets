/**
 * 条件求值器（纯函数，不依赖 UI 与数据库，便于单元测试）
 * 对应《软件需求说明书》表 7-1 业务接口与 9.1 测试方案 T-01 / T-02 / T-04
 *
 * 放置路径：entry/src/main/ets/engine/ConditionEvaluator.ets
 */

import { ConditionField, Operator, LogicMode, Rule, RuleCondition } from '../model/RuleModel';
import { Environment } from '../model/Environment';

export class ConditionEvaluator {
  /** 读取环境字段的数值表示；PRESENCE 有人=1、无人=0 */
  static readField(env: Environment, field: ConditionField): number {
    switch (field) {
      case ConditionField.TEMPERATURE:
        return env.temperature;
      case ConditionField.HUMIDITY:
        return env.humidity;
      case ConditionField.LUX:
        return env.lux;
      case ConditionField.PRESENCE:
        return env.presence ? 1 : 0;
      default:
        return 0;
    }
  }

  /** 比较运算；阈值等号情形见 T-04 */
  static compare(actual: number, op: Operator, target: number): boolean {
    switch (op) {
      case Operator.GT:
        return actual > target;
      case Operator.GTE:
        return actual >= target;
      case Operator.LT:
        return actual < target;
      case Operator.LTE:
        return actual <= target;
      case Operator.EQ:
        return actual === target;
      case Operator.NE:
        return actual !== target;
      default:
        return false;
    }
  }

  /** 单条件求值 */
  static evaluateCondition(condition: RuleCondition, env: Environment): boolean {
    const actual: number = ConditionEvaluator.readField(env, condition.field);
    return ConditionEvaluator.compare(actual, condition.op, condition.value);
  }

  /**
   * 整条规则求值
   * - 停止的规则不参与
   * - 条件为空的规则视为无效（T-06）
   * - AND：全部满足；OR：任一满足
   */
  static evaluateRule(rule: Rule, env: Environment): boolean {
    if (!rule.enabled || !rule.isValid()) {
      return false;
    }
    if (rule.logic === LogicMode.OR) {
      for (let i = 0; i < rule.conditions.length; i++) {
        if (ConditionEvaluator.evaluateCondition(rule.conditions[i], env)) {
          return true;
        }
      }
      return false;
    }
    for (let i = 0; i < rule.conditions.length; i++) {
      if (!ConditionEvaluator.evaluateCondition(rule.conditions[i], env)) {
        return false;
      }
    }
    return true;
  }

  /** 返回命中的条件下标集合，供 UI 高亮"哪条条件生效" */
  static matchedConditionIndexes(rule: Rule, env: Environment): number[] {
    const indexes: number[] = [];
    for (let i = 0; i < rule.conditions.length; i++) {
      if (ConditionEvaluator.evaluateCondition(rule.conditions[i], env)) {
        indexes.push(i);
      }
    }
    return indexes;
  }
}
