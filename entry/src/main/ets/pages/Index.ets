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
  @State sceneName: string = '自定义';

  private vm: SmartDormViewModel = SmartDormViewModel.get();
  private syncing: boolean = false;
  private autoBusy: boolean = false;
  private autoPending: boolean = false;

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

  /** 环境量变化后自动联动：同一时刻只跑一次求值，期间的新改动合并为补跑一次 */
  private async autoEvaluate(): Promise<void> {
    if (this.autoBusy) {
      this.autoPending = true;
      return;
    }
    this.autoBusy = true;
    try {
      do {
        this.autoPending = false;
        this.vm.setEnv(this.temperature, this.humidity, this.lux, this.presence);
        this.message = await this.vm.evaluate();
        this.devices = this.vm.deviceViews();
      } while (this.autoPending);
    } finally {
      this.autoBusy = false;
    }
  }

  /** 载入一组场景预设：写入四项环境后立即执行一次联动 */
  applyScene(name: string, t: number, h: number, l: number, p: boolean): void {
    // 程序改写滑块值时，Slider 会以旧值触发 onChange，此处屏蔽，避免把场景值改回去
    this.syncing = true;
    this.sceneName = name;
    this.temperature = t;
    this.humidity = h;
    this.lux = l;
    this.presence = p;
    this.runEvaluate();
    setTimeout(() => {
      this.syncing = false;
    }, 150);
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
            Row() {
              Text('环境模拟').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
                .layoutWeight(1)
              Text(`场景：${this.sceneName}`).fontSize(12).fontColor('#888888')
            }
            .width('100%')

            // 两组场景预设（作业要求：≥2 组环境场景的模拟演练）
            Row() {
              Button('夜间睡眠')
                .fontSize(12)
                .height(30)
                .backgroundColor('#EEF2FF')
                .fontColor('#3B5BDB')
                .onClick(() => {
                  this.applyScene('夜间睡眠', 22, 45, 20, true);
                })
              Button('白天自习')
                .fontSize(12)
                .height(30)
                .margin({ left: 8 })
                .backgroundColor('#EEF2FF')
                .fontColor('#3B5BDB')
                .onClick(() => {
                  this.applyScene('白天自习', 26, 55, 800, true);
                })
            }
            .width('100%')
            .margin({ top: 8, bottom: 4 })

            Row() {
              Text('温度').fontSize(14).fontColor('#666666').width(72)
              Text(`${this.temperature} ℃`).fontSize(14).fontColor('#1A1A1A').layoutWeight(1)
            }
            .width('100%')
            .margin({ top: 4 })
            Slider({ value: this.temperature, min: -10, max: 45, step: 1 })
              .width('100%')
              .onChange((value: number) => {
                if (this.syncing) {
                  return;
                }
                this.temperature = Math.round(value);
                this.sceneName = '自定义';
                this.autoEvaluate();
              })
            Row() {
              Text('湿度').fontSize(14).fontColor('#666666').width(72)
              Text(`${this.humidity} %`).fontSize(14).fontColor('#1A1A1A').layoutWeight(1)
            }
            .width('100%')
            .margin({ top: 4 })
            Slider({ value: this.humidity, min: 0, max: 100, step: 1 })
              .width('100%')
              .onChange((value: number) => {
                if (this.syncing) {
                  return;
                }
                this.humidity = Math.round(value);
                this.sceneName = '自定义';
                this.autoEvaluate();
              })
            Row() {
              Text('光照').fontSize(14).fontColor('#666666').width(72)
              Text(`${this.lux} lux`).fontSize(14).fontColor('#1A1A1A').layoutWeight(1)
            }
            .width('100%')
            .margin({ top: 4 })
            Slider({ value: this.lux, min: 0, max: 2000, step: 10 })
              .width('100%')
              .onChange((value: number) => {
                if (this.syncing) {
                  return;
                }
                this.lux = Math.round(value);
                this.sceneName = '自定义';
                this.autoEvaluate();
              })
            Row() {
              Text('人体存在').fontSize(14).fontColor('#666666').layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.presence })
                .onChange((isOn: boolean) => {
                  if (this.syncing) {
                    return;
                  }
                  this.presence = isOn;
                  this.sceneName = '自定义';
                  this.autoEvaluate();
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
          Button('立即重算一次')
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
            }, (item: DeviceView) => `${item.id}-${item.power}-${item.stateText}`)
          }
          .width('100%')
          .padding(16)
          .margin({ top: 8 })
          .backgroundColor(Color.White)
          .borderRadius(12)

          Text('提示：拖动滑块或切换人体存在后会自动触发一次联动求值；' +
            '也可点“立即重算一次”手动重算。冲突覆盖的原因可在“日志”页查看。')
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
