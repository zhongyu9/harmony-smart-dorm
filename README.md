# 宿联中枢 · 智能宿舍设备联动规则编排 App

《鸿蒙高级应用开发工程师认证》期末大作业 · 主题三「联动实验室」

面向宿舍场景，用"条件 → 动作"的方式编排设备联动规则，并在应用内用可调的模拟环境驱动规则引擎，实时看到命中规则、设备变化、执行顺序与冲突覆盖情况。设备、规则与执行记录本地持久化，结束进程后重新打开可完整恢复。

## 功能

- **设备管理**：照明灯（开关 / 亮度）、空调（开关 / 目标温度）、窗帘（开合度）、新风机（开关 / 风量）四类设备
- **环境模拟**：温度、湿度、光照度与人体存在四项可调，改动即触发一次规则求值
- **规则编排**：新增、修改、删除、启停；支持多条件（全部满足 / 任一满足），含双条件规则
- **规则引擎**：按优先级求值、生成动作计划，冲突按"优先级 → 创建时间 → 同属性最后生效"四层裁决，被覆盖指令不丢弃
- **执行日志**：记录触发条件、命中规则、设备变化、执行顺序与被覆盖原因
- **场景预设**：≥2 组环境方案一键载入
- **持久化**：RDB（设备 / 规则 / 日志）+ Preferences（UI 状态 / 环境草稿）

## 开发环境

| 项 | 值 |
|---|---|
| 开发工具 | DevEco Studio 【版本，如 5.0.x】 |
| SDK / API | HarmonyOS 【API 版本，如 12】 |
| 语言与框架 | ArkTS / ArkUI |
| 运行设备 | 模拟器 【设备型号】 / 真机 |
| 数据存储 | @ohos.data.relationalStore、@ohos.data.preferences |
| 测试框架 | hypium |

## 目录结构

```
entry/src/main/ets/
├─ pages/     Index / DevicePage / RuleListPage / RuleEditPage / SimulatePage / LogPage
├─ vm/        AppStore（单一状态源）
├─ engine/    ConditionEvaluator / RuleEngine / ConflictResolver
├─ model/     Device / Rule / Condition / Action / EnvSnapshot / ExecutionLog / ScenePreset
├─ data/      DbHelper / RuleRepository / DeviceRepository / LogRepository / PrefStore
└─ common/    Constants / ClampUtil / Logger
entry/src/ohosTest/ets/test/   单元测试
docs/        需求说明书、架构图、截图
```

## 运行方法

1. 用 DevEco Studio 打开工程根目录，等待依赖同步完成；
2. 在 `File → Project Structure → Signing Configs` 配置自动签名（本仓库不含任何签名文件）；
3. 选择模拟器或真机，点击 Run；
4. 首次启动会写入 4 台默认设备与 5 条示例规则。

命令行构建：

```bash
hvigorw assembleHap --mode module -p product=default
```

## 测试

```bash
hvigorw test
```

或在 DevEco Studio 中右键 `entry/src/ohosTest` 运行。测试覆盖正常、边界、异常三类，详见 `docs/软件需求说明书.docx` 第 9 章。

## 截图

| 页面 | 截图 |
|---|---|
| 总览页 | `docs/images/01-index.png` |
| 规则编辑页 | `docs/images/02-rule-edit.png` |
| 模拟演练与联动 | `docs/images/03-simulate.png` |
| 执行日志（含冲突覆盖） | `docs/images/04-log.png` |
| 重启后恢复 | `docs/images/05-restore.png` |

## 演示录屏

【录屏链接或 docs/demo.mp4】

## 文档

- 软件需求说明书：`docs/软件需求说明书.docx`
- 系统架构图：`docs/figures/系统架构图.png`

## 说明

本项目为独立完成，全部代码、文档与测试由本人提交。未接入真实硬件与云服务，所有设备行为均在应用内模拟。
