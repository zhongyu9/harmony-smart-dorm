/**
 * 数据库帮助类：建库、建表、单例持有 RdbStore
 * 对应《软件需求说明书》表 6-2（RDB 三表）与 6.3 表结构设计
 *
 * 放置路径：entry/src/main/ets/data/DbHelper.ets
 */

import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export class TableNames {
  static readonly DEVICE: string = 'device';
  static readonly RULE: string = 'rule';
  static readonly EXEC_LOG: string = 'exec_log';
}

const SQL_CREATE_DEVICE: string = `CREATE TABLE IF NOT EXISTS device (
  device_id   TEXT PRIMARY KEY,
  type        TEXT NOT NULL,
  name        TEXT NOT NULL,
  enabled     INTEGER NOT NULL DEFAULT 1,
  power       INTEGER NOT NULL DEFAULT 0,
  brightness  INTEGER NOT NULL DEFAULT 0,
  target_temp INTEGER NOT NULL DEFAULT 24,
  openness    INTEGER NOT NULL DEFAULT 0,
  fan_level   INTEGER NOT NULL DEFAULT 1,
  updated_at  INTEGER NOT NULL DEFAULT 0
)`;

const SQL_CREATE_RULE: string = `CREATE TABLE IF NOT EXISTS rule (
  rule_id    TEXT PRIMARY KEY,
  name       TEXT NOT NULL,
  enabled    INTEGER NOT NULL DEFAULT 1,
  priority   INTEGER NOT NULL DEFAULT 1,
  logic      TEXT NOT NULL DEFAULT 'and',
  conditions TEXT NOT NULL,
  actions    TEXT NOT NULL,
  created_at INTEGER NOT NULL DEFAULT 0
)`;

const SQL_CREATE_LOG: string = `CREATE TABLE IF NOT EXISTS exec_log (
  log_id      TEXT PRIMARY KEY,
  ts          INTEGER NOT NULL,
  env_text    TEXT NOT NULL,
  matched_ids TEXT NOT NULL,
  applied     TEXT NOT NULL,
  overridden  TEXT NOT NULL,
  warnings    TEXT NOT NULL
)`;

export class DbHelper {
  static readonly DB_NAME: string = 'smart_dorm.db';

  private static store: relationalStore.RdbStore | undefined = undefined;

  /**
   * 初始化数据库（幂等：重复调用返回同一个 store，见 T-08）
   * 失败时抛错，由调用方降级为内存态（E004）
   */
  static async init(context: common.Context): Promise<relationalStore.RdbStore> {
    const existing: relationalStore.RdbStore | undefined = DbHelper.store;
    if (existing !== undefined) {
      return existing;
    }

    const config: relationalStore.StoreConfig = {
      name: DbHelper.DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1
    };

    const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
    await store.executeSql(SQL_CREATE_DEVICE);
    await store.executeSql(SQL_CREATE_RULE);
    await store.executeSql(SQL_CREATE_LOG);
    DbHelper.store = store;
    return store;
  }

  /** 供上层判断是否需要降级（E004） */
  static isReady(): boolean {
    return DbHelper.store !== undefined;
  }

  static getStore(): relationalStore.RdbStore | undefined {
    return DbHelper.store;
  }

  /** 关闭数据库，供测试与页面销毁时调用 */
  static async close(): Promise<void> {
    const existing: relationalStore.RdbStore | undefined = DbHelper.store;
    if (existing !== undefined) {
      await existing.close();
      DbHelper.store = undefined;
    }
  }
}
