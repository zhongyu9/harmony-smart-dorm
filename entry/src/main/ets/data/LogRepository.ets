/**
 * 日志仓储：exec_log 表读写与超量裁剪（E005，仅保留最近 200 条）
 * 放置路径：entry/src/main/ets/data/LogRepository.ets
 */

import { relationalStore } from '@kit.ArkData';
import { ActionProperty } from '../model/DeviceModel';
import { Environment } from '../model/Environment';
import { ActionRecord, ExecutionLog } from '../model/ExecutionLog';
import { TableNames } from './DbHelper';

/** 动作记录持久化结构 */
interface RecordDto {
  deviceId: string;
  deviceName: string;
  property: string;
  rawValue: number;
  finalValue: number;
  ruleId: string;
  ruleName: string;
  applied: boolean;
  reason: string;
}

export class LogRepository {
  static readonly MAX_ROWS: number = 200;

  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  /** 写入一条执行日志，并在超过 200 条时裁剪最旧的记录 */
  async insert(log: ExecutionLog): Promise<void> {
    await this.store.insert(TableNames.EXEC_LOG, LogRepository.toBucket(log));
    await this.trim();
  }

  /** 按时间倒序读取最近 N 条 */
  async loadRecent(limit: number): Promise<ExecutionLog[]> {
    const list: ExecutionLog[] = [];
    const sql: string = 'SELECT log_id, ts, env_text, matched_ids, applied, overridden, warnings ' +
      `FROM exec_log ORDER BY ts DESC LIMIT ${limit}`;
    const rs: relationalStore.ResultSet = await this.store.querySql(sql);
    try {
      while (rs.goToNextRow()) {
        const logId: string = rs.getString(rs.getColumnIndex('log_id'));
        const ts: number = rs.getLong(rs.getColumnIndex('ts'));
        const env: Environment = LogRepository.decodeEnv(rs.getString(rs.getColumnIndex('env_text')));
        const matched: string[] = LogRepository.decodeIds(rs.getString(rs.getColumnIndex('matched_ids')));
        const applied: ActionRecord[] = LogRepository.decodeRecords(rs.getString(rs.getColumnIndex('applied')));
        const overridden: ActionRecord[] =
          LogRepository.decodeRecords(rs.getString(rs.getColumnIndex('overridden')));
        const warnings: string[] = LogRepository.decodeWarnings(rs.getString(rs.getColumnIndex('warnings')));
        list.push(new ExecutionLog(logId, ts, env, matched, applied, overridden, warnings));
      }
    } finally {
      rs.close();
    }
    return list;
  }

  /** 超过上限时删除最旧记录（E005） */
  async trim(): Promise<void> {
    const total: number = await this.count();
    if (total <= LogRepository.MAX_ROWS) {
      return;
    }
    const overflow: number = total - LogRepository.MAX_ROWS;
    await this.store.executeSql(
      `DELETE FROM exec_log WHERE log_id IN (SELECT log_id FROM exec_log ORDER BY ts ASC LIMIT ${overflow})`);
  }

  async count(): Promise<number> {
    const rs: relationalStore.ResultSet = await this.store.querySql('SELECT COUNT(*) AS c FROM exec_log');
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

  async clear(): Promise<void> {
    await this.store.executeSql(`DELETE FROM ${TableNames.EXEC_LOG}`);
  }

  private static toBucket(log: ExecutionLog): relationalStore.ValuesBucket {
    const bucket: relationalStore.ValuesBucket = {
      'log_id': log.logId,
      'ts': log.timestamp,
      'env_text': LogRepository.encodeEnv(log.environment),
      'matched_ids': log.matchedRuleIds.join(','),
      'applied': LogRepository.encodeRecords(log.applied),
      'overridden': LogRepository.encodeRecords(log.overridden),
      'warnings': log.warnings.join('|')
    };
    return bucket;
  }

  private static encodeEnv(env: Environment): string {
    return `${env.temperature}|${env.humidity}|${env.lux}|${env.presence ? 1 : 0}`;
  }

  private static decodeEnv(text: string): Environment {
    const parts: string[] = text.split('|');
    if (parts.length < 4) {
      return Environment.defaultValue();
    }
    return new Environment(Number(parts[0]), Number(parts[1]), Number(parts[2]), parts[3] === '1');
  }

  private static decodeIds(text: string): string[] {
    if (text.length === 0) {
      return [];
    }
    return text.split(',');
  }

  private static decodeWarnings(text: string): string[] {
    if (text.length === 0) {
      return [];
    }
    return text.split('|');
  }

  private static encodeRecords(records: ActionRecord[]): string {
    const dtos: RecordDto[] = [];
    for (let i = 0; i < records.length; i++) {
      const item: RecordDto = {
        deviceId: records[i].deviceId,
        deviceName: records[i].deviceName,
        property: records[i].property,
        rawValue: records[i].rawValue,
        finalValue: records[i].finalValue,
        ruleId: records[i].ruleId,
        ruleName: records[i].ruleName,
        applied: records[i].applied,
        reason: records[i].reason
      };
      dtos.push(item);
    }
    return JSON.stringify(dtos);
  }

  private static decodeRecords(text: string): ActionRecord[] {
    if (text.length === 0) {
      return [];
    }
    const dtos: RecordDto[] = JSON.parse(text) as RecordDto[];
    const records: ActionRecord[] = [];
    for (let i = 0; i < dtos.length; i++) {
      records.push(new ActionRecord(dtos[i].deviceId, dtos[i].deviceName,
        dtos[i].property as ActionProperty, dtos[i].rawValue, dtos[i].finalValue,
        dtos[i].ruleId, dtos[i].ruleName, dtos[i].applied, dtos[i].reason));
    }
    return records;
  }
}
