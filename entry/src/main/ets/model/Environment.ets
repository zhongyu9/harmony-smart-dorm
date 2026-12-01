/**
 * 环境数据模型
 * 对应《软件需求说明书》2.4（3+ 环境数据）与表 6-1 实体 Environment
 *
 * 放置路径：entry/src/main/ets/model/Environment.ets
 */

import { ErrorCode } from '../common/ErrorCode';

export class Environment {
  /** 温度 −10—45 ℃ */
  temperature: number;
  /** 湿度 0—100 % */
  humidity: number;
  /** 光照 0—2000 lux */
  lux: number;
  /** 人体存在 */
  presence: boolean;

  constructor(temperature: number, humidity: number, lux: number, presence: boolean) {
    this.temperature = temperature;
    this.humidity = humidity;
    this.lux = lux;
    this.presence = presence;
  }

  static readonly TEMP_MIN: number = -10;
  static readonly TEMP_MAX: number = 45;
  static readonly HUMIDITY_MIN: number = 0;
  static readonly HUMIDITY_MAX: number = 100;
  static readonly LUX_MIN: number = 0;
  static readonly LUX_MAX: number = 2000;

  static defaultValue(): Environment {
    return new Environment(24, 50, 300, true);
  }

  static copyOf(other: Environment): Environment {
    return new Environment(other.temperature, other.humidity, other.lux, other.presence);
  }

  /** 校验并就地修正越界字段，返回警告信息（E006 环境字段非法） */
  validateAndFix(): string[] {
    const warnings: string[] = [];
    if (this.temperature < Environment.TEMP_MIN || this.temperature > Environment.TEMP_MAX) {
      warnings.push(`${ErrorCode.E006} 温度 ${this.temperature} 超出 −10—45 ℃，已修正`);
      this.temperature = Environment.clampNumber(this.temperature, Environment.TEMP_MIN, Environment.TEMP_MAX);
    }
    if (this.humidity < Environment.HUMIDITY_MIN || this.humidity > Environment.HUMIDITY_MAX) {
      warnings.push(`${ErrorCode.E006} 湿度 ${this.humidity} 超出 0—100 %，已修正`);
      this.humidity = Environment.clampNumber(this.humidity, Environment.HUMIDITY_MIN, Environment.HUMIDITY_MAX);
    }
    if (this.lux < Environment.LUX_MIN || this.lux > Environment.LUX_MAX) {
      warnings.push(`${ErrorCode.E006} 光照 ${this.lux} 超出 0—2000 lux，已修正`);
      this.lux = Environment.clampNumber(this.lux, Environment.LUX_MIN, Environment.LUX_MAX);
    }
    return warnings;
  }

  private static clampNumber(value: number, min: number, max: number): number {
    if (value < min) {
      return min;
    }
    if (value > max) {
      return max;
    }
    return value;
  }

  describe(): string {
    return `温度 ${this.temperature}℃ / 湿度 ${this.humidity}% / 光照 ${this.lux}lux / ${this.presence ? '有人' : '无人'}`;
  }
}
