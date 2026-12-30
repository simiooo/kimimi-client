# kimimi-client

Kimi CLI 远程协同客户端（Flutter 手机 / 平板端）。它连接宿主机上的 `kimimi-gateway`（Go Sidecar）或直连官方 `kap-server`，让你随时随地用手机/平板管理多个远程 Kimi CLI 实例、协同写会话、审批工具执行、管理 Swarm 子代理与预览项目文件。

- GitHub 仓库：`https://github.com/simiooo/kimimi-client`
- 应用展示名：`Kimimi` ｜ 桌面图标：左侧简洁手机符号 + Kimi 官方 logo（SVG 母版 `assets/brand/kimimi_icon.svg`）
- Android APK 下载：`https://github.com/simiooo/kimimi-client/releases`
- 配套网关仓库（安装与自启动指南）：`https://github.com/simiooo/kimimi-gateway`
- 总体设计方案：`docs/PLAN.md`（v1.5）｜工程规范：`AGENTS.md`

> 实现说明：客户端已完成全量功能组装——首次启动两幕 Onboarding 引导（图标化极简连接、本地预览设备卡后一次连接）、默认落地 Muse 风灰底白卡「项目」列表与跨主机深链跳转、项目折叠展开内联会话（相对时间/运行转圈）与独立已归档页、电脑精简卡与详情管理页（Gateway 默认差异化实例名）、底部悬浮铃铛通知中心（持久化已读同步角标）、超大连续圆角无边框容器与悬浮无标题顶栏、项目多文件夹与成员/会话级权限管理、官方色板（KMBlue `#1783FF`、labels/fills 灰阶、画布 `#F5F5F5`）+ 流式对话界面（进入会话先显示骨架 loading，由加载结果决定有内容/真空/报错三态（退出重进强制请求全量快照并走 turns REST 双路兜底，绝不在加载或失败时闪「暂无消息」假空态；顶栏真正悬浮于全屏列表之上，文字可滚入悬浮钮后方），Markdown 行内代码改为极浅灰底零边框、思考/工具/活动默认全折叠、仿官方「Ran N commands · 14s」行、Input Group 白底 32 超椭圆无边框多行输入组：第一层仅模型信息、环形上下文指示器与发送/停止钮、模型切换 Kimi Switch model 风弹层与上下文 Muse 风详情弹层、mention/command 链接蓝文字、排队与 Plan/Goal 仅激活时悬浮于输入框上方、长按发送钮切换排队/插队、审批/问答幂等收敛）、全要素 CRDT 草稿本地与跨进程持久化及多人实时协同（光标、正在输入、在线成员头像叠层、发送消费合并保留他人输入）、附件图片编辑与断点续传、队列拖拽排序/插队/撤回、Swarm 卡片/详情/3 秒兜底停止、Side Chat 标签、Codex 风 MD/图片/源码侧边预览（为未来 Office/CAD 插件接口预留）、草稿箱、平板双栏与弱网自动恢复。每个里程碑通过 GitHub Actions 发布到 Releases。

---

## 一、30 秒快速接入指南（Android 连上远程 Kimi CLI）

