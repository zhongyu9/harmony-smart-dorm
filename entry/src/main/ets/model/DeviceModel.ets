/**
 * 设备数据模型
 * 对应《软件需求说明书》2.4 硬性指标（4 类设备）与表 6-1 实体 Device
 *
 * 放置路径：entry/src/main/ets/model/DeviceModel.ets
 */

/** 设备类型（4 类） */
export enum DeviceType {
  LIGHT = 'light',
  AIR_CONDITIONER = 'air_conditioner',
  CURTAIN = 'curtain',
  FRESH_AIR = 'fresh_air'
}

/** 设备可被规则修改的属性 */
export enum ActionProperty {
  POWER = 'power',
  BRIGHTNESS = 'brightness',
  TARGET_TEMP = 'target_temp',
  OPENNESS = 'openness',
  FAN_LEVEL = 'fan_level'
}

export class DeviceTypeUtil {
  static label(type: DeviceType): string {
    switch (type) {
      case DeviceType.LIGHT:
        return '照明灯';
      case DeviceType.AIR_CONDITIONER:
        return '空调';
      case DeviceType.CURTAIN:
        return '窗帘';
      case DeviceType.FRESH_AIR:
        return '新风机';
      default:
        return '未知设备';
    }
  }

  static all(): DeviceType[] {
    return [DeviceType.LIGHT, DeviceType.AIR_CONDITIONER, DeviceType.CURTAIN, DeviceType.FRESH_AIR];
  }
}

export class PropertyLabel {
  static label(property: ActionProperty): string {
    switch (property) {
      case ActionProperty.POWER:
        return '开关';
      case ActionProperty.BRIGHTNESS:
        return '亮度';
      case ActionProperty.TARGET_TEMP:
        return '目标温度';
      case ActionProperty.OPENNESS:
        return '开合度';
      case ActionProperty.FAN_LEVEL:
        return '风量档位';
      default:
        return '未知属性';
    }
  }
}

/** 限幅结果：限幅后的值 + 是否发生了限幅 */
export class ClampResult {
  value: number;
  clamped: boolean;

  constructor(value: number, clamped: boolean) {
    this.value = value;
    this.clamped = clamped;
  }
}

export class DeviceCapability {
  static readonly BRIGHTNESS_MIN: number = 0;
  static readonly BRIGHTNESS_MAX: number = 100;
  static readonly TEMP_MIN: number = 16;
  static readonly TEMP_MAX: number = 30;
  static readonly OPENNESS_MIN: number = 0;
  static readonly OPENNESS_MAX: number = 100;
  static readonly FAN_LEVEL_MIN: number = 1;
  static readonly FAN_LEVEL_MAX: number = 3;

  /** 该类型设备是否支持某属性 */
  static supports(type: DeviceType, property: ActionProperty): boolean {
    switch (type) {
      case DeviceType.LIGHT:
        return property === ActionProperty.POWER || property === ActionProperty.BRIGHTNESS;
      case DeviceType.AIR_CONDITIONER:
        return property === ActionProperty.POWER || property === ActionProperty.TARGET_TEMP;
      case DeviceType.CURTAIN:
        return property === ActionProperty.OPENNESS;
      case DeviceType.FRESH_AIR:
        return property === ActionProperty.POWER || property === ActionProperty.FAN_LEVEL;
      default:
        return false;
    }
  }

  static minOf(type: DeviceType, property: ActionProperty): number {
    switch (property) {
      case ActionProperty.POWER:
        return 0;
      case ActionProperty.BRIGHTNESS:
        return DeviceCapability.BRIGHTNESS_MIN;
      case ActionProperty.TARGET_TEMP:
        return DeviceCapability.TEMP_MIN;
      case ActionProperty.OPENNESS:
        return DeviceCapability.OPENNESS_MIN;
      case ActionProperty.FAN_LEVEL:
        return DeviceCapability.FAN_LEVEL_MIN;
      default:
        return 0;
    }
  }

