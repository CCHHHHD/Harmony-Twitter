<p align="center">
  <img src="AppScope/resources/base/media/app_icon.png" width="132" alt="Harmony X 应用图标">
</p>

<h1 align="center">Harmony Twitter</h1>

<p align="center">
  面向 HarmonyOS 的原生 X 客户端。<br>
  基于 ArkTS 与 Stage 模型，专注于沉浸、简洁且贴合设备的深色体验。
</p>

## 本版特色

这是一个从 HarmonyX 公开源码二次开发的独立版本，相对上游主要做了这些改动：

| | |
|:--|:--|
| **干净无打扰** | 去掉应用公告、开屏弹窗、检查更新、版本历史；移除爱发电、收款码、卡密兑换等诱导付费内容。 |
| **切片大图拼接** | 一键把推特从左到右切片发布的大图拼回完整原图；图片高度不一致时自动等比缩放对齐，清晰度优先。 |
| **20 图与后台发布** | 单帖图片上限放宽到 20 张；带媒体的发布转入后台，关闭页面不被上传阻塞。 |
| **更顺手** | 单张图片长按即可保存；批量保存原图一次确认全部存下；打开帖子返回后信息流不再跳动。 |
| **更轻** | 安装包从约 102.8 MB 瘦身到约 50 MB；emoji 改用系统自带字体。 |
| **独立身份** | 应用名 Harmony Twitter，包名 `com.harmony.twitter`；非官方版本，与原作者无隶属关系。 |

> **独立版本声明**：本项目是基于 [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) 最后一个公开源码版本（`v3.9.0`）独立维护的功能版本，**不是** [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) 的 GitHub fork。两者同源但独立演进，本项目会选择性参考该项目的更新。原作者现已将源码转为私有仓库维护，本项目与 `haohaoai0` 无隶属、赞助或背书关系。0 广告、0 收费、0 会员；无赞助带来额外功能或特权。
>
> 许可证：Apache-2.0。完整署名见 [NOTICE](NOTICE)，逐项改动见 [FORK_CHANGES.md](FORK_CHANGES.md)。

## 引用与致谢

本项目明确引用并改造了以下公开仓库的代码/素材，依 Apache-2.0 保留原作者署名：

- [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) — 原开发者 `haohaoai0`；本项目从最后公开源码基线 `v3.9.0` 二次开发。
- [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) — 同源社区项目；本项目选择性参考其 v0.2.0 的图标清理改动，非 GitHub fork。

