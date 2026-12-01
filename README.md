# 宿联中枢 · 智能宿舍设备联动规则编排 App

《鸿蒙高级应用开发工程师认证》期末大作业 · 主题三「联动实验室」

面向宿舍场景，用"条件 → 动作"的方式编排设备联动规则，并在应用内用可调的 Mock 环境驱动规则引擎，实时看到命中规则、设备变化、执行顺序与冲突覆盖情况。四类设备、规则与执行记录全部本地持久化，结束进程后重新打开可完整恢复。

## 功能

- **四类设备**：照明灯（开关 / 亮度 0—100）、空调（开关 / 目标温度 16—30℃）、窗帘（开合度 0—100）、新风机（开关 / 风量 1—3 档）
- **环境模拟**：温度 −10—45℃、湿度 0—100%、光照 0—2000lux、人体存在，四项可调，越界自动修正并提示 E006
- **场景预设**：夜间睡眠（22℃ / 45% / 20lux / 有人）、白天自习（26℃ / 55% / 800lux / 有人）两组，一键写入环境并立即联动
- **规则编排**：新增、修改、删除、启停，单条规则支持 1—2 个条件（AND / OR）与 1 个动作，内置 R1—R5 五条示例规则，其中 R3「无人节能」为双条件规则
- **规则引擎**：先逐条判定条件，再展开候选动作，按"优先级降序 → 创建时间降序 → 全局顺序"四层裁决；同设备同属性的落败动作不丢弃，写入日志并标注 `lower_priority` / `later_created`
- **执行日志**：记录时间、当时环境、命中规则、生效动作、被覆盖动作与原因、告警码；超过 200 条自动裁剪最旧记录
- **持久化**：RDB 三表（device / rule / exec_log）+ Preferences 五键（环境草稿、UI 状态等），存储不可用时降级为内存态并显示 E004 横幅

## 开发环境

| 项 | 值 |
|---|---|
| 开发工具 | DevEco Studio 5.0.5（Build 版本号见本机 `Help → About`） |
| SDK / API | HarmonyOS 5.0.0(12)，compileSdkVersion 12 |
| 语言与框架 | ArkTS / ArkUI（Stage 模型） |
| 运行设备 | 模拟器 Phone（API 12 镜像）或 HarmonyOS NEXT 真机 |
| 数据存储 | `@kit.ArkData`：relationalStore、preferences |
| 测试框架 | hypium（`@ohos/hypium`） |
| 构建 | hvigor |

## 目录结构

```
entry/src/main/ets/
├─ pages/       Index.ets（首页：环境模拟 + 设备状态 + 场景预设）
│               RulePage.ets（规则管理）RuleEditPage.ets（规则编辑）LogPage.ets（执行日志）
├─ viewmodel/   SmartDormViewModel.ets（单例，串联引擎与数据层，产出展示模型）
├─ engine/      ConditionEvaluator.ets（条件求值）
│               ConflictResolver.ets（四层冲突裁决）
│               RuleEngine.ets（evaluate 编排、限幅与错误码）
├─ model/       DeviceModel.ets（设备类型/量程/限幅）
│               RuleModel.ets（条件与动作）
│               Environment.ets（环境与合法性校验）
│               ExecutionLog.ets（执行日志与动作记录）
│               SampleData.ets（4 台设备、R1—R5、两组场景）
├─ data/        DbHelper.ets（建库与三表 DDL）
│               DeviceRepository.ets / RuleRepository.ets / LogRepository.ets
│               PrefStore.ets（Preferences 五键）
└─ common/      ErrorCode.ets（E001—E006）

entry/src/main/resources/base/profile/main_pages.json   四个页面路由
entry/src/ohosTest/ets/test/SmartDorm.test.ets           8 条单元测试
docs/                                                    需求说明书、架构图、截图、录屏
```

## 运行方法

