/**
 * 视图模型：把 engine + data 串起来，向页面提供纯展示数据
 * 放置路径：entry/src/main/ets/viewmodel/SmartDormViewModel.ets
 *
 * 设计取舍：页面只持有 @State 的简单数组，复杂对象统一在 ViewModel 里转成
 * DeviceView / RuleView / LogView，避免 ArkUI 对 @Observed 对象的依赖。
 */

import { common } from '@kit.AbilityKit';
import { Environment } from '../model/Environment';
import { Device, DeviceType, DeviceTypeUtil, PropertyLabel } from '../model/DeviceModel';
import { Rule } from '../model/RuleModel';
import { ActionRecord, ExecutionLog } from '../model/ExecutionLog';
import { RuleEngine, RuleEvaluationResult } from '../engine/RuleEngine';
import { SampleData } from '../model/SampleData';
import { DbHelper } from '../data/DbHelper';
import { DeviceRepository } from '../data/DeviceRepository';
import { RuleRepository } from '../data/RuleRepository';
import { LogRepository } from '../data/LogRepository';
import { PrefStore, PrefKeys } from '../data/PrefStore';

/** 设备卡片的展示模型 */
export class DeviceView {
  id: string;
  name: string;
  typeLabel: string;
  stateText: string;
  power: boolean;
  enabled: boolean;

  constructor(device: Device) {
    this.id = device.deviceId;
    this.name = device.name;
    this.typeLabel = DeviceTypeUtil.label(device.type);
    this.power = device.power;
    this.enabled = device.enabled;
    if (device.type === DeviceType.LIGHT) {
      this.stateText = device.power ? `亮度 ${device.brightness}` : '关闭';
    } else if (device.type === DeviceType.AIR_CONDITIONER) {
      this.stateText = device.power ? `制冷 ${device.targetTemp}℃` : '关闭';
    } else if (device.type === DeviceType.CURTAIN) {
      this.stateText = `开合 ${device.openness}%`;
    } else {
      this.stateText = device.power ? `风量 ${device.fanLevel} 档` : '关闭';
    }
  }
}

/** 规则列表的展示模型 */
export class RuleView {
  id: string;
  name: string;
  priority: number;
  enabled: boolean;
  conditionText: string;
  actionText: string;

  constructor(rule: Rule) {
    this.id = rule.ruleId;
    this.name = rule.name;
    this.priority = rule.priority;
    this.enabled = rule.enabled;
    this.conditionText = rule.describeConditions();
    const parts: string[] = [];
    for (let i = 0; i < rule.actions.length; i++) {
      parts.push(`${rule.actions[i].deviceId}.${PropertyLabel.label(rule.actions[i].property)}=${rule.actions[i].value}`);
    }
    this.actionText = parts.join('，');
  }
}

/** 日志的展示模型 */
export class LogView {
  id: string;
  timeText: string;
  summary: string;
  matchedText: string;
  appliedText: string;
  overriddenText: string;

  constructor(log: ExecutionLog, nameMap: Map<string, string>) {
    this.id = log.logId;
    this.timeText = log.timeText();
    this.summary = log.summary();
    const names: string[] = [];
    for (let i = 0; i < log.matchedRuleIds.length; i++) {
      const id: string = log.matchedRuleIds[i];
      const name: string | undefined = nameMap.get(id);
      // 规则可能已被删除，此时回退显示 id
      names.push(name === undefined ? id : name);
    }
    this.matchedText = names.length === 0 ? '无' : names.join('、');
    this.appliedText = LogView.describeActions(log.applied);
    this.overriddenText = LogView.describeActions(log.overridden);
  }

  private static describeActions(records: ActionRecord[]): string {
    if (records.length === 0) {
      return '无';
    }
    const parts: string[] = [];
    for (let i = 0; i < records.length; i++) {
      const r: ActionRecord = records[i];
      parts.push(`${r.deviceName} ${PropertyLabel.label(r.property)}=${r.finalValue}` +
        (r.applied ? '' : `（${r.reasonLabel()}）`));
    }
    return parts.join('；');
  }
}

export class SmartDormViewModel {
  private static instance: SmartDormViewModel | undefined = undefined;

  static get(): SmartDormViewModel {
    const existing: SmartDormViewModel | undefined = SmartDormViewModel.instance;
    if (existing !== undefined) {
      return existing;
    }
    const created: SmartDormViewModel = new SmartDormViewModel();
    SmartDormViewModel.instance = created;
    return created;
  }

  env: Environment = Environment.defaultValue();
  devices: Device[] = [];
  rules: Rule[] = [];
  logs: ExecutionLog[] = [];
  degraded: boolean = false;
  lastMessage: string = '尚未执行';

  private deviceRepo: DeviceRepository | undefined = undefined;
  private ruleRepo: RuleRepository | undefined = undefined;
  private logRepo: LogRepository | undefined = undefined;
  private initialized: boolean = false;

  /** 初始化：偏好 → 数据库 → 种子数据 → 读取 */
  async init(context: common.Context): Promise<void> {
    if (this.initialized) {
      return;
    }
    await PrefStore.init(context);
    this.env = await PrefStore.loadEnvDraft();

    try {
      const store = await DbHelper.init(context);
      this.deviceRepo = new DeviceRepository(store);
      this.ruleRepo = new RuleRepository(store);
      this.logRepo = new LogRepository(store);
      this.degraded = false;
    } catch (err) {
      // E004：存储不可用，降级为内存态，页面显示横幅
      this.degraded = true;
      this.deviceRepo = undefined;
      this.ruleRepo = undefined;
      this.logRepo = undefined;
      this.initialized = true;
      await this.seedMemoryOnly();
      return;
    }

    await this.seedIfNeeded();
    await this.reload();
    this.initialized = true;
  }

