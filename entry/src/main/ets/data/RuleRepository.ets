/**
 * 规则仓储：rule 表读写
 * 条件与动作以 JSON 文本存入 TEXT 列，读写时做对象⇄文本转换
 * 放置路径：entry/src/main/ets/data/RuleRepository.ets
 */

import { relationalStore } from '@kit.ArkData';
import { ActionProperty } from '../model/DeviceModel';
import {
  ConditionField, LogicMode, Operator, Rule, RuleAction, RuleCondition
} from '../model/RuleModel';
import { TableNames } from './DbHelper';

/** 持久化用的条件结构（与 RuleCondition 一一对应） */
interface ConditionDto {
  field: string;
  op: string;
  value: number;
}

/** 持久化用的动作结构 */
interface ActionDto {
  deviceId: string;
  property: string;
  value: number;
}

export class RuleRepository {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async loadAll(): Promise<Rule[]> {
    const list: Rule[] = [];
    const sql: string = 'SELECT rule_id, name, enabled, priority, logic, conditions, actions, created_at FROM rule';
    const rs: relationalStore.ResultSet = await this.store.querySql(sql);
    try {
      while (rs.goToNextRow()) {
        const ruleId: string = rs.getString(rs.getColumnIndex('rule_id'));
        const name: string = rs.getString(rs.getColumnIndex('name'));
        const priority: number = rs.getLong(rs.getColumnIndex('priority'));
        const logicText: string = rs.getString(rs.getColumnIndex('logic'));
        const logic: LogicMode = logicText as LogicMode;
        const conditionText: string = rs.getString(rs.getColumnIndex('conditions'));
        const actionText: string = rs.getString(rs.getColumnIndex('actions'));
        const createdAt: number = rs.getLong(rs.getColumnIndex('created_at'));

        const rule: Rule = new Rule(ruleId, name, priority, logic,
          RuleRepository.decodeConditions(conditionText),
          RuleRepository.decodeActions(actionText), createdAt);
        rule.enabled = rs.getLong(rs.getColumnIndex('enabled')) === 1;
        list.push(rule);
      }
    } finally {
      rs.close();
    }
    return list;
  }

  async replaceAll(rules: Rule[]): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql(`DELETE FROM ${TableNames.RULE}`);
      for (let i = 0; i < rules.length; i++) {
        await this.store.insert(TableNames.RULE, RuleRepository.toBucket(rules[i]));
      }
      this.store.commit();
    } catch (err) {
      this.store.rollBack();
      throw err as Error;
    }
  }

  async count(): Promise<number> {
    const rs: relationalStore.ResultSet = await this.store.querySql('SELECT COUNT(*) AS c FROM rule');
    let total: number = 0;
    try {
      if (rs.goToFirstRow()) {
        total = rs.getLong(rs.getColumnIndex('c'));
      }
    } finally {
      rs.close();
    }
    return total;
  }

  /** 条件编码：JSON 数组，字段名与枚举值保持一致 */
  static encodeConditions(conditions: RuleCondition[]): string {
    const dtos: ConditionDto[] = [];
    for (let i = 0; i < conditions.length; i++) {
      const item: ConditionDto = {
        field: conditions[i].field,
        op: conditions[i].op,
        value: conditions[i].value
      };
      dtos.push(item);
    }
    return JSON.stringify(dtos);
  }

  static decodeConditions(text: string): RuleCondition[] {
    if (text.length === 0) {
      return [];
    }
    const dtos: ConditionDto[] = JSON.parse(text) as ConditionDto[];
    const conditions: RuleCondition[] = [];
    for (let i = 0; i < dtos.length; i++) {
      conditions.push(new RuleCondition(dtos[i].field as ConditionField,
        dtos[i].op as Operator, dtos[i].value));
    }
    return conditions;
  }

  static encodeActions(actions: RuleAction[]): string {
    const dtos: ActionDto[] = [];
    for (let i = 0; i < actions.length; i++) {
      const item: ActionDto = {
        deviceId: actions[i].deviceId,
        property: actions[i].property,
        value: actions[i].value
      };
      dtos.push(item);
    }
    return JSON.stringify(dtos);
  }

  static decodeActions(text: string): RuleAction[] {
    if (text.length === 0) {
      return [];
    }
    const dtos: ActionDto[] = JSON.parse(text) as ActionDto[];
    const actions: RuleAction[] = [];
    for (let i = 0; i < dtos.length; i++) {
      actions.push(new RuleAction(dtos[i].deviceId, dtos[i].property as ActionProperty, dtos[i].value));
    }
    return actions;
  }

  private static toBucket(rule: Rule): relationalStore.ValuesBucket {
    const bucket: relationalStore.ValuesBucket = {
      'rule_id': rule.ruleId,
      'name': rule.name,
      'enabled': rule.enabled ? 1 : 0,
      'priority': rule.priority,
      'logic': rule.logic,
      'conditions': RuleRepository.encodeConditions(rule.conditions),
      'actions': RuleRepository.encodeActions(rule.actions),
      'created_at': rule.createdAt
    };
    return bucket;
  }
}
