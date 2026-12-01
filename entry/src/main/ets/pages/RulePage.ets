/**
 * 规则管理页：列表、启停、删除、进入编辑
 * 放置路径：entry/src/main/ets/pages/RulePage.ets
 */

import { router } from '@kit.ArkUI';
import { SmartDormViewModel, RuleView } from '../viewmodel/SmartDormViewModel';

@Entry
@Component
struct RulePage {
  @State rules: RuleView[] = [];

  private vm: SmartDormViewModel = SmartDormViewModel.get();

  aboutToAppear(): void {
    this.refresh();
  }

  refresh(): void {
    const views: RuleView[] = this.vm.ruleViews();
    // 动作文案里的内部标识（light_01 等）换成中文设备名，便于演示与评阅
    for (let i = 0; i < views.length; i++) {
      let text: string = views[i].actionText;
      for (let j = 0; j < this.vm.devices.length; j++) {
        // split/join 才能替换同一设备的多处动作（String.replace 只换第一处）
        text = text.split(`${this.vm.devices[j].deviceId}.`).join(`${this.vm.devices[j].name} `);
      }
      views[i].actionText = text;
    }
    this.rules = views;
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
        Text('规则管理').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#1A1A1A')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Button('新增')
          .fontSize(12)
          .height(32)
          .backgroundColor('#3B5BDB')
          .onClick(() => {
            router.pushUrl({ url: 'pages/RuleEditPage', params: { ruleId: '' } });
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 12, bottom: 12 })

      Scroll() {
        Column() {
          ForEach(this.rules, (item: RuleView) => {
            Column() {
              Row() {
                Text(item.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
                  .layoutWeight(1)
                Text(`优先级 ${item.priority}`).fontSize(12).fontColor('#888888')
                Toggle({ type: ToggleType.Switch, isOn: item.enabled })
                  .margin({ left: 8 })
                  .onChange((isOn: boolean) => {
                    this.vm.toggleRule(item.id, isOn).then(() => {
                      this.refresh();
                    });
                  })
              }
              .width('100%')

              Text(`条件：${item.conditionText}`).fontSize(13).fontColor('#555555')
                .width('100%').margin({ top: 6 })
              Text(`动作：${item.actionText}`).fontSize(13).fontColor('#555555')
                .width('100%').margin({ top: 4 })

              Row() {
                Button('编辑')
                  .fontSize(12)
                  .height(30)
                  .backgroundColor('#EEF2FF')
                  .fontColor('#3B5BDB')
                  .onClick(() => {
                    router.pushUrl({ url: 'pages/RuleEditPage', params: { ruleId: item.id } });
                  })
                Button('删除')
                  .fontSize(12)
                  .height(30)
                  .margin({ left: 8 })
                  .backgroundColor('#FDECEC')
                  .fontColor('#C0392B')
                  .onClick(() => {
                    this.vm.deleteRule(item.id).then(() => {
                      this.refresh();
                    });
                  })
              }
              .width('100%')
              .justifyContent(FlexAlign.End)
              .margin({ top: 10 })
            }
            .width('100%')
            .padding(14)
            .margin({ bottom: 10 })
            .backgroundColor(Color.White)
            .borderRadius(12)
          }, (item: RuleView) => `${item.id}_${item.enabled}_${item.priority}_${item.name}_${item.actionText}`)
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
