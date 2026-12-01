/**
 * 执行日志页：展示命中规则、生效动作与被覆盖原因（对应说明书 3.4、表 8-1）
 * 放置路径：entry/src/main/ets/pages/LogPage.ets
 */

import { router } from '@kit.ArkUI';
import { SmartDormViewModel, LogView } from '../viewmodel/SmartDormViewModel';

@Entry
@Component
struct LogPage {
  @State logs: LogView[] = [];

  private vm: SmartDormViewModel = SmartDormViewModel.get();

  aboutToAppear(): void {
    this.refresh();
  }

  refresh(): void {
    this.logs = this.vm.logViews();
  }

  build() {
    Column() {
      Row() {
        Button('返回')
          .fontSize(12)
          .height(32)
          .backgroundColor('#F0F1F3')
          .fontColor('#333333')
          .onClick(() => {
            router.back();
          })
        Text('执行日志').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1A1A1A')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Text(`${this.logs.length} 条`).fontSize(12).fontColor('#888888').width(48)
          .textAlign(TextAlign.End)
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 12, bottom: 12 })

      if (this.logs.length === 0) {
        Column() {
          Text('暂无执行记录').fontSize(14).fontColor('#999999')
          Text('回到首页调整环境或点场景预设，会自动触发一次联动').fontSize(12).fontColor('#BBBBBB')
            .margin({ top: 6 })
        }
        .width('100%')
        .padding(40)
      }

      Scroll() {
        Column() {
          ForEach(this.logs, (item: LogView) => {
            Column() {
              Row() {
                Text(item.timeText).fontSize(12).fontColor('#888888').layoutWeight(1)
                Text(item.summary).fontSize(12).fontColor('#3B5BDB')
              }
              .width('100%')

              Text(`命中规则：${item.matchedText}`).fontSize(13).fontColor('#333333')
                .width('100%').margin({ top: 8 })
              Text(`生效动作：${item.appliedText}`).fontSize(13).fontColor('#333333')
                .width('100%').margin({ top: 4 })
              if (item.overriddenText !== '无') {
                Text(`被覆盖：${item.overriddenText}`).fontSize(13).fontColor('#A15C00')
                  .width('100%').margin({ top: 4 })
              }
            }
            .width('100%')
            .padding(14)
            .margin({ bottom: 10 })
            .backgroundColor(Color.White)
            .borderRadius(12)
          }, (item: LogView) => item.id)
        }
        .padding({ left: 12, right: 12, bottom: 24 })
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
