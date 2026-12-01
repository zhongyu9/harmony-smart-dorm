/**
 * 设备仓储：device 表读写
 * 放置路径：entry/src/main/ets/data/DeviceRepository.ets
 */

import { relationalStore } from '@kit.ArkData';
import { Device, DeviceType } from '../model/DeviceModel';
import { TableNames } from './DbHelper';

export class DeviceRepository {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  /** 读取全部设备；表为空返回空数组（首次启动由 SampleData 写入） */
  async loadAll(): Promise<Device[]> {
    const list: Device[] = [];
    const sql: string = 'SELECT device_id, type, name, enabled, power, brightness, target_temp, ' +
      'openness, fan_level FROM device';
    const rs: relationalStore.ResultSet = await this.store.querySql(sql);
    try {
      while (rs.goToNextRow()) {
        const id: string = rs.getString(rs.getColumnIndex('device_id'));
        const typeText: string = rs.getString(rs.getColumnIndex('type'));
        const device: Device = new Device(id, typeText as DeviceType,
          rs.getString(rs.getColumnIndex('name')));
        device.enabled = rs.getLong(rs.getColumnIndex('enabled')) === 1;
        device.power = rs.getLong(rs.getColumnIndex('power')) === 1;
        device.brightness = rs.getLong(rs.getColumnIndex('brightness'));
        device.targetTemp = rs.getLong(rs.getColumnIndex('target_temp'));
        device.openness = rs.getLong(rs.getColumnIndex('openness'));
        device.fanLevel = rs.getLong(rs.getColumnIndex('fan_level'));
        list.push(device);
      }
    } finally {
      rs.close();
    }
    return list;
  }

  /** 整表覆盖写入（事务内先清空再插入，保证与内存快照一致） */
  async replaceAll(devices: Device[]): Promise<void> {
    this.store.beginTransaction();
    try {
      await this.store.executeSql(`DELETE FROM ${TableNames.DEVICE}`);
      for (let i = 0; i < devices.length; i++) {
        await this.store.insert(TableNames.DEVICE, DeviceRepository.toBucket(devices[i]));
      }
      this.store.commit();
    } catch (err) {
      this.store.rollBack();
      throw err as Error;
    }
  }

  /** 单条更新，用于一次求值后只落盘变化的设备 */
  async updateOne(device: Device): Promise<void> {
    const bucket: relationalStore.ValuesBucket = {
      'enabled': device.enabled ? 1 : 0,
      'power': device.power ? 1 : 0,
      'brightness': device.brightness,
      'target_temp': device.targetTemp,
      'openness': device.openness,
      'fan_level': device.fanLevel,
      'name': device.name,
      'type': device.type,
      'updated_at': Date.now()
    };
    const predicates: relationalStore.RdbPredicates =
      new relationalStore.RdbPredicates(TableNames.DEVICE);
    predicates.equalTo('device_id', device.deviceId);
    await this.store.update(bucket, predicates);
  }

  async count(): Promise<number> {
    const rs: relationalStore.ResultSet = await this.store.querySql('SELECT COUNT(*) AS c FROM device');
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

  private static toBucket(device: Device): relationalStore.ValuesBucket {
    const bucket: relationalStore.ValuesBucket = {
      'device_id': device.deviceId,
      'type': device.type,
      'name': device.name,
      'enabled': device.enabled ? 1 : 0,
      'power': device.power ? 1 : 0,
      'brightness': device.brightness,
      'target_temp': device.targetTemp,
      'openness': device.openness,
      'fan_level': device.fanLevel,
      'updated_at': Date.now()
    };
    return bucket;
  }
}
