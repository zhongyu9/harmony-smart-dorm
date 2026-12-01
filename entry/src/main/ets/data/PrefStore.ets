/**
 * 轻量偏好存储：Preferences 五键（UI 状态与环境草稿）
 * 对应《软件需求说明书》表 6-3
 * 放置路径：entry/src/main/ets/data/PrefStore.ets
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Environment } from '../model/Environment';

export class PrefKeys {
  /** 上次所在页面 */
  static readonly LAST_PAGE: string = 'ui_last_page';
  /** 环境滑块草稿（温度/湿度/光照/有人） */
  static readonly ENV_DRAFT: string = 'env_draft';
  /** 规则列表筛选模式 */
  static readonly RULE_FILTER: string = 'rule_filter';
  /** 是否显示被覆盖动作 */
  static readonly SHOW_OVERRIDDEN: string = 'show_overridden';
  /** 首次启动标记（决定是否写入种子数据） */
  static readonly SEEDED: string = 'seeded';
}

export class PrefStore {
  private static readonly STORE_NAME: string = 'smart_dorm_pref';
  private static pref: preferences.Preferences | undefined = undefined;

  /** 失败不抛错，调用方按 E004 降级（偏好丢失不影响主流程） */
  static async init(context: common.Context): Promise<void> {
    if (PrefStore.pref !== undefined) {
      return;
    }
    const options: preferences.Options = { name: PrefStore.STORE_NAME };
    PrefStore.pref = await preferences.getPreferences(context, options);
  }

  static isReady(): boolean {
    return PrefStore.pref !== undefined;
  }

  static async putString(key: string, value: string): Promise<void> {
    const pref: preferences.Preferences | undefined = PrefStore.pref;
    if (pref === undefined) {
      return;
    }
    await pref.put(key, value);
    await pref.flush();
  }

  static async getString(key: string, defValue: string): Promise<string> {
    const pref: preferences.Preferences | undefined = PrefStore.pref;
    if (pref === undefined) {
      return defValue;
    }
    const value: preferences.ValueType = await pref.get(key, defValue);
    return value as string;
  }

  static async putBoolean(key: string, value: boolean): Promise<void> {
    const pref: preferences.Preferences | undefined = PrefStore.pref;
    if (pref === undefined) {
      return;
    }
    await pref.put(key, value);
    await pref.flush();
  }

  static async getBoolean(key: string, defValue: boolean): Promise<boolean> {
    const pref: preferences.Preferences | undefined = PrefStore.pref;
    if (pref === undefined) {
      return defValue;
    }
    const value: preferences.ValueType = await pref.get(key, defValue);
    return value as boolean;
  }

  /** 环境草稿：序列化为 "温度|湿度|光照|是否有人" */
  static async saveEnvDraft(env: Environment): Promise<void> {
    const text: string = `${env.temperature}|${env.humidity}|${env.lux}|${env.presence ? 1 : 0}`;
    await PrefStore.putString(PrefKeys.ENV_DRAFT, text);
  }

  static async loadEnvDraft(): Promise<Environment> {
    const text: string = await PrefStore.getString(PrefKeys.ENV_DRAFT, '');
    if (text.length === 0) {
      return Environment.defaultValue();
    }
    const parts: string[] = text.split('|');
    if (parts.length < 4) {
      return Environment.defaultValue();
    }
    return new Environment(Number(parts[0]), Number(parts[1]), Number(parts[2]), parts[3] === '1');
  }
}