当前独立版本仓库：[CCHHHHD/Harmony-Twitter](https://github.com/CCHHHHD/Harmony-Twitter)。

<p align="center">
  <img src="https://img.shields.io/badge/HarmonyOS-API%2026-1677FF?style=flat-square" alt="HarmonyOS API 26">
  <img src="https://img.shields.io/badge/ArkTS-Stage%20%E6%A8%A1%E5%9E%8B-0B0B0D?style=flat-square" alt="ArkTS Stage 模型">
  <img src="https://img.shields.io/badge/%E5%BC%80%E6%BA%90%E8%AE%B8%E5%8F%AF-Apache--2.0-2EA44F?style=flat-square" alt="Apache-2.0 许可证">
</p>

<p align="center">
  <a href="#本版特色">本版特色</a> ·
  <a href="#功能概览">功能概览</a> ·
  <a href="#界面预览">界面预览</a> ·
  <a href="#相对-opentwit-的改造">相对 OpenTwit 的改造</a> ·
  <a href="#工程配置">工程配置</a> ·
  <a href="#构建">构建</a> ·
  <a href="#上游与许可证">上游与许可证</a> ·
  <a href="FORK_CHANGES.md">改动清单</a>
</p>

---

## 功能概览

| | |
|:--|:--|
| **完整的社交功能框架** | 首页双时间线、探索、提醒、私信、动态详情、回复编辑、个人主页、设置和悬浮发帖按钮；未登录时也可直接浏览示例内容。 |
| **原生 HarmonyOS 设计** | ArkUI 界面、HarmonyOS 系统符号、明暗主题适配，以及手机 / 平板 / 二合一设备支持。 |
| **两条登录路径** | 主路径：在应用内登录 x.com，用 Cookie 会话直连 X 私有接口，无需申请开发者应用即可获得时间线、搜索、通知、个人主页、发帖、点赞、转发与回复。可选路径：配置自己的 Client ID 走 OAuth 2.0 PKCE 官方 API v2。 |
| **诚实的离线降级** | X 不可访问或 API 权限受限时，应用会保留可用界面、可见的实时状态和本地回复草稿。 |

## 界面预览

<p align="center">
  <img src="docs/screenshots/home-dark.jpg" width="22.5%" alt="首页时间线">
  <img src="docs/screenshots/explore-dark.jpg" width="22.5%" alt="探索搜索">
  <img src="docs/screenshots/alerts-dark.jpg" width="22.5%" alt="提醒">
  <img src="docs/screenshots/messages-dark.jpg" width="22.5%" alt="私信">
</p>

<p align="center"><sub>首页 · 探索 · 提醒 · 私信</sub></p>

<p align="center">
  <img src="docs/screenshots/sign-in-dark.jpg" width="23%" alt="Harmony X 登录页">
  <img src="docs/screenshots/oauth-authorization-dark.jpg" width="23%" alt="系统浏览器中的 X.com 授权页">
</p>

<p align="center"><sub>Harmony X 登录页 · 系统浏览器中的 X.com 授权页</sub></p>

## 设计说明

- **实际应用图标**：页首与已安装应用均使用 `AppScope/resources/base/media/app_icon.png` 这一默认图标；不提供备用图标切换。
- **遵循系统设计语言**：使用 HarmonyOS Sans 和系统 `SymbolGlyph` 图标；颜色通过资源文件统一管理，不在页面中硬编码。
- **多设备自适应**：面向手机、平板和二合一设备，通过 Stage 模型组织界面与状态。

## 相对 OpenTwit 的改造

Harmony X 并非仅替换外观，而是面向 HarmonyOS API 26 的 OpenTwit 改造版本，包含以下工程级变化：

- **HDS 沉浸式底栏**：以 `HdsTabs` 替代常规底部导航，使用自适应沉浸材质，并为五个主页面绑定滚动容器。
- **HDS 沉浸式标题栏**：采用 `HdsNavigation` 与沉浸式渐变模糊标题效果；头像和品牌标识作为导航内容的一部分显示。
- **智感握姿发帖按钮**：全页面可拖动的 HDS 发帖按钮会在设备支持时监听握持手变化；不支持时保留上一次可用侧别，并始终避让安全区和底栏。
- **拖动点光源交互**：按压或拖动时开启 HDS 点光源，照亮组件边框与内容；发帖按钮在拖动期间同步缩放，强化触感反馈。
- **全屏窗口与安全区处理**：`EntryAbility` 启用布局全屏，并监听系统避让区和导航指示条避让区，确保沉浸内容在刘海、圆角和手势区域仍可正常使用。
- **中文本地化**：产品名称、界面文案和状态提示均已完成 `zh_CN` 本地化，同时保留对应英文资源及中文基础资源。
- **Harmony X 身份与登录流程**：使用新的包名、分层图标、系统浏览器 OAuth 回调流程、深色视觉体系和配套说明文档。

## 工程配置

| 项目 | 当前配置 |
|:--|:--|
| 应用 | `Harmony Twitter` · `com.harmony.twitter` · 版本 `1.0.0`（`versionCode` 50，基于 HarmonyX v3.9.0 二次开发） |
| 模块 | `entry` · Stage 模型 · `modelVersion` 5.0.0 |
| SDK 配置 | 未显式设置编译 SDK（使用本机 DevEco SDK）· 兼容 SDK `6.0.2 (API 22)` · 目标 SDK `26.0.0` |
| 设备 | `phone`、`tablet`、`2in1` · 全屏 `EntryAbility` |
| 权限 | `ohos.permission.INTERNET`（网络）、`ohos.permission.DETECT_GESTURE`（智感握姿）、`ohos.permission.VIBRATE`（操作触觉）、`ohos.permission.GET_NETWORK_INFO`（在线状态）、`ohos.permission.GET_DONOTDISTURB_STATE`（免打扰静默）、`ohos.permission.KEEP_BACKGROUND_RUNNING`（后台朗读）、`ohos.permission.MICROPHONE`（Grok 网页与私信语音输入） |
| 构建工具 | Hvigor `6.26.4` · `@ohos/hvigor-ohos-plugin` `6.26.4` · `@ohos/hypium` `1.0.19`（开发依赖） |

## 构建

需要安装 HarmonyOS Command Line Tools（或 DevEco Studio）、JDK 17，并在 npm 配置中加入：

```ini
@ohos:registry=https://repo.harmonyos.com/npm/
```

```bash
devecocli build
```

产物路径：

```text
entry/build/default/outputs/default/entry-default-unsigned.hap
```

`build-profile.json5` 为本地 DevEco 签名配置，不随仓库提交。首次克隆后，可先复制公开的安全模板，再填写自己在 DevEco Studio 创建的证书、Profile 和口令：

```powershell
Copy-Item .\build-profile.example.json5 .\build-profile.json5
```

模板只包含无效占位符，不含任何可用的证书、Profile、路径、别名或口令。请只在本机编辑生成的 `build-profile.json5`，切勿提交它或任何签名材料。`local.properties` 同样只包含本机 SDK 路径，已在 `.gitignore` 中排除。

## 登录

### 使用 X 账号登录（推荐，无需开发者应用）

点击登录页的 **使用 X 账号登录**，应用会在内置 Web 组件里打开 x.com 登录页。登录成功后自动提取 Cookie 会话并返回，无需任何开发者配置。

这条路径使用 X 的私有接口（GraphQL / REST 1.1），因此时间线、搜索、通知、个人主页、发帖、媒体上传、点赞、转发和回复都可用。代价是它绕过了 X 的客户端身份校验，**违反 X 服务条款，账号有限流或封禁风险**，请自行评估。

会话由 `XPrivateStore` 保存在本机偏好存储中。应用内不再提供私有接口会话的管理入口，如果 Web 引擎没有把 HttpOnly 的 `auth_token` 交给应用，请重新走一次登录流程。

### 使用开发者 API 登录（可选）

需要自备 X 应用的 Client ID：在 [developer.x.com](https://developer.x.com/) 创建应用，启用 **OAuth 2.0**，应用类型选择 **Native App**，回调地址设置为 `harmonyx://callback`。

设置页已不再提供 Client ID 的配置入口（`OAuthConfigStore` 只从本机偏好读取），所以这条路径默认不可用，登录页保留的 **使用 X 账号登录** 才是可用路径。

该路径使用 PKCE，不需要 Client Secret，走官方 API v2。部分接口需要付费额度，应用会说明状态并继续显示示例内容。

## 私有接口层

| 组件 | 作用 |
|---|---|
| `models/XOperations.ets` + `resources/rawfile/x-operations.json` | 从参考客户端提取的 **396 个 GraphQL 操作**（queryId、GET/POST、feature 开关组、变量声明） |
| `services/XPrivateClient.ets` | 请求头构造、GraphQL 调用、REST 1.1、媒体上传；按操作补全 X 校验所需的变量与 feature |
| `services/XTimelineParser.ets` | 时间线解码，对字段改名与嵌套变化做了多层兜底 |
| `services/XNotificationParser.ets` | 通知时间线解码 |
| `services/XUserParser.ets` | 用户资料解码 |
| `services/XPrivateStore.ets` | Cookie 会话持久化，并从 `twid` 解析账号 ID |
| `services/XTransactionId.ets` | `X-Client-Transaction-Id` 的 provider 链；算法插槽留待接入 |

queryId 会随 X 前端发版轮换，过期的 ID 会返回 400。`server/tools/refresh-query-ids.mjs` 可从 X 当前网页包重新抓取并改写操作表。

## 上游与许可证

本项目的来源链：

1. [Abhi-Flex1/OpenTwit](https://github.com/Abhi-Flex1/OpenTwit) — Apache-2.0
2. [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) — 最后一个公开源码版本 `v3.9.0`；原仓库现已改为发布安装包、更新说明和使用文档，源码在私有仓库维护
3. [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) — 同源社区项目，去除广告、弹窗和诱导付费内容；本项目独立维护，仅选择性参考其更新，不构成 GitHub fork 关系

仓库保留 Apache-2.0 许可证及适用的上游署名。所有新增内容与改动均按 Apache-2.0 第 4 条标注，详见 [NOTICE](NOTICE) 和 [FORK_CHANGES.md](FORK_CHANGES.md)。

本项目不与上述任何项目自动同步。若借鉴 `Harmony-X-Plus` 的具体改动，会在 [FORK_CHANGES.md 的「借鉴记录」](FORK_CHANGES.md#9-借鉴记录)中登记来源提交。

本项目与 `haohaoai0`、`luoxiaoxin123` 均无隶属、赞助或背书关系；“Harmony X / Harmony Twitter”名称仅用于描述来源与项目身份，不代表原作者授权或推荐。

本项目采用 [Apache-2.0](LICENSE) 许可证。
