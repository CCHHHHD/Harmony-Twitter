# Harmony Twitter 独立版本改动清单

本文件按 Apache-2.0 第 4(b) 条的要求，记录本仓库相对上游公开源码的修改。  
完整许可证见 [LICENSE](LICENSE)，署名与来源声明见 [NOTICE](NOTICE)。

本项目是**独立维护的功能版本**，不是 `luoxiaoxin123/Harmony-X-Plus` 的 GitHub fork。两者源自同一份公开源码，但代码各自演进、不自动同步；将来若参考该项目的具体改动，按第 9 节登记来源。

本项目明确注明引用了以下两个仓库的代码/素材，并依 Apache-2.0 保留原署名：

- [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) — 原开发者 `haohaoai0`，本项目从其 `v3.9.0` 公开源码二次开发。
- [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) — 同源社区项目，本项目选择性参考其图标清理改动。

## 1. 来源基线

| 层级 | 项目 | 说明 |
|:--|:--|:--|
| 最初上游 | [Abhi-Flex1/OpenTwit](https://github.com/Abhi-Flex1/OpenTwit) | Apache-2.0 |
| 直接上游 | [haohaoai0/HarmonyX](https://github.com/haohaoai0/HarmonyX) | 最后一次公开源码版本 `v3.9.0`；标签对象 `c3c017f72393d367227fe907860372fdf75977cb`，源码提交 `c57984551493c01537fd1aca7e2055d3ec3fdc7f` |
| 同源社区项目 | [luoxiaoxin123/Harmony-X-Plus](https://github.com/luoxiaoxin123/Harmony-X-Plus) | 去除广告、弹窗和诱导付费内容；0 广告、0 收费、0 会员。本项目与其同源但独立维护，非 GitHub fork |

原作者后续已将源码转为私有仓库维护，公开仓库仅发布安装包、更新说明和使用文档。本项目与 `haohaoai0`、`luoxiaoxin123` 均无隶属、赞助或背书关系。

初始化时本工作区是源码快照，不含 `.git` 元数据，因此初始改动以文件清单方式记录。为切割原版本资源，git 历史已重建为 Harmony Twitter `1.0.0` 的独立起点，不包含原 `v3.9.0` 的代码提交记录；来源关系仅在本文件、`NOTICE` 与 `README` 中按 Apache-2.0 署名说明。

## 2. 去除广告、公告与诱导付费

- `entry/src/main/ets/services/XXAuthService.ets`：公告、使用指南、版本列表、版本检查、变量配置全部改为本地空返回，不再请求任何远端公告/更新接口。
- `entry/src/main/ets/pages/About.ets`、`SettingsCatalog.ets`：移除应用公告、使用指南、检查更新、版本历史入口及搜索关键词。
- 删除 `entry/src/main/ets/components/XXAuthPopupHost.ets` 与 `entry/src/main/ets/services/XXAuthUpdateService.ets`；`Index.ets` 不再挂载公告弹窗宿主。
- `entry/src/main/ets/services/XXAuthSupporterService.ets`：`verify()` 不再请求 `https://api.xxauth.com/open/v1/card/login`，始终返回无效卡密。
- `entry/src/main/ets/pages/SidebarItems.ets`、`SettingsCatalog.ets`、`About.ets`、`Index.ets`、`XXAuthPopupHost.ets`：移除“支持 HarmonyX / 爱发电 / 收款码 / 卡密兑换”等入口与推广内容。
- 删除文件：
  - `entry/src/main/ets/pages/Support.ets`
  - `entry/src/main/ets/pages/SupportPaymentCards.ets`
  - `entry/src/main/ets/components/SupporterActivationCard.ets`
  - `entry/src/main/resources/rawfile/support_alipay.jpg`
  - `entry/src/main/resources/rawfile/support_wechat.png`
- 清理 21 个语言资源中的付费、赞助、卡密相关字符串。

广告解析与布局辅助代码保留为兼容代码，但应用入口不再发布或使用广告计划；该行为记录于 `docs/ad-free-build.md`。

## 3. 安装包瘦身

原始安装包约 102.8 MB，激进瘦身后约 47.7 MB。

- 删除 `entry/libs/x86_64`，仅保留 arm64 原生库。
- `entry/src/main/resources/rawfile/startup` 仅保留 `launch_default` 的 light/dark 两项（原 `classic` 素材已在品牌清理阶段移除，见第 9 节）。
- `entry/src/main/ets/services/StartupAnimationSource.ets`：`startupAnimationName()` 按深浅色返回 `launch_default_*`，不再加载其他启动动画素材。
- 删除 `entry/src/main/resources/dark/media` 下的深色媒体资源。
- 删除 `chat-twemoji` 资源目录，并将 `chat-twemoji-17.json` 置为 `[]`；emoji 改用 HarmonyOS 系统自带字体渲染。
- 删除无广告构建不再使用的图片、字体和多语言冗余资源。

副作用：深色模式部分视觉细节因资源删除而降级；emoji 外观由系统字体决定。

## 4. 新增功能

- 推特切片大图拼接：
  - 新增 `entry/src/main/ets/services/PhotoStitchService.ets`
  - 高度不一致的切片不再直接放弃：以最高切片为目标高度（保留最多细节），其余切片用 `PixelMap.scale(..., AntiAliasingLevel.HIGH)` 三次插值等比缩放后再拼接，宽度按原始宽高比换算；仅在画布尺寸预算不足时才下调目标高度。
  - 修改 `entry/src/main/ets/pages/PhotoViewer.ets`，新增 `stitching` 状态、`stitchAndSave()` 与 MoreSheet 菜单 `photo.stitch`
  - 修改 `entry/src/main/ets/catalog/MenuActionCatalog.ets` 注册动作
  - 新增 `photo_stitch_*` 多语言文案
- 发帖图片上限从 4 张放宽到 20 张：
  - `ReplyComposer.ets`：`COMPOSER_MAX_MEDIA_ITEMS = 20`，网格列数动态适配
  - `ComposerDraftStore.ets`：`MAX_MEDIA_ITEMS = 20`
  - `ExternalShareStore.ets`：上限调整为 20
  - 字符串 `compose_media_limit`、`share_post_media_limit` 全部改为 20
- 悬浮按钮语义：
  - `Index.ets`：新增 `rootSplitActionMode()` / `rootSplitActionIcon()`；个人主页发帖，其他页面回到顶部
  - `UserDetail.ets`：本人主页发帖，他人主页回顶
- 发布后台化：
  - 新增 `entry/src/main/ets/services/ComposerPublishOutbox.ets`
  - `ReplyComposer.ets`：带媒体发布转入 outbox，关闭/返回不再被上传阻塞
  - 新增 `compose_publish_background` 文案
  - 注意：该队列仅存于内存，进程被杀会丢失任务。

## 5. 流畅度修复

- `Index.ets`：`appendTimeline()` 使用 `Set` 去重；`rememberHomeVisibleItem()` 改为从 `TimelinePageDataSource` 读取可见行。
- 返回帖子后的信息流位置：锚点帖子的 ID 与 `rect.y` 必须来自同一行；恢复时按数据源行索引定位，不再用「帖子序号 + 1」推算，修复返回后比点开前高两三条帖子的问题。全屏帖子不改变信息流几何布局，打开/关闭时不再触发无谓的程序化滚动恢复。
- 批量保存原图：`MediaDownloadService.downloadImages()` 始终走图库批量创建对话框（一次确认保存全部），安全保存按钮的单击授权只用于单张保存；含 GIF 的混合批次先把所有静态原图合并成一次批量保存。
- 单张图片的长按菜单：`PhotoViewer.MoreSheet()` 在只有一张静态图时也显示 `photo.save`（保存原图），不再只在多图时提供保存入口。
- 顶部下拉后缓慢上滑卡住反复弹：`ScrollInteraction.stopScrollOnTouch()` 不再在 touch-down 时调用绝对 `scrollTo()`，只取消惯性；`Index.ets` 的 Home 顶部占位改用固定高度、标题栏折叠只单向触发并按 `homeHeaderCollapseDepth()` 判定，避免重新测量导致滚动反向。借鉴 upstream `ba3d432` / `783f16f` 的处理方式。
- `VideoPosterStore.ets`：淘汰时释放 PixelMap。
- `PostViewCounts.ets`：revision 批量刷新，避免逐条刷新。
- `PostTime.ets`、`MentionText.ets`：增加缓存。
- `cachedCount(8)` 调整为 `cachedCount(6)`。

## 6. 版本与身份

- `AppScope/app.json5`：`versionCode` 为 50，`versionName` 改为 `1.0.0`；来源说明标注为基于 HarmonyX v3.9.0 二次开发。
- `bundleName` 主线为 `com.harmony.twitter`，兼容构建为 `com.haohaoai0.harmonx`；两个包的 `vendor` 统一为「原开发者 haohaoai0 / Harmony Twitter 二次开发」，同时署名原作者与本项目的二次开发身份（luoxiaoxin 分支使用 `com.harmony.x`，本项目避开以免冲突）。
- `oh-package.json5` 的包名改为 `harmony-twitter`，作者与描述改为 Harmony Twitter 独立版本。
- 下载、通知、后台播放等 ability 拉起时的 `bundleName` 改为运行时从 AppStorage 读取，不再硬编码，两个构建变体各自解析自己的包名。
- `About.ets`、`HelpCenter.ets`、`CrashDiagnostics.ets` 中的项目/反馈链接改为 `CCHHHHD/Harmony-Twitter`。
- 仓库链接、字符串资源和文档中的项目主页地址统一指向 `CCHHHHD/Harmony-Twitter`；来源说明仍保留 haohaoai0/HarmonyX 与 luoxiaoxin123/Harmony-X-Plus 的署名链接。
- 21 个语言的界面文案中，产品名 `Harmony X` 全部改为 `Harmony Twitter`，包括首次启动欢迎语、未登录欢迎页、登录提示、设置说明、关于页和 MockData 模拟内容；`X` 平台名与 `HarmonyOS` 表述保持不变。
- 代码里作为显示兜底的 `Harmony X`（侧边栏用户名、朗读品牌、媒体会话、通知标题等）同步改为 `Harmony Twitter`。

## 7. 合规说明

- 保留原始 Apache-2.0 `LICENSE` 全文，未修改协议条款。
- 新增 `NOTICE` 文件，保留 OpenTwit、haohaoai0/HarmonyX 与 Harmony Twitter 的署名。
- 修改过的源码文件在文件格式允许时添加变更声明；JSON 资源与二进制资源通过本文件集中记录。
- 不使用原作者姓名、Logo 或账号为本项目背书；本项目为非官方独立版本。
- 移除关于页把 B站/酷安/MeoW 账号标为「官方账号」的整块入口及相关账号链接常量；改为在关于页版本信息下方以一行小字注明来源：基于 `haohaoai0/HarmonyX` v3.9.0 开源代码独立修改、遵循 Apache-2.0、非官方且与原作者无隶属关系（新增字符串 `about_source_note`，21 语言）。

## 8. 已知限制

- 后台发布队列仅在内存中，杀进程会丢失任务。
- 客户端放宽到 20 张图片，但 X 服务端是否接受取决于服务端策略。
- 切片拼接依赖切片按从左到右顺序发布。
- 未签名 HAP 无法直接安装到普通 HarmonyOS 设备，需要自行签名。

## 9. 借鉴记录

本项目不与 `luoxiaoxin123/Harmony-X-Plus` 自动同步。当参考其具体改动时，在这里登记，便于追溯来源并满足 Apache-2.0 的署名要求。

格式：

| 日期 | 借鉴内容 | 来源提交 | 本地落地说明 |
|:--|:--|:--|:--|
| 2026-12-04 | 移除 haohaoai0 品牌图标及衍生素材，只保留单一新默认图标；启动动画改为 `launch_default_*` | upstream `d9ccd8e`（v0.2.0，commit message「应上游要求，去除掉所有上游 haohaoai0/HarmonyX 有关的图标」） | 已在 1.0.0 独立版本初始提交中保留；旧 git 历史已重建，原提交哈希作废 |

借鉴内容包括：新默认图标 `app_icon.png`、`ui_brand_foreground.png`（base/light）、`launch_default_{light,dark}.{mp4,webp}` 二进制素材，以及图标清理的代码实现思路（精简 `AppIconStore`、删除 `AppIconScheduleStore`、移除 `alternateIcons` 声明与设置入口、壁纸 signature 图案清理）。按 Apache-2.0 保留上游署名，见 [NOTICE](NOTICE) 第 3 条。

未借鉴：v0.2.0 的侧边栏手势、书签滚动等独立功能改动（见 `1926a3f`）。

操作约定：

1. 本地已配置只读 upstream：`git remote -v` 中的 `upstream` 指向 `Harmony-X-Plus`，只 `fetch`，不做 `merge` / `pull`。
2. 查看某个改动：`git fetch upstream`，然后用 `git log upstream/main -- <路径>` 和 `git show <提交>` 阅读。
3. 手动把需要的部分移植到本仓库，不要整文件覆盖，避免把对方的身份标识带进来。
4. 在上表登记来源提交与本地提交。即使同源项目同为 Apache-2.0，登记也能避免“谁写了哪部分”的争议。