  static maxOf(type: DeviceType, property: ActionProperty): number {
    switch (property) {
      case ActionProperty.POWER:
        return 1;
      case ActionProperty.BRIGHTNESS:
        return DeviceCapability.BRIGHTNESS_MAX;
      case ActionProperty.TARGET_TEMP:
        return DeviceCapability.TEMP_MAX;
      case ActionProperty.OPENNESS:
        return DeviceCapability.OPENNESS_MAX;
      case ActionProperty.FAN_LEVEL:
        return DeviceCapability.FAN_LEVEL_MAX;
      default:
        return 0;
    }
  }

  /** 按设备类型的属性范围限幅（说明书 B-01 / B-02 边界处理） */
  static clampFor(type: DeviceType, property: ActionProperty, value: number): ClampResult {
    const min: number = DeviceCapability.minOf(type, property);
    const max: number = DeviceCapability.maxOf(type, property);
    if (value < min) {
      return new ClampResult(min, true);
    }
    if (value > max) {
      return new ClampResult(max, true);
    }
    return new ClampResult(value, false);
  }
}

/**
 * 设备实体
 * 统一用数值字段存放状态：POWER 用 1/0 表示开/关，其余属性为各自的量程值
 */
export class Device {
  deviceId: string;
  type: DeviceType;
  name: string;
  /** 是否启用（停用设备不参与执行，见 E002） */
  enabled: boolean;
  power: boolean;
  brightness: number;
  targetTemp: number;
  openness: number;
  fanLevel: number;

  constructor(deviceId: string, type: DeviceType, name: string) {
    this.deviceId = deviceId;
    this.type = type;
    this.name = name;
    this.enabled = true;
    this.power = false;
    this.brightness = 0;
    this.targetTemp = 24;
    this.openness = 0;
    this.fanLevel = 1;
  }

  static createDefault(deviceId: string, type: DeviceType): Device {
    return new Device(deviceId, type, DeviceTypeUtil.label(type));
  }

  supportedProperties(): ActionProperty[] {
    switch (this.type) {
      case DeviceType.LIGHT:
        return [ActionProperty.POWER, ActionProperty.BRIGHTNESS];
      case DeviceType.AIR_CONDITIONER:
        return [ActionProperty.POWER, ActionProperty.TARGET_TEMP];
      case DeviceType.CURTAIN:
        return [ActionProperty.OPENNESS];
      case DeviceType.FRESH_AIR:
        return [ActionProperty.POWER, ActionProperty.FAN_LEVEL];
      default:
        return [];
    }
  }

  /** 读取属性值（POWER 返回 0/1） */
  readProperty(property: ActionProperty): number {
    switch (property) {
      case ActionProperty.POWER:
        return this.power ? 1 : 0;
      case ActionProperty.BRIGHTNESS:
        return this.brightness;
      case ActionProperty.TARGET_TEMP:
        return this.targetTemp;
      case ActionProperty.OPENNESS:
        return this.openness;
      case ActionProperty.FAN_LEVEL:
        return this.fanLevel;
      default:
        return 0;
    }
  }

  /** 写入属性值；调用方需保证 value 已限幅（引擎内部负责限幅） */
  writeProperty(property: ActionProperty, value: number): void {
    if (!DeviceCapability.supports(this.type, property)) {
      return;
    }
    switch (property) {
      case ActionProperty.POWER:
        this.power = value >= 1;
        break;
      case ActionProperty.BRIGHTNESS:
        this.brightness = value;
        break;
      case ActionProperty.TARGET_TEMP:
        this.targetTemp = value;
        break;
      case ActionProperty.OPENNESS:
        this.openness = value;
        break;
      case ActionProperty.FAN_LEVEL:
        this.fanLevel = value;
        break;
      default:
        break;
    }
  }

  clone(): Device {
    const copy: Device = new Device(this.deviceId, this.type, this.name);
    copy.enabled = this.enabled;
    copy.power = this.power;
    copy.brightness = this.brightness;
    copy.targetTemp = this.targetTemp;
    copy.openness = this.openness;
    copy.fanLevel = this.fanLevel;
    return copy;
  }
}
