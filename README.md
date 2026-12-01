# 宿联中枢 SmartDorm Link

《鸿蒙高级应用开发工程师认证》期末大作业 · 主题三「联动实验室」
智能宿舍设备联动规则编排 App（ArkTS / ArkUI，Stage 模型）

面向宿舍场景，用「条件 → 动作」的方式编排设备联动规则；在应用内用可调的 Mock 环境驱动规则引擎，实时看到命中规则、设备状态变化、动作执行顺序与冲突覆盖原因。四类设备、规则与执行记录全部本地持久化，结束进程后重新打开可完整恢复。

> 作者：仲宇（学号 20230313250，GitHub 账号 [zhongyu9](https://github.com/zhongyu9)）

---

## 目录

1. [功能清单](#一功能清单)
2. [开发与运行环境](#二开发与运行环境)
3. [工程结构](#三工程结构)
4. [核心设计](#四核心设计)
5. [运行方法](#五运行方法)
6. [自动化测试](#六自动化测试)
7. [运行截图](#七运行截图)
8. [演示录屏](#八演示录屏)
9. [配套文档](#九配套文档)
10. [提交记录](#十提交记录)
11. [已知限制](#十一已知限制)
12. [复现证据的命令](#十二复现证据的命令)

---

## 一、功能清单

### 1. 设备管理（4 类，8 个可控属性）

| 设备 | device_id | 可控属性 | 量程 | 越界处理 |
|---|---|---|---|---|
| 宿舍主灯 | `light_01` | 开关、亮度 | 0—100 | 限幅到端点并记 E001 |
| 空调 | `ac_01` | 开关、目标温度 | 16—30 ℃ | 限幅并记 E001 |
| 窗帘 | `curtain_01` | 开合度 | 0—100 % | 限幅并记 E001 |
| 新风机 | `fan_01` | 开关、风量 | 1—3 档 | 限幅并记 E001 |

设备可单独启用 / 停用；停用设备被规则引用时记 E002 并跳过该动作，不影响其余动作执行。

### 2. 环境模拟（Mock 输入）

| 环境量 | 范围 | 说明 |
|---|---|---|
| 温度 | −10 — 45 ℃ | 越界由 `Environment.clampNumber()` 修正，记 E006 |
| 湿度 | 0 — 100 % | 同上 |
| 光照 | 0 — 2000 lux | 同上 |
| 人体存在 | 有人 / 无人 | 布尔 |

拖动滑块或切换「人体存在」后**自动触发一次联动求值**（带节流，避免连续拖动时抖动）；「立即重算一次」按钮仅作手动兜底。

### 3. 场景预设（2 组，一键载入）

| 场景 | 温度 | 湿度 | 光照 | 人体 | 预期命中 |
|---|---|---|---|---|---|
| 夜间睡眠 | 22 ℃ | 45 % | 20 lux | 有人 | R1 天黑开灯 + R5 恒温舒适 → 命中 2 条、生效 4 个动作 |
| 白天自习 | 26 ℃ | 55 % | 800 lux | 有人 | R5 恒温舒适 → 命中 1 条、生效 2 个动作 |

载入场景会把环境值写进界面并立即求值；界面上「场景」字段随之为「夜间睡眠 / 白天自习」，手动改滑块后变为「自定义」。

### 4. 规则编排

- 新增、编辑、删除、启用 / 停用规则；
- 单条规则支持 1—2 个条件（AND / OR 两种组合方式）与 1 个动作；
- 条件字段：温度 / 湿度 / 光照 / 人体存在；算子：大于 / 大于等于 / 小于 / 小于等于 / 等于 / 不等于；
- 动作 = 设备 + 属性 + 取值；
- 规则按 JSON 文本序列化后存库，读取时还原为对象（`RuleRepository` 负责编解码）；
- 内置 5 条示例规则（见下表），其中 R3 为双条件规则。

| 规则 | 名称 | 优先级 | 条件 | 动作 |
|---|---|---|---|---|
| R1 | 天黑开灯 | 3 | 光照 < 100 lux | 宿舍主灯 开、亮度 60 |
| R2 | 高温制冷 | 5 | 温度 > 26 ℃ | 空调 开、目标温度 24 ℃ |
| R3 | 无人节能 | 8 | 无人 **且** 光照 > 300 lux | 宿舍主灯 关、空调 关 |
| R4 | 低温制热 | 5 | 温度 < 16 ℃ | 空调 开、目标温度 22 ℃ |
| R5 | 恒温舒适 | 2 | 18 ≤ 温度 ≤ 26 ℃ | 空调 开、目标温度 25 ℃ |

### 5. 规则引擎与冲突裁决

执行一次联动的流程：

```
当前环境 + 规则集 → 逐条判定条件（ConditionEvaluator）
                  → 命中规则展开为候选动作（RuleEngine）
                  → 四层裁决（ConflictResolver）
                  → 写回设备快照 + 落库日志（DeviceRepository / LogRepository）
                  → 刷新界面（SmartDormViewModel → Index）
```

四层裁决顺序：

1. **优先级降序**：数值大者胜（R3 的 8 > R2/R4 的 5 > R1 的 3 > R5 的 2）；
2. **同优先级比创建时间**：后建者胜，被覆盖记 `later_created`；
3. **同设备同属性只留一个**：键为 `deviceId|property`，排序在前者生效；
4. **落败动作不丢弃**：写入 `overridden`，原因 `lower_priority` / `later_created`，日志页展示「被覆盖 设备 属性=值（优先级更低）」。

### 6. 执行日志

每条日志记录：时间戳（精确到秒）、当时环境快照、命中规则名、生效动作清单、被覆盖动作与原因、告警码。日志达 200 条后自动裁剪最旧记录（E005）。日志页顶部显示总数，空态提示「调整环境或点场景预设，会自动触发一次联动」。

### 7. 持久化

| 存储 | 内容 |
|---|---|
| RDB `relationalStore` | `device`（设备状态）、`rule`（规则 JSON）、`exec_log`（执行日志）三张表 |
| Preferences | 5 个键：环境草稿、上次页面、规则筛选、是否显示被覆盖、种子标记 |

写入策略：设备快照整表替换（事务内先 DELETE 再 INSERT，异常回滚）；环境草稿每次求值后写入。存储不可用时降级为内存态，首页顶部显示 E004 横幅，应用仍可使用。

### 8. 错误码

| 码 | 含义 | 触发场景 | 处理 |
|---|---|---|---|
| E001 | 动作值越界 | 规则动作值超出属性量程 | 限幅到端点，记告警 |
| E002 | 设备缺失或停用 | 规则引用不存在 / 已停用的设备 | 跳过该动作，其余继续 |
| E003 | 规则不完整 | 条件或动作字段缺失 | 跳过该规则，记告警 |
| E004 | 存储不可用 | RDB / Preferences 初始化失败 | 降级内存态，显示横幅 |
| E005 | 日志超限 | 日志条数超过 200 | 裁剪最旧记录 |
| E006 | 环境字段非法 | 环境值越界 | 修正到量程端点 |

---

## 二、开发与运行环境

| 项 | 值 |
|---|---|
| 操作系统 | Windows 11（10.0.26200） |
| 开发工具 | DevEco Studio 5.0.5 |
| SDK / API | HarmonyOS 5.0.0（API 12），Compatible SDK 5.0.0(12) |
| 语言与框架 | ArkTS / ArkUI（Stage 模型） |
| 构建工具 | hvigor（`hvigorw`） |
| 测试框架 | hypium（`@ohos/hypium`）+ OpenHarmonyTestRunner |
| 数据能力 | `@kit.ArkData`：`relationalStore`、`preferences` |
| 工程信息 | Module `entry`；BundleName `com.zhongyu9.smartdorm` |
| 运行设备 | DevEco 模拟器 Phone（API 12）验证通过 |

不依赖任何第三方库，未接入真实硬件与云服务。

---

## 三、工程结构

```
SmartDormLink/
├─ AppScope/                            应用级配置与图标
├─ entry/                               主模块
│  └─ src/
│     ├─ main/
│     │  ├─ ets/
│     │  │  ├─ pages/
│     │  │  │  ├─ Index.ets             首页：环境模拟卡片 + 场景预设 + 设备状态列表
│     │  │  │  ├─ RulePage.ets          规则管理：列表、启停、编辑入口、删除
│     │  │  │  ├─ RuleEditPage.ets      规则编辑：名称/优先级/条件/动作表单与校验
│     │  │  │  └─ LogPage.ets           执行日志：按时间倒序展示命中、生效与覆盖
│     │  │  ├─ viewmodel/
│     │  │  │  └─ SmartDormViewModel.ets 单例状态源：init / setEnv / evaluate /
│     │  │  │                             saveRule / deleteRule / toggleRule，
│     │  │  │                             产出 DeviceView、RuleView、LogView
│     │  │  ├─ engine/
│     │  │  │  ├─ ConditionEvaluator.ets 条件求值：readField / compare /
│     │  │  │  │                         evaluateCondition / evaluateRule
│     │  │  │  ├─ ConflictResolver.ets  四层冲突裁决，输出候选动作的排序结果
│     │  │  │  └─ RuleEngine.ets        编排：evaluate → RuleEvaluationResult
│     │  │  │                            （matched / applied / overridden / warnings）
│     │  │  ├─ model/
│     │  │  │  ├─ DeviceModel.ets       Device、DeviceType、ActionProperty、
│     │  │  │  │                          DeviceCapability.clampFor → ClampResult
│     │  │  │  ├─ RuleModel.ets         Rule、RuleCondition、RuleAction、
│     │  │  │  │                          ConditionField、Operator、LogicMode
│     │  │  │  ├─ Environment.ets       环境三量与合法性校验（clampNumber）
│     │  │  │  ├─ ExecutionLog.ets      日志、ActionRecord、OverrideEntry
│     │  │  │  └─ SampleData.ets        4 台设备、R1—R5、
│     │  │  │                             scenarioNight / scenarioDayStudy
│     │  │  ├─ data/
│     │  │  │  ├─ DbHelper.ets          建库与三表 DDL
│     │  │  │  ├─ DeviceRepository.ets  loadAll / replaceAll（事务整表替换）
│     │  │  │  ├─ RuleRepository.ets    loadAll / save / delete（条件动作 JSON 编解码）
│     │  │  │  ├─ LogRepository.ets     insert / loadRecent(50) / 超 200 裁剪
│     │  │  │  └─ PrefStore.ets         环境草稿等 5 个键
│     │  │  └─ common/
│     │  │     └─ ErrorCode.ets         E001—E006 及文案
│     │  ├─ resources/                  颜色、字符串、图标
│     │  └─ module.json5                 模块配置（入口 Ability、权限）
│     └─ ohosTest/ets/test/
│        └─ SmartDorm.test.ets          8 条单元测试（T-01 — T-08）
├─ docs/
│  ├─ 软件需求说明书.docx                开发前完成的需求文档（与源码一致）
│  ├─ demo.mp4                          约 2 分钟演示录屏
│  ├─ figures/系统架构图.png             五层架构图
│  ├─ images/01—09*.png                 9 张运行截图
│  ├─ P1使用说明.md                     规则引擎与数据模型阶段说明
│  └─ P2使用说明.md                     数据持久化与测试阶段说明
├─ hvigorfile.ts / build-profile.json5  构建配置
└─ README.md
```

---

## 四、核心设计

### 4.1 分层与调用方向

```
页面层  Index / RulePage / RuleEditPage / LogPage         （ArkUI，只做展示与交互）
   ↓
视图层  SmartDormViewModel                                 （单例，状态与业务编排）
   ↓
引擎层  ConditionEvaluator / ConflictResolver / RuleEngine （纯函数，可在测试中直接调用）
   ↓
数据层  DbHelper / DeviceRepository / RuleRepository /
        LogRepository / PrefStore                          （RDB 与 Preferences 封装）
   ↓
存储层  relationalStore（device / rule / exec_log） + Preferences
```

公共模型层（DeviceModel / RuleModel / Environment / ExecutionLog / ErrorCode）被各层共用；页面不直接访问仓储，全部经由 ViewModel，保证「一次求值 → 界面、数据库、偏好三者一致」。

### 4.2 关键类型与接口

| 类型 / 方法 | 所在文件 | 签名要点 |
|---|---|---|
| `RuleEngine.evaluate(env, rules, devices)` | engine/RuleEngine.ets | 返回 `RuleEvaluationResult{ matched, applied, overridden, warnings }` |
| `ConflictResolver.resolve(...)` | engine/ConflictResolver.ets | 按优先级 → 创建时间 → `deviceId\|property` 去重，返回生效与覆盖列表 |
| `ConditionEvaluator.evaluateRule(rule, env)` | engine/ConditionEvaluator.ets | AND / OR 组合，返回布尔 |
| `DeviceCapability.clampFor(type, property, value)` | model/DeviceModel.ets | 返回 `ClampResult{ value, clamped }`，越界即 E001 |
| `Environment.clampNumber(v, min, max)` | model/Environment.ets | 环境三量合法化，越界 E006 |
| `DeviceRepository.replaceAll(devices)` | data/DeviceRepository.ets | 事务内 DELETE + INSERT，异常 `rollBack` |
| `RuleRepository.encodeConditions / decodeConditions` | data/RuleRepository.ets | 规则 JSON 往返，空文本解码为空数组 |
| `LogRepository.loadRecent(50)` | data/LogRepository.ets | 取最近 50 条；写入后超 200 条裁剪 |
| `SmartDormViewModel.evaluate()` | viewmodel/SmartDormViewModel.ets | 引擎求值 → 写库 → 刷新 `@State` 展示模型 |

### 4.3 一次求值的时序

1. 环境变化（滑块 / 场景按钮 / 开关人体存在）→ `setEnv(env)`；
2. `evaluate()` 调 `RuleEngine.evaluate`，得到命中规则、生效动作、被覆盖动作、告警；
3. 把 `applied` 写回内存设备快照 → `DeviceRepository.replaceAll`（事务落库）；
4. 组装 `ExecutionLog` → `LogRepository.insert`（超 200 条裁剪）；
5. `PrefStore.saveEnvDraft(env)`（下次启动恢复环境）；
6. 更新 `@State` 的 devices / logs / message，界面重绘（`ForEach` 键包含值与状态，避免同键不重绘）。

### 4.4 冲突裁决示例（演示用例）

- 新增规则「护眼调光」：优先级 4，条件「光照 < 100 lux」，动作「宿舍主灯 亮度 = 40」；
- 载入「夜间睡眠」（20 lux）后，R1（优先级 3，亮度 60）、R5、护眼调光（4，亮度 40）同时命中主灯亮度；
- 裁决结果：护眼调光优先级最高 → 亮度 40 生效，R1 的 60 被覆盖（`lower_priority`）；
- 界面提示「命中 3 条规则，生效 4 个动作，覆盖 1 个」；日志记录「被覆盖 宿舍主灯 亮度=60（优先级更低）」。

---

## 五、运行方法

### 5.1 DevEco Studio 图形界面

1. `File → Open` 选择工程根目录 `SmartDormLink`，等待右下角 Sync 完成（首次会下载 `oh_modules`）；
2. `File → Project Structure → Signing Configs` 勾选 **Automatically generate signature**（需登录华为账号；仓库内不含签名文件，缺失会报 `Will skip sign`）；
3. 选择模拟器（Phone，API 12）或真机，点击 **Run**；
4. 首次启动自动建库建表，写入 4 台设备与 R1—R5 五条规则；
5. 在首页拖动滑块或点「夜间睡眠 / 白天自习」，系统自动联动；点右上角「规则」可增删改规则，点「日志」查看执行记录。

### 5.2 命令行构建

```bash
hvigorw --mode module -p product=default assembleHap
```

产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`（未签名，需按 5.1 第 2 步配置签名后才能安装）。

### 5.3 安装到设备（可选）

```bash
hdc install entry/build/default/outputs/default/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.zhongyu9.smartdorm
```

---

## 六、自动化测试

8 条用例覆盖**正常、边界、异常、数据**四类，全部为纯函数或数据层断言，不依赖真实设备与网络。

运行方式（DevEco Studio 的 Test 运行配置中，Run Configuration 选 `SmartDorm.test`，右键 `SmartDorm.test.ets` → Run All Tests），或命令行：

```bash
hdc shell aa test -b com.zhongyu9.smartdorm -m entry_test -s unittest OpenHarmonyTestRunner -s class SmartDormRuleEngine -s timeout 15000
```

实测结果：**8 个用例全部通过，耗时 116 ms**（截图见 `docs/images/08-test-panel.png`）。

| 编号 | 类型 | 输入 | 期望 | 对应能力 |
|---|---|---|---|---|
| T-01 | 正常 | 光照 80 lux、有人，规则集含 R1 | 命中 R1，`matched` 长度 1，主灯亮度 60 | 单条件命中 |
| T-02 | 正常 | 无人+500 lux / 有人+500 lux / 无人+200 lux | 仅第一组满足双条件 AND（true/false/false） | 双条件与真值表 |
| T-03 | 边界 | 两条优先级同为 5 的规则改空调温度，`createdAt` 相差 1000 | 后建生效，`targetTemp=22`，`overridden` 长度 1，reason=`later_created` | 同级冲突 |
| T-04 | 边界 | 温度 25.9 / 26 / 26.1 对条件「> 26」 | false / false / true | 阈值等号 |
| T-05 | 边界 | 亮度 120、温度 10、开合度 −5、风量 5 | 限幅为 100 / 16 / 0 / 3，E001 告警 4 条 | 量程限幅 |
| T-06 | 异常 | 规则集为空 | `matched` 与 `applied` 均为 0，设备字段不变 | 空集处理 |
| T-07 | 异常 | 规则引用不存在的设备 | `device_missing`，E002 告警 | 设备缺失 |
| T-08 | 数据 | `RuleRepository` 条件/动作 JSON 编码后解码，以及空文本解码 | 字段、算子、取值与原文一致；空文本得到空数组 | 编解码往返 |

> 说明：T-08 最初按「RDB 初始化幂等」设计，但 hypium 测试进程的 `getAppContext()` 在 API 12 下不被 `getRdbStore` 接受（报 `Illegal context`），因此改为验证同一数据层内的 JSON 编解码往返，仍覆盖「持久化格式正确还原」这一能力点。

---

## 七、运行截图

全部截图位于 `docs/images/`，均为模拟器实机运行画面（1260×2720 采集后统一压至 1080 宽）。

| 文件 | 画面内容 | 对应功能 |
|---|---|---|
| `01-index.png` | 首页初始态：24 ℃ / 50 % / 300 lux、人体存在开、四设备全关闭、「尚未执行」 | 首页与环境模拟 |
| `02-scene-night.png` | 点「夜间睡眠」后：22 ℃ / 45 % / 20 lux，主灯亮度 60、空调 25 ℃，「命中 2 条规则，生效 4 个动作」 | 场景预设 + 自动联动 |
| `03-scene-study.png` | 点「白天自习」后：26 ℃ / 55 % / 800 lux，「命中 1 条规则，生效 2 个动作」 | 场景切换 |
| `04-rule-list.png` | 规则管理页 5 条规则：天黑开灯(3)、高温制冷(5)、无人节能(8，双条件)、低温制热(5)、恒温舒适(2)，条件与动作均为中文 | 规则列表与启停 |
| `05-rule-edit.png` | 新增规则页：护眼调光、优先级 4、条件「光照 < 100」、动作「宿舍主灯 亮度 = 40」 | 规则新增与校验 |
| `06-conflict-result.png` | 再次载入夜间睡眠后：主灯亮度 40（被护眼调光覆盖），提示「命中 3 条规则，生效 4 个动作，覆盖 1 个」 | 冲突裁决生效 |
| `07-conflict-log.png` | 执行日志页：命中规则、生效动作、被覆盖「宿舍主灯 亮度=60（优先级更低）」，时间戳到秒 | 执行日志与可解释性 |
| `08-test-panel.png` | DevEco Test 面板：T-01—T-07 + T-08_rule_json_roundtrip 全部绿色，「测试已通过：8 个 116 毫秒」 | 单元测试运行结果 |
| `09-restore.png` | 三联图：(a) 执行后退出前 22/45/20、亮度 60；(b) 杀进程重开后同样 22/45/20、亮度 60；(c) 重开后日志仍保留原时间戳 | RDB + Preferences 持久化恢复 |

---

## 八、演示录屏

`docs/demo.mp4`，约 2 分钟，操作顺序：

1. 首页初始态 → 点「夜间睡眠」，环境与设备联动；
2. 进「规则」→ 新增「护眼调光」（优先级 4，光照 < 100 → 主灯亮度 40）→ 保存；
3. 回首页再点「夜间睡眠」，主灯亮度由 60 变 40，提示多出「覆盖 1 个」；
4. 进「日志」，看到被覆盖动作与原因；
5. 用 `hdc shell aa force-stop com.zhongyu9.smartdorm` 结束进程，从桌面重新打开，环境、设备、日志全部恢复。

---

## 九、配套文档

| 文档 | 位置 | 说明 |
|---|---|---|
| 软件需求说明书 | `docs/软件需求说明书.docx` | 21 页，开发前完成，页面数、视图层、限幅与目录结构均与源码一致 |
| 系统架构图 | `docs/figures/系统架构图.png` | 五层架构 + 调用方向，标注各层真实类名 |
| 阶段使用说明 | `docs/P1使用说明.md`、`docs/P2使用说明.md` | 各阶段文件清单与替换方法 |
| 个人报告 | 纸质提交（不随仓库） | 30 页，含架构图、流程图、测试与运行截图 |

---

## 十、提交记录

| Commit | 说明 |
|---|---|
| `a6b908f` | chore: 初始化 HarmonyOS 工程、README 与需求说明书 |
| `7b3a12c` | feat: 新增规则引擎与数据模型（P1） |
| `a622faa` | docs: 使用说明归档到 docs |
| `5579786` | feat: 新增数据持久化层与 8 条自动化测试（P2） |
| `d36f62e` | feat: 新增首页、规则管理、规则编辑与日志页面（P3） |
| `f754c56` | docs: 补充运行截图与架构图，修复页面刷新与日志显示问题 |
| `7b30e89` | docs: 软件需求说明书与源码对齐（页面数、状态层、限幅与目录结构） |
| `8de4a5c` | docs: 补充演示录屏 |

查看完整历史：`git log --oneline`。

---

## 十一、已知限制

1. 仅在本机运行，不接入真实硬件、不提供跨设备同步；
2. 规则规模为单条最多 2 个条件、1 个动作，界面未开放多动作编排；
3. 日志仅保留最近 200 条，超出按时间裁剪，不做归档导出；
4. 环境为应用内 Mock，不读取真实传感器；
5. 未适配深色模式与横屏，目标设备为竖屏手机。

---

## 十二、复现证据的命令

```bash
# 截屏（模拟器）
hdc shell snapshot_display -f /data/local/tmp/shot.jpeg
hdc file recv /data/local/tmp/shot.jpeg ./shot.jpeg

# 结束进程（验证持久化恢复）
hdc shell aa force-stop com.zhongyu9.smartdorm
hdc shell aa start -a EntryAbility -b com.zhongyu9.smartdorm

# 运行全部单元测试
hdc shell aa test -b com.zhongyu9.smartdorm -m entry_test \
  -s unittest OpenHarmonyTestRunner -s class SmartDormRuleEngine -s timeout 15000
```

---

## 说明

本项目为独立完成，无组员。全部代码、文档、测试、截图与录屏均由本人（GitHub：`zhongyu9`）编写与提交，可按上表逐条 commit 核查。
