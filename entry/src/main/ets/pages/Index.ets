/**
 * 首页：环境模拟 + 设备状态 + 一键执行
 * 放置路径：entry/src/main/ets/pages/Index.ets（覆盖模板文件）
 */

import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { SmartDormViewModel, DeviceView } from '../viewmodel/SmartDormViewModel';

@Entry
@Component
struct Index {
  @State temperature: number = 24;
  @State humidity: number = 50;
  @State lux: number = 300;
  @State presence: boolean = true;
  @State devices: DeviceView[] = [];
  @State message: string = '尚未执行';
  @State degraded: boolean = false;
  @State ready: boolean = false;

  private vm: SmartDormViewModel = SmartDormViewModel.get();

  aboutToAppear(): void {
    this.prepare();
  }

  async prepare(): Promise<void> {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    await this.vm.init(context);
    const env = this.vm.env;
    this.temperature = env.temperature;
    this.humidity = env.humidity;
    this.lux = env.lux;
    this.presence = env.presence;
    this.degraded = this.vm.degraded;
    this.devices = this.vm.deviceViews();
    this.ready = true;
  }

  async runEvaluate(): Promise<void> {
    this.vm.setEnv(this.temperature, this.humidity, this.lux, this.presence);
    this.message = await this.vm.evaluate();
    this.devices = this.vm.deviceViews();
  }

  @Builder
  envRow(title: string, valueText: string) {
    Row() {
      Text(title).fontSize(14).fontColor('#666666').width(72)
      Text(valueText).fontSize(14).fontColor('#1A1A1A').layoutWeight(1)
    }
    .width('100%')
    .margin({ top: 4 })
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Column() {
          Text('宿联中枢').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#1A1A1A')
          Text('SmartDorm Link · 智能宿舍设备联动').fontSize(12).fontColor('#888888').margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('规则')
          .fontSize(12)
          .height(32)
          .backgroundColor('#EEF2FF')
          .fontColor('#3B5BDB')
          .onClick(() => {
            router.pushUrl({ url: 'pages/RulePage' });
          })
        Button('日志')
          .fontSize(12)
          .height(32)
          .margin({ left: 8 })
          .backgroundColor('#EEF2FF')
          .fontColor('#3B5BDB')
          .onClick(() => {
            router.pushUrl({ url: 'pages/LogPage' });
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      if (this.degraded) {
        Row() {
          Text('E004 本地存储不可用，当前为内存态，重启后数据将丢失')
            .fontSize(12)
            .fontColor('#A15C00')
        }
        .width('100%')
        .padding(8)
        .backgroundColor('#FFF4E5')
      }

      Scroll() {
        Column() {

          // 环境卡片
          Column() {
            Text('环境模拟').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
              .width('100%')
            this.envRow('温度', `${this.temperature} ℃`)
            Slider({ value: this.temperature, min: -10, max: 45, step: 1 })
              .width('100%')
              .onChange((value: number) => {
                this.temperature = Math.round(value);
              })
            this.envRow('湿度', `${this.humidity} %`)
            Slider({ value: this.humidity, min: 0, max: 100, step: 1 })
              .width('100%')
              .onChange((value: number) => {
                this.humidity = Math.round(value);
              })
            this.envRow('光照', `${this.lux} lux`)
            Slider({ value: this.lux, min: 0, max: 2000, step: 10 })
              .width('100%')
              .onChange((value: number) => {
                this.lux = Math.round(value);
              })
            Row() {
              Text('人体存在').fontSize(14).fontColor('#666666').layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.presence })
                .onChange((isOn: boolean) => {
                  this.presence = isOn;
                })
            }
            .width('100%')
            .margin({ top: 8 })
          }
          .width('100%')
          .padding(16)
          .backgroundColor(Color.White)
          .borderRadius(12)

          // 执行按钮
          Button('执行一次联动')
            .width('100%')
            .height(44)
            .margin({ top: 12 })
            .backgroundColor('#3B5BDB')
            .onClick(() => {
              this.runEvaluate();
            })

          Text(this.message)
            .fontSize(13)
            .fontColor('#555555')
            .width('100%')
            .margin({ top: 10, bottom: 6 })

          // 设备列表
          Column() {
            Text('设备状态').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
              .width('100%')
              .margin({ bottom: 8 })

            ForEach(this.devices, (item: DeviceView) => {
              Row() {
                Column() {
                  Text(item.name).fontSize(15).fontColor('#1A1A1A')
                  Text(item.typeLabel).fontSize(12).fontColor('#999999').margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(item.stateText)
                  .fontSize(13)
                  .fontColor(item.power ? '#3B5BDB' : '#999999')
              }
              .width('100%')
              .padding({ top: 10, bottom: 10 })
              .border({ width: { bottom: 1 }, color: '#F0F0F0' })
            }, (item: DeviceView) => item.id)
          }
          .width('100%')
          .padding(16)
          .margin({ top: 8 })
          .backgroundColor(Color.White)
          .borderRadius(12)

          Text('提示：拖动上方滑块改变环境后点“执行一次联动”，规则引擎会即时求值，' +
            '冲突覆盖可在“日志”页查看原因。')
            .fontSize(12)
            .fontColor('#999999')
            .width('100%')
            .margin({ top: 12, bottom: 24 })
        }
        .padding({ left: 16, right: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F6F8')
  }
}