  /** 首次启动写入 4 台设备与 5 条规则 */
  private async seedIfNeeded(): Promise<void> {
    const seeded: boolean = await PrefStore.getBoolean(PrefKeys.SEEDED, false);
    if (seeded) {
      return;
    }
    const deviceRepo: DeviceRepository | undefined = this.deviceRepo;
    const ruleRepo: RuleRepository | undefined = this.ruleRepo;
    if (deviceRepo !== undefined) {
      await deviceRepo.replaceAll(SampleData.devices());
    }
    if (ruleRepo !== undefined) {
      await ruleRepo.replaceAll(SampleData.rules());
    }
    await PrefStore.putBoolean(PrefKeys.SEEDED, true);
  }

  private async seedMemoryOnly(): Promise<void> {
    this.devices = SampleData.devices();
    this.rules = SampleData.rules();
    this.logs = [];
  }

  async reload(): Promise<void> {
    const deviceRepo: DeviceRepository | undefined = this.deviceRepo;
    const ruleRepo: RuleRepository | undefined = this.ruleRepo;
    const logRepo: LogRepository | undefined = this.logRepo;
    if (deviceRepo === undefined || ruleRepo === undefined || logRepo === undefined) {
      return;
    }
    this.devices = await deviceRepo.loadAll();
    this.rules = await ruleRepo.loadAll();
    this.logs = await logRepo.loadRecent(50);
  }

  /** 页面把滑块值回写进环境对象 */
  setEnv(temperature: number, humidity: number, lux: number, presence: boolean): void {
    this.env.temperature = temperature;
    this.env.humidity = humidity;
    this.env.lux = lux;
    this.env.presence = presence;
  }

  /** 执行一次规则求值，并落盘设备状态与执行日志 */
  async evaluate(): Promise<string> {
    const result: RuleEvaluationResult = RuleEngine.evaluate(this.env, this.rules, this.devices);
    this.devices = result.devices;

    const log: ExecutionLog = ExecutionLog.create(this.env, result.matchedRuleIds,
      result.applied, result.overridden, result.warnings);

    const deviceRepo: DeviceRepository | undefined = this.deviceRepo;
    const logRepo: LogRepository | undefined = this.logRepo;
    if (deviceRepo !== undefined) {
      await deviceRepo.replaceAll(this.devices);
    }
    if (logRepo !== undefined) {
      await logRepo.insert(log);
      this.logs = await logRepo.loadRecent(50);
    } else {
      this.logs.unshift(log);
      if (this.logs.length > 200) {
        this.logs = this.logs.slice(0, 200);
      }
    }

    await PrefStore.saveEnvDraft(this.env);

    let text: string = `命中 ${result.matchedRuleIds.length} 条规则，生效 ${result.applied.length} 个动作`;
    if (result.overridden.length > 0) {
      text += `，覆盖 ${result.overridden.length} 个`;
    }
    if (result.warnings.length > 0) {
      text += `；${result.warnings.length} 条边界提示`;
    }
    this.lastMessage = text;
    return text;
  }

  async toggleRule(ruleId: string, enabled: boolean): Promise<void> {
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].ruleId === ruleId) {
        this.rules[i].enabled = enabled;
        break;
      }
    }
    const ruleRepo: RuleRepository | undefined = this.ruleRepo;
    if (ruleRepo !== undefined) {
      await ruleRepo.replaceAll(this.rules);
    }
  }

  async deleteRule(ruleId: string): Promise<void> {
    const kept: Rule[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].ruleId !== ruleId) {
        kept.push(this.rules[i]);
      }
    }
    this.rules = kept;
    const ruleRepo: RuleRepository | undefined = this.ruleRepo;
    if (ruleRepo !== undefined) {
      await ruleRepo.replaceAll(this.rules);
    }
  }

  /** 新增或替换一条规则 */
  async saveRule(rule: Rule): Promise<void> {
    let replaced: boolean = false;
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].ruleId === rule.ruleId) {
        this.rules[i] = rule;
        replaced = true;
        break;
      }
    }
    if (!replaced) {
      this.rules.push(rule);
    }
    const ruleRepo: RuleRepository | undefined = this.ruleRepo;
    if (ruleRepo !== undefined) {
      await ruleRepo.replaceAll(this.rules);
    }
  }

  deviceViews(): DeviceView[] {
    const list: DeviceView[] = [];
    for (let i = 0; i < this.devices.length; i++) {
      list.push(new DeviceView(this.devices[i]));
    }
    return list;
  }

  ruleViews(): RuleView[] {
    const list: RuleView[] = [];
    for (let i = 0; i < this.rules.length; i++) {
      list.push(new RuleView(this.rules[i]));
    }
    return list;
  }

  logViews(): LogView[] {
    const list: LogView[] = [];
    const nameMap: Map<string, string> = new Map<string, string>();
    for (let i = 0; i < this.rules.length; i++) {
      nameMap.set(this.rules[i].ruleId, this.rules[i].name);
    }
    for (let i = 0; i < this.logs.length; i++) {
      list.push(new LogView(this.logs[i], nameMap));
    }
    return list;
  }

  /** 供规则编辑页使用的设备清单 */
  deviceList(): Device[] {
    return this.devices;
  }

  findRule(ruleId: string): Rule | undefined {
    for (let i = 0; i < this.rules.length; i++) {
      if (this.rules[i].ruleId === ruleId) {
        return this.rules[i];
      }
    }
    return undefined;
  }
}