1. DevEco Studio 打开工程根目录，等待 Sync 完成（首次会下载 oh_modules）；
2. `File → Project Structure → Signing Configs` 勾选 Automatically generate signature（需登录华为账号），仓库内不含任何签名文件；
3. 选择模拟器或真机，点击 Run；
4. 首次启动自动建表并写入 4 台设备与 R1—R5 五条规则；
5. 首页拖动滑块或点「夜间睡眠 / 白天自习」场景按钮，再点「执行一次联动」；点右上角「日志」查看执行与覆盖记录。

命令行构建：

```bash
hvigorw --mode module -p product=default assembleHap
```

## 测试

```bash
hvigorw --mode module -p module=entry@ohosTest -p product=default test
```

或在 DevEco Studio 中右键 `entry/src/ohosTest/ets/test/SmartDorm.test.ets` 选择 Run。

| 编号 | 类型 | 场景 | 断言要点 |
|---|---|---|---|
| T-01 | 正常 | 光照 80lux、有人 | 命中 R1，灯亮、亮度 60 |
| T-02 | 正常 | 无人/有人 × 光照 500/200 | 双条件 AND 真值表 |
| T-03 | 边界 | 两条同级规则同改空调温度 | 后建生效，reason=later_created |
| T-04 | 边界 | 温度 25.9 / 26 / 26.1 | false / false / true |
| T-05 | 边界 | 亮度 120、温度 10、开合 −5、风量 5 | 限幅 100/16/0/3，E001 ×4 |
| T-06 | 异常 | 规则集为空 | 无命中，状态不变 |
| T-07 | 异常 | 规则引用不存在的设备 | reason=device_missing，E002 |
| T-08 | 数据 | 规则条件/动作 JSON 编解码往返 | 解码后字段、算子、取值一致，空文本解码为空数组 |

## 截图

运行后截图放入 `docs/images/`，文件名如下：

| 页面 | 文件 |
|---|---|
| 首页初始态（四设备关闭，24℃/50%/300lux） | `docs/images/01-index.png` |
| 夜间睡眠场景联动（22℃/45%/20lux，主灯亮度 60，空调 25℃） | `docs/images/02-scene-night.png` |
| 白天自习场景联动（26℃/55%/800lux，命中 1 条 2 个动作） | `docs/images/03-scene-study.png` |
| 规则管理列表（5 条内置规则，含双条件规则） | `docs/images/04-rule-list.png` |
| 新增规则（护眼调光，优先级 4，光照<100 → 主灯亮度 40） | `docs/images/05-rule-edit.png` |
| 冲突裁决生效（命中 3 条、覆盖 1 个，主灯亮度 40） | `docs/images/06-conflict-result.png` |
| 执行日志（含"被覆盖 宿舍主灯 亮度=60（优先级更低）"） | `docs/images/07-conflict-log.png` |
| 单元测试面板（8 条用例全部通过） | `docs/images/08-test-panel.png` |
| 杀进程重启后状态恢复（a 退出前 / b 重开后 / c 日志保留） | `docs/images/09-restore.png` |

## 演示录屏

`docs/demo.mp4`（约 2 分钟：建规则 → 载入场景 → 执行联动 → 制造同级冲突 → 查看日志 → 退出重启恢复）
在线观看地址：见仓库 Releases / 提交说明。

## 文档

- 软件需求说明书：`docs/软件需求说明书.docx`
- 系统架构图：`docs/figures/系统架构图.png`

## 提交记录

| Commit | 说明 |
|---|---|
| `a6b908f` | 初始化工程、README 与需求说明书 |
| `7b3a12c` | 规则引擎与数据模型（P1） |
| `a622faa` | 使用说明归档到 docs |
| `5579786` | 数据持久化层与 8 条自动化测试（P2） |
| `d36f62e` | 首页、规则管理、规则编辑与日志页面（P3） |

## 说明

本项目为独立完成，全部代码、文档与测试由本人（GitHub：zhongyu9）提交，无组员。未接入真实硬件与云服务，设备行为均在应用内模拟。
