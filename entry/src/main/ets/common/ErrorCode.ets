/**
 * 错误码与统一错误对象
 * 对应《软件需求说明书》表 7-3
 *
 * 放置路径：entry/src/main/ets/common/ErrorCode.ets
 */

export enum ErrorCode {
  OK = 'OK',
  /** 参数越界 */
  E001 = 'E001',
  /** 设备不存在或已停用 */
  E002 = 'E002',
  /** 规则数据不完整 */
  E003 = 'E003',
  /** 本地存储不可用 */
  E004 = 'E004',
  /** 日志超量 */
  E005 = 'E005',
  /** 环境字段非法 */
  E006 = 'E006'
}

export class ErrorDesc {
  static describe(code: ErrorCode): string {
    switch (code) {
      case ErrorCode.E001:
        return '参数越界，已按设备量程限幅';
      case ErrorCode.E002:
        return '设备不存在或已停用';
      case ErrorCode.E003:
        return '规则数据不完整（缺少条件或动作）';
      case ErrorCode.E004:
        return '本地存储不可用，已降级为内存态';
      case ErrorCode.E005:
        return '执行日志超出上限，仅保留最近 200 条';
      case ErrorCode.E006:
        return '环境字段非法，已按量程修正';
      default:
        return '正常';
    }
  }
}

/** 业务错误对象，供 UI 层提示使用 */
export class AppError {
  code: ErrorCode;
  message: string;

  constructor(code: ErrorCode, message: string) {
    this.code = code;
    this.message = message;
  }

  display(): string {
    return `[${this.code}] ${this.message}`;
  }
}