1. **宿主机先跑起上游 CLI 和 Gateway**（一次性，3 分钟）：
   - 宿主机安装 Kimi CLI 并运行 `kimi web`（默认 `127.0.0.1:58627`，只绑本机回环）；
   - 按 [`kimimi-gateway` README 的快速接入指南](https://github.com/simiooo/kimimi-gateway#一30-秒快速接入指南最短路径跑通) 安装并启动 `kimimi-gateway`（支持 Linux systemd `--user`、macOS launchd、Windows 自启动，内置 `/healthz` Liveness、`/readyz` Readiness、`/metrics` Prometheus 与 `sd_notify` 云原生接口）。
   - 在宿主机执行 `curl -fsS http://127.0.0.1:18800/readyz` 确认返回 `{"status":"ready",...}`。

2. **下载并安装 APK**：
   - 现代安卓手机 / 平板（推荐）：下载 `kimimi-client_<版本>_android-arm64-v8a.apk`
   - 模拟器或 x86 平板：下载 `..._android-x86_64.apk`
   - 可用 Release 里的 `SHA256SUMS.txt` 校验安装包完整性。安卓系统提示「未知来源应用」时允许本次安装即可。**自 `0.2.0-alpha.5` 起所有 Release 包统一使用固定发布密钥签名**（证书 SHA-256 指纹 `b339c9bf24aaa5f92310d2177daf37e370e16aced5c74cbf91b3e684059a97d0`），后续版本可直接覆盖安装。`0.2.0-alpha.4` 及更早内测包是每次 CI 临时生成的 debug 密钥签名，不同版本签名不同：从 `≤0.2.0-alpha.4` 升级到新版**需先卸载一次再安装**（卸载会删除本机未同步草稿，请先确认草稿已发出或已备份），升级过一次后就不会再遇到。

   - **Onboarding 会不会重装/更新都来一次**：完成状态存在本机 App 的本地设置表（key `onboarding_completed_v1`）。同一签名直接覆盖安装新版本**不会**清掉该标记、不会再弹引导；卸载重装或清除应用数据会删掉它，重新安装后会出现一次（完成或跳过后即不再出现）。第 2 步连接页已改为灰画布（`#F5F5F5`）+ 悬浮白圆返回钮 + 三张等高紧凑方式卡（选中淡蓝无边框填充）+ 白卡承载输入区：粘贴方式支持直接在输入框粘贴/输入链接与一键读剪贴板，扫码方式去掉灰框套娃，手动输入框白/灰层次清晰且保留严格 IPv4 校验，连接按钮可用时为实心 KMBlue 蓝白字、不可用时为中性浅灰，进度点严格居中。
3. **首次打开 App 按引导连接（可左右滑动的两幕引导，不重复选方式）**：
   - 第 1 幕欢迎页（只有一个干净主按钮，可点右上角「跳过」或左右滑动）→ 第 2 幕连接页：顶部三张紧凑**连接方式卡**（扫一扫 / 粘贴链接 / 手动输入，扫终端初始化码或 `pair` 配对码可免输密钥），选中方式直接在**同一屏下方**显示输入区和设备预览卡，填好后直接点底部「连接」一步完成（不再有「下一步」与重复方式分段器）。全程支持左右手势滑动，两个圆点也可点击跳页。
   - **手动输地址自动补全与实时校验**：输入 `192.168.x.x` 会自动补全为 `http://192.168.x.x:18800`（显式 `https://` 不加默认端口、自动剥多余尾部 `/api/v1`），下方实时预览完整地址并自动探测连通状态（转圈 → 绿色对勾 / 失败重试图标）；若只输了半截 IP（如 `192.168`）会显示红色错误提示并禁用「连接」按钮，下方卡片带「预览」标签且右侧状态灯只反映真实探测结果（未验证 / 检测中 / 连接正常 / 连不上），不再用常亮绿点误导。
   - **首次初始化融入统一认证**：连上电脑后若尚未登录，直接进入**同一个认证页**（顶部「登录 / 初始化 / 邀请」分段切换，不跳多个登录分支）。电脑首次启动且未初始化时会自动切到「初始化」，只需填电脑屏幕上显示的 **8 位初始化码**（形如 `K7M9-2Q4X`，不区分大小写、可不带短横线，也可扫码自动填入）并设置管理员用户名密码。认证完成（或点「跳过 / 先看看」）后默认进入**项目列表页**：所有页面为 Muse 风格灰底（`#F2F3F5`）+ 白色无边框超大连续圆角（`RoundedSuperellipseBorder` squircle）容器，顶栏改为悬浮圆形/胶囊按钮且去掉顶栏标题。全局 Tab 切换（添加电脑导入方式、协同/直连模式、项目成员、网关管理、子代理详情等）统一为滑块滑动分段组件 `SpringSegmented`；BottomSheet 统一关闭自动把手避免双横条。设置页底部显示由 `package_info_plus` 读取的真实版本号（不再硬编码）。底部 Material 3 Expressive Floating Toolbar（`M3FloatingToolbar`）居中胶囊（`elevation: 0` 配极轻柔阴影）切换「项目 / 电脑 / 设置」3 个 Tab，内容直接延伸到悬浮栏下方滚动，无悬浮按钮页不空留顶栏高度，右侧悬浮铃铛按钮带未读角标，点击进入 Muse 排版「通知页」（点开某条通知或点「全部已读」会立即更新角标并把已读状态持久化到本机，重启 App 也不回跳）。**实时通知已接通**：App 会为每台已配置的电脑保持一条轻量通知 WebSocket（复用 `session_summary.updated` 广播，无需逐个打开会话），当会话出现**权限请求/提问、后台任务或轮次完成、运行出错或中断**时——App 在前台会在屏幕顶部浮出无边框白卡提醒（点开直达对应会话并标为已读），App 在后台/锁屏时通过系统通知栏推送本地通知（Android 13+ 首次在后台提醒前请求通知权限，点击系统通知经深链拉起 App 跳到对应会话；Linux/Web/测试环境自动使用空实现）。更新说明：实时系统通知要求电脑端 Gateway 保持连接且 App 未被系统彻底杀掉后台。项目卡默认折叠只显示标题（点标题或右侧折叠钮展开内联会话：标题省略号、自然间隔时间「5 分钟前 / 昨天」、运行中 loading 转圈，右侧 `...` 菜单含编辑/成员/归档/查看全部会话）；「已归档」入口移至设置页菜单组，点进独立已归档列表可恢复项目；新增「权限规则说明」三级视图（实例/项目/会话，按 Gateway 真实 ACL 规则推导当前读写与成员管理权限），入口在电脑详情、项目菜单与会话相关入口。电脑卡只显示名称、网络与认证三态状态，点击进入该电脑详情管理页进行重连/编辑/登录/登出/维护管理/删除，不设全局「当前电脑」，「+」添加电脑悬浮在右上角；Gateway 会在探测接口提供不含主机敏感信息的默认实例名（如 `松风书房·A3F9`），未自定义名称时自动采用。旧的 `/inbox` 路径会自动重定向到 `/projects`。

   - **管理员账号管理与账号认证归属**：登录、退出登录、修改密码、账号管理统一放在**每台电脑的详情管理页**（按该电脑实例隔离，不再混在全局设置里），电脑列表与详情用合并三态文案「未连接 / 已连接 · 未认证 / 已连接 · 已认证」展示连接与认证状态。系统管理员在该电脑详情页点「账号管理」进入账号列表（`/settings/accounts?hostId=...`），可按 Muse 白卡规范管理这台电脑上的账号：新建成员/管理员账号、重置密码、提升/取消管理员、停用/启用账号（服务端内置最后一名可用管理员保护与禁止停用本人保护），以及创建/撤销邀请码并一键复制邀请码或扫码邀请链接；非管理员访问后端接口会被 403 拒绝。设置页「修改密码」现已接通自助改密接口（`/api/v1/auth/change-password`），改密成功后服务端吊销全部登录会话，App 自动清理本机凭据并跳到统一认证页，用新密码重新登录即可。

   - **两种扫码方式都已打通**：① **App 内扫码**（选「扫码连接」后点扫一扫）：同时识别 `kimiapp://` 邀请/初始化深链、`http://<电脑IP>:<端口>/connect#...` 终端二维码链接和普通地址，识别后直接跳到统一认证的「邀请」或「初始化」并自动填好参数；② **手机系统相机扫码**：扫终端二维码会打开 Gateway 自带的双语连接网页（`http://<IP>:<端口>/connect#...`，密钥只留在浏览器本地 fragment 不上传），点页面「打开 kimimi App」按钮即可拉起 App 自动填入（App 已注册 `kimiapp://`/`kimi-gateway://` intent-filter 与原生深链转发，冷启动和热启动都会处理）。
---

## 二、安装与使用详细指南

### 2.1 Android 真机 / 平板安装方式

**方式 A：直接从手机浏览器下载安装**
打开 Releases 页面，下载 APK 后点安装，按系统提示允许「安装未知应用」权限。手机架构查看：一般在系统「关于本机」可见 arm64，或装个 CPU 信息工具看 `arm64-v8a`。

**方式 B：电脑通过 `adb` 侧载（适合开发调试，保留已装数据覆盖升级）**
```bash
# 先把 Release APK 下载到电脑，确认 sha256 后：
adb devices                      # 确认手机已开启 USB 调试并被识别
adb install -r kimimi-client_<版本>_android-arm64-v8a.apk
```
注意：如果之前装的是 `0.2.0-alpha.4` 或更早的临时 debug 签名包，`adb install -r` 会报 `INSTALL_FAILED_UPDATE_INCOMPATIBLE`（MIUI 安装器显示「安装失败(-7)：与已安装应用签名不同」）。请先确认该手机上**没有未同步的本地草稿**（本地草稿存在 App 私有 SQLite 中，卸载 App 会一并删除），确认后再 `adb uninstall io.github.simiooo.kimi_client` 然后重新 `adb install`。

### 2.2 连接模式说明
- **协同网关模式（推荐，多用户协作默认）**：App 连接 `kimimi-gateway` 地址。支持多账号三级权限（用户/项目/会话 ACL）、多人共享草稿光标、实时在线成员、成员锁可见性、River 后台可靠投递（手机进电梯断网网关也继续帮你投递已受理消息）、Hook 自愈恢复、服务诊断与管理。
- **直连模式（个人临时调试）**：直接填 `kap-server` 的地址和 bearer token（`http://127.0.0.1:58627` + token，或经端口转发暴露）。无需额外部署 Gateway，但多人 ACL、共享光标、跨设备未读同步、服务端自动重投等网关增强能力在直连模式下会按 `capabilities` 降级或隐藏。直连模式请只在可信网络或隧道里使用。

### 2.3 多主机与多文件夹项目使用要点
- **无「当前电脑」抽象，多实例同时管理**：在底部「电脑」标签页可添加多台 `kimimi-gateway` 或直连 `kap-server`（不同电脑/NAS/云主机），每台电脑有各自独立的运行时连接、登录会话（按 `hostId` 参数化的 `HostApiClient`/`SessionCommandPort`/`AuthSessionManager`）、凭据存储键与本地缓存键（`host_id` 隔离），可同时保持连接并并发接收各台会话/审批/完成通知；「项目」页并发聚合所有协同电脑的项目并按电脑分组展示（部分电脑离线或未登录只影响该分组，不拖垮其它电脑），项目的新建/编辑/目录浏览/成员/归档/恢复与项目内会话列表全部绑定项目所属 `hostId`，路由 URL（`/session/:id`、`/session/new`、`/projects/:ws/sessions`）显式携带 `hostId`，深链跳转不再切换全局激活电脑。新建项目时若有多台电脑会弹出电脑选择器，选定哪台就浏览哪台的目录。局域网地址与公网地址可给同一台电脑配置双线路（Gateway 核对 `gateway_instance_id` 一致防误连）。
- **账号认证 30 天滑动续期与弱网安全刷新**：Gateway 签发 15 分钟 access token 与 30 天滑动 refresh token（每次刷新自动顺延 30 天），客户端在 token 过期 401、WS 鉴权关闭或启动恢复时自动调 `/api/v1/auth/refresh` 轮换并持久化新 token 对；所有刷新入口（HTTP、WS、启动恢复）按 `hostId` 单飞去重并发刷新，持久化先写 refresh token 再写 access token 防中断错配。弱网超时/断网/5xx 刷新失败**不会**清除本地 token 或踢用户下线，仅服务端明确 401/401xx 才清理该电脑凭据（本地草稿/附件/outbox 永不删）。配合 Gateway `0.2.0-alpha.10+` 的 60 秒幂等重放宽限窗口（同一旧 refresh token 60 秒内重放返回同一轮换结果、不触发复用吊销，超期复用或登出后重放仍按安全策略拒绝），弱网丢响应重试也不会把全部设备踢下线。每台电脑详情的「立即重连/刷新」会真正拉起未启动的运行时与 socket 并清除鉴权冷却。项目页采用多层刷新保证始终接近最新状态：订阅各电脑实时会话摘要推送（`summaryUpdates`）、重连事件与通知未读变化防抖静默刷新，前台每 15 秒后台静默轮询（不闪进度条、不清空已有内容、失败不闪错误横幅），从子路由返回（`RouteObserver.didPopNext` / 可见性恢复）与 App 回前台立即刷新，已展开项目的内联会话同步刷新，空态/报错态也支持下拉刷新，退后台自动暂停轮询与事件定时器省电；项目列表通过 Riverpod 订阅各电脑的连接/认证状态摘要：登录成功、切换账号或退出登录后自动清除旧错误态并用新凭据重拉（401 未认证时立即清空旧缓存项目不串号），无需切 Tab 或手动点重试。
- **会话体验增强**：`/` 斜杠命令面板以 `Wrap` 流式同时展示多个友好中文候选（内置命令互斥校验拦截并提示，技能可多选且 chips 流式换行）；项目会话列表改为灰底白卡信息流（去掉 tag 筛选行、项目名紧贴返回按钮旁、新建入口移至右上角）；Markdown 图片支持鉴权接口/同源/跨域（不携 Bearer）/本地预览票据加载，默认下采样压缩解码与淡入过渡展示缩略图、点击查看原图全屏缩放、失败紧凑小卡可重试；会话历史滚动位置按条目锚点序列化到本地 `user_local_settings` 并在重进/切回/重启时精确恢复（在底部则跟随最新，阅读中部则不被新消息拉走）。
- **项目多文件夹**：新建/编辑项目时可以浏览宿主目录选择主目录 `root` 和多个附加目录 `additional_dirs`（有目录根白名单保护，未认领的 TUI 私人项目默认只有 admin 可见）。老会话的工作目录 `cwd` 以创建时为准不会静默漂移。
- **中英文双语（跟随系统或手动切换）**：界面文案、引导页、按钮、状态、错误提示与本地草稿交互均支持简体中文与 English。默认跟随手机系统语言（中文系统进中文、其它系统默认进英文），也可在「设置 → 外观 → 语言」里选择「跟随系统 / 简体中文 / English」，选择持久化保存在本机、切换后界面立即生效（杀进程重开保留）；API 请求同步发送 `Accept-Language` 以获取对应语言的网关错误提示。
- **草稿跨进程与跨会话保留**：每个会话（含还没发出的「新建会话草稿」和侧聊）的输入框文本、图片/文件附件、命令 chip、`@` 引用、模型与 thinking 预选都会落本地 SQLite + Yjs 快照。打字不发送切去别的会话再切回来、甚至杀掉 App 重开，内容都在。

### 2.4 开发者本地运行与测试

```bash
export PATH=/home/simooo/.local/bin:/home/simooo/.local/node/bin:/mnt/ci-cache/tools/flutter/bin:$PATH
export PUB_HOSTED_URL=https://mirrors.tuna.tsinghua.edu.cn/dart-pub
export FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter
export TMPDIR=/tmp PUB_CACHE=/mnt/ci-cache/kimi-pub-cache GRADLE_USER_HOME=/mnt/game/kimi-build/gradle

flutter pub get
flutter analyze
flutter test
(cd packages/kimi_protocol && dart test)
```

（本地构建机 `GRADLE_USER_HOME` 下 `init.d/china-mirrors.gradle` 负责把本机 Maven 拉取映射到阿里云国内源；受控 `android/` 文件保持官方标准源供 GitHub Actions 高速构建。）

契约快照在 `contracts/`，从同级 `gateway` 目录同步：`bash scripts/sync-contracts.sh`。

---

## 三、给 Agent 用的接入与联调指南（可直接复制整段交给 AI Agent）

把下面 `markdown` 代码块复制发给你的 AI 助手，让它帮你把「宿主机 Gateway（含自启动与云原生探针）+ 手机/平板 APK 安装与连接」一次性配好并联调通过：

````markdown
# 任务：帮我完成 kimimi-client（手机/平板 App）接入 kimimi-gateway 的全套联调

请帮我检查并配置好宿主机上的 `kimi web` + `kimimi-gateway`（含开机自启动与云原生探针验收），并在我的 Android 手机/平板（或模拟器）上安装 `kimimi-client` APK，最后指导或替我完成添加主机连接与一次最小联通验收。

## 已知背景（两仓库与已实现能力）
- 客户端仓库：`https://github.com/simiooo/kimimi-client`（Releases 提供 Android APK 与 `SHA256SUMS.txt`）。
- 网关仓库：`https://github.com/simiooo/kimimi-gateway`（Releases 提供 Linux/macOS 多架构静态二进制包，内含 systemd `--user` unit 模板与配置示例）。
- **Gateway 已实现云原生探针与自愈机制**（请用它们做安装健康门禁，不要自己造别的检测方式）：
  - `GET /healthz`：Liveness 存活探针（200）；
  - `GET /readyz`：Readiness 就绪探针（真实 DB ping + 迁移状态，就绪 200、未就绪 503）；
  - `GET /metrics`：Prometheus 指标端点（200，含 `kimimi_gateway_http_requests_total` 与 Go 进程指标）；
  - `sd_notify`：Linux 下向 systemd 发送 `READY=1`、`STOPPING=1` 与 watchdog 心跳 `WATCHDOG=1`（配 `Type=notify` + `WatchdogSec` + `Restart=always` 可实现 systemd 自动拉起自愈）；
  - 数据目录 `flock` 单实例锁（防两个 Gateway 同时写同一数据库）。

## 执行步骤

### 第 1 步：宿主机准备与 Gateway 自启动服务
1. 确认宿主机（可以是本机，也可以是我指定的远程 Linux 主机）已有 `kimi` CLI；启动 `kimi web` 并保持在 `127.0.0.1` 回环监听（默认 58627），**绝不把 `kimi web` 直接绑定 `0.0.0.0` 或暴露公网**。
2. 按 `kimimi-gateway` 仓库 README 安装对应平台 Release 二进制（**必须先用 `SHA256SUMS.txt` 校验 sha256**），并安装**对应操作系统的自启动服务**：
   - Linux：用户级 `systemd --user`（`Type=notify` + `Restart=always` + `WatchdogSec`），执行 `systemctl --user enable --now kimimi-gateway` 和 `loginctl enable-linger "$USER"`，确认 `is-enabled` 为 `enabled`、`is-active` 为 `active`；
   - macOS：`launchd` LaunchAgent（`RunAtLoad=true`、`KeepAlive=true`）；
   - Windows：`schtasks` 登录自启任务并 `schtasks /Run`。
3. 验证三个探针全通：`/healthz` 200、`/readyz` 200、`/metrics` 200，以及 `GET /api/v1/gateway/info` 能返回 `gateway_instance_id`。未全部通过前不要继续装 App，先修到通过。
4. 若还没创建账号（`GET /api/v1/auth/bootstrap-status` 返回 `data.needs_bootstrap == true`）：Gateway `serve` 的标准输出会打印手机连接地址、8 位短初始化码与终端二维码（该码 0600 保存在 `<data_dir>/bootstrap_token`）。可用该码调用 `POST /api/v1/auth/bootstrap` 创建管理员，或让我直接在手机 App 引导页扫描终端二维码/手输 8 位码完成初始化（**不要在聊天里明文打印密码**，把账号密码单独安全地告诉我），并验证 `POST /api/v1/auth/login` 返回 200。若需生成配对邀请，执行 `kimimi-gateway pair --config <配置文件>`（默认打印人类可读配对卡与二维码，脚本解析时加 `--json` 获取 `pair_url`/`code`/`base_url`）。

### 第 2 步：打通手机到 Gateway 的网络路径（安全优先）
1. 如果手机和宿主机在同一局域网：确认 Gateway `listen_addr` 允许局域网访问（如 `0.0.0.0:18800`）且系统防火墙放行 18800 端口（只放行局域网网段优先）；从手机侧或同网段另一设备执行 `curl http://<宿主机局域网IP>:18800/readyz` 确认返回 200。
2. 如果手机在外地 / 蜂窝网络：帮我用 HTTPS 反向代理（Nginx/Caddy，开启 WS Upgrade 支持，参考方案配置 `proxy_buffering off` 与长 `proxy_read_timeout`）或安全的隧道/内网穿透域名对外提供 HTTPS 入口；**不要把无 TLS 的 18800 明文 HTTP 直接映射到公网**，也不要用 frp 把上游 58627 暴露出去。

### 第 3 步：下载并在 Android 设备安装 `kimimi-client` APK
1. 从 `https://api.github.com/repos/simiooo/kimimi-client/releases` 获取最新 Release 资产列表，下载适合我设备的 APK（真机优先 `android-arm64-v8a.apk`）以及 `SHA256SUMS.txt`。
2. 执行 sha256 校验（`sha256sum -c` 或 `shasum -a 256` 对比一致）后再安装。
3. 若我通过 USB 连着手机/模拟器且开了调试：用 `adb devices` 确认设备在线后执行 `adb install -r <apk路径>`。若报签名冲突（`INSTALL_FAILED_UPDATE_INCOMPATIBLE`），**先停下来问我确认该手机本地没有未发送草稿**（卸载会删掉本机草稿 SQLite），我同意后再卸载重装。若没有连 adb 设备，把 APK 文件路径或 Release 下载链接给我，告诉我手机上点安装的步骤。

### 第 4 步：联通验证与交付
1. 帮我确认手机连接所需信息：① 手机连接地址（优先让 App 自动补全，如 `192.168.x.x` 会自动补成 `http://192.168.x.x:18800`，也可直接给完整 `http://...` 或 `https://...`）；② 首次未初始化时用 8 位初始化码在统一认证页「初始化」里设置管理员，已有账号直接登录，或用 `pair` 邀请链接/二维码注册。
2. 在命令行用一次性临时变量（不回显密码/token 到聊天）做一次模拟 App 请求验证：登录拿 token → 带 `Authorization: Bearer <token>` 请求 `/api/v1/auth/me` 确认返回当前用户 → 确认 `/readyz` 仍为 200。
3. 给我一份简短总结：Gateway 服务状态与探针结果、手机应填的 Host 地址、首次进入 App 后的三步操作建议（添加主机 → 选项目 → 新建会话发消息）、后续升级 APK 与 Gateway 的方法。

## 安全红线
- 不打印或泄露 token、`bootstrap_token`、密码或私钥；不把本地 `kimi web` 的 `server.token` 发到外部服务；
- Gateway 默认 `tenancy.unclaimed_policy: admin_only` 保持不变（保护 TUI 私人会话），不随意改为 `open`；
- 不碰宿主机上已有的其他无关服务、数据库或容器。
````

---

## 四、GitHub Actions CI 与发包说明

- 推送 `main` 自动运行 `CI`：使用 `subosito/flutter-action`（带 Flutter SDK 与 pub 缓存）执行 `packages/kimi_protocol` 纯 Dart 分析与测试、`flutter analyze` 和 `flutter test`。
- 推 tag `v...` 或在 Actions 手动运行 `Release`：先跑测试门禁，再用 `gradle/actions/setup-gradle` 缓存构建 Android Release APK（`arm64-v8a`、`armeabi-v7a` 和 `x86_64`），自动发布到 GitHub Releases 并附 `SHA256SUMS.txt`。
- Android 构建配置：`compileSdk = 37`（适配新版 AndroidX 插件要求），已启用 core library desugaring 支持本地通知插件。
