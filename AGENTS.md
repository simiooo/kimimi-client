# kimi-client 项目协作铁律（Flutter 手机 / 平板协同客户端）

本仓库是 Kimi CLI 远程客户端 Flutter 应用（手机 + 平板），GitHub 远端为 `https://github.com/simiooo/kimimi-client`（本地主目录 `/home/simooo/kimimi/client`）。Gateway 是独立仓库 `kimimi-gateway`（本地 `/home/simooo/kimimi/gateway`），两仓各自独立 git 历史，不混用分支。

## 设计与契约单一事实来源
- 总体方案：本仓 `docs/PLAN.md`（v1.5 快照，主母本在 `/home/simooo/kimimi/docs/PLAN.md`），重点阅读 §4、§5、§6、§7、§9、§15、§17、§20、§21、§22.15 与 **§22.17（StrictMode/CRDT 实测铁律）**。
- Gateway 接口契约真源：`/home/simooo/kimimi/gateway/protocol/openapi.yaml` 与 WS schema（已冻结版本）。
- 上游协议参考源码（只读，绝不修改）：`/home/simooo/kimimi/reference/kimi-code`。
- `packages/kimi_protocol/`（协议模型、`wireCodec` mention 编解码、`SessionCommandPort` 接口）是跨 feature 共享契约，由指定契约工单或 CTO 修改；feature Builder 只读并依赖它，发现字段缺口写进汇报由 CTO 统一修订，禁止各 feature 私自定义同名重复 DTO。

## 冒险岛式多 Agent 工作流
1. CTO 拆单、冻结 `packages/kimi_protocol` 接口与核心基础设施接口（drift DB / `SessionCommandPort` / `HostClientScope`），分配目录所有权；Builder 在独立 worktree（`/mnt/game/kimi-wt/client/<ticket>`，分支 `feat/<ticket>`）开发。
2. **目录与文件所有权**：Builder 只写自己工单分配的目录（如 `lib/features/projects/**` 或 `lib/core/sync/**`）。公共装配点 `lib/main.dart`、`lib/app/` 路由表、根 `pubspec.yaml` 归 CTO 或指定基座工单；feature 模块对外暴露页面 Widget 与 Riverpod provider，不私自改 `main.dart` 或他人目录。生成文件（`*.g.dart`、`*.freezed.dart`）只由该文件的 Owner 工单运行 `build_runner` 生成并提交，避免跨工单互相覆盖。
3. **提交纪律**：显式 `git add <具体文件>` 后本地 commit（含生成的 `.g.dart` 等源码生成物，**绝不提交 `.dart_tool/` 或 `build/`**）；不加 `Co-authored-by`；严禁 `git stash`、`git reset --hard`、`git checkout --`、`git add -A`、force push、push tag；未经 CTO/用户明确指令不 push 远端。
4. **台账与 Nuto**：`governance/tasks.json` 仅 CTO 更新；Nuto 命令前设 `export SQ_PARTNER_SLOT=<role>` 并带 `--agent-name <role>`（如 `fl-protocol`、`fl-infra`、`fl-chat`、`fl-tenant`、`fl-qa`），绝不共写 `.nuto/partner`。

## 构建机环境与资源红线（fedora-desktop）
- **根盘 `/` 只剩约 10GB 空闲**：所有工具缓存与临时文件走大盘。每条构建/测试命令前统一：
  `export PATH=/home/simooo/.local/bin:/home/simooo/.local/node/bin:/mnt/ci-cache/tools/flutter/bin:$PATH TMPDIR=/mnt/game/kimi-build/tmp PUB_CACHE=/mnt/ci-cache/kimi-pub-cache GRADLE_USER_HOME=/mnt/ci-cache/kimi-build/gradle`
- Flutter SDK 3.50.4 安装在 `/mnt/ci-cache/tools/flutter`。本机当前**未安装 Android SDK**，因此 M0/M1 默认用 `flutter pub get`、`flutter analyze`、`flutter test`（以及纯 Dart 包 `dart test`）验收；APK/iOS 打包与真机安装待工具链补齐后进行，不虚报「已打包」。
- 测试绝不发起真实付费 LLM 调用；网络测试一律使用 mock server / faux provider；UI 测试用 `flutter_test` 与条件 pump（禁止无上限固定 `pump(Duration)` 掩盖异步泄漏，异步等待用 `pump` 有限步或完成信号）。

## StrictMode 与 CRDT 实测铁律（PLAN §22.17，违反会导致静默丢草稿/竞态）
1. **副作用不进 `build()`**：不在 `build()` 或会被 `ref.watch` 重建的 `FutureProvider` 里发 POST/PUT 等写请求。写操作放 `Notifier` 方法由 UI `ref.read` 调用；每个 `await` 后改状态前检查 `mounted` / `ref.mounted`。
2. **幂等键生命周期**：`prompt_id` 与 `Idempotency-Key` 在用户手势创建 `CommandRequest` 时生成一次并持久化到 `local_outbox`；**Dio 重试拦截器与 `retry()` 闭包里严禁新建 ULID 作幂等键**。发送按钮用第一个 `await` 之前的同步闩锁防连点。
3. **CRDT `yjs_dart` 五条铁律**：
   - 包 `yjs_dart: ^1.1.15`，import `package:yjs_dart/yjs_dart.dart`（不存在 `yjs` 包）；`transact((tr) { ... }, origin)`，无 `replace` 方法用 `delete`+`insert`；`YMap` 用 `has`；`YArray` 用 `toArray()`；销毁用 `doc.destroy()`。
   - 任何 `applyUpdate`/回放前必须先调统一工厂 `createComposerDoc()` 预建 `text`、`attachment_order`、`attachments`、`command_state`、`meta` 五个共享类型。
   - `doc.on('update', listener)` 的 listener 必须写成 `(Uint8List u, Object? origin, [Object? d, Object? tr])` 4 参数兼容签名（1–2 必选形参会被 `Observable` 吞异常导致 **0 回调**），且函数体内部自己 `try/catch`、绝不做 `await`（只同步入内存队列交串行写库器）。
   - 快照 compact 必须在同一串行队列与同一写事务内「先查 `maxSeq` → 同步导出快照 → `DELETE ... AND seq <= maxSeq`」，严禁清空全部增量行。
   - `Awareness` 有内部周期 Timer，关闭时随 `DraftSession` 引用计数归零与宽限期后调用 `doc.destroy()` 释放；Widget 各自持有自己的 `TextEditingController`，绝不跨路由共享 controller 并由一方 dispose。
4. **取消与资源**：并发共享 GET 合并不共享外部 `CancelToken`（内部独立 token，引用计数归零才取消）；订阅句柄（`SubscriptionHandle`）与 `StreamSubscription`/`Timer` 都在 `dispose`/`ref.onDispose` 配对清理；全局 drift DB 实例绝不随单个 Host 移除而 close。
5. **双命令适配**：UI 只调 `SessionCommandPort`，由 `GatewayCommandAdapter` / `DirectKapCommandAdapter` 分别映射 Gateway 自定义接口与上游原生接口；**绝不把 `{mode, turn_id, base_queue_rev}` 等 Gateway 自定义字段直接发给裸上游**（上游 Zod 非 strict 会静默剥离导致全量克隆等错执行）。

## 产品交互与文案红线（用户新增产品要求，最高优先级之一）
- **去技术黑话**：普通用户可见文案与 hint 中禁止出现 `Host`、`Gateway`、`Token`、`baseUrl`、`URL`、`ACL`、`CRDT`、`上游` 等技术词；用「电脑/设备」「连接地址」「连接密钥」「本机网络」等人话与图标表达。
- **少文案、图标化与 UI 节奏**：用图标、图形、空间和动效引导而非成段解释；列表遵循「重复模式 + 偶尔的差异」（Bento 强调卡与常规卡交替）。优先复用 `lib/app/ui/kimimi_ui_kit.dart`（`PressableScale`、`SpringSegmented`、`IconPillAction`、`RhythmBentoGrid`、`FluidExpand`、`StatusBreathDot`、`StaggerIn`、`GentleSheet`）。
- **减少真实写入**：每屏探索/筛选/排序/预览先在本地完成，只在流程末尾一次确认写入；把手动连接的长链路表单收敛为「扫码/粘贴/手动极简输入 → 本地预览设备卡 → 一次连接」。
- **首启流程**：首次启动进入 `lib/features/onboarding/` 的 `OnboardingFlowPage`（完成状态持久化在本地设置表），完成后默认落在「项目」列表页（`/projects`）；不设聚合收件箱页，底部主导航为「项目 / 电脑 / 设置」3 个 Tab（悬浮栏右侧另有通知铃铛入口 `/notifications`）。视觉遵循 Muse 风：灰底白容器、连续曲率超椭圆超大圆角（`RoundedSuperellipseBorder`）、容器与输入框无外边框、悬浮无标题顶栏。

## 测试与汇报
- 提交前跑 `dart format` 覆盖改动文件、`flutter analyze`（相关范围或全仓）与 `flutter test`（或纯 Dart 包 `dart test`）。
- 子代理汇报严格 4 项：① 改动文件清单；② 实跑命令与真实结果（贴关键输出，未通过如实报）；③ 契约/接口修订建议；④ 阻塞或风险。

## 中国软件源与镜像（强制统一）
- **Dart pub**：`PUB_HOSTED_URL=https://mirrors.tuna.tsinghua.edu.cn/dart-pub`（已实测元数据与 tar 包归档全部走 TUNA 国内域名下载成功；不要用 `pub.flutter-io.cn`（归档指向 525 故障域）或腾讯云 dart-pub（`archive_url` 回指 `pub.dev`））。Makefile 已强制导出。
- **Flutter SDK/engine**：`FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter`（实测腾讯云完整可用，`flutter precache` 3.8s 通过；`storage.flutter-io.cn` 当前返回 525）。`pubspec.yaml` 里**不要使用 git 依赖**（避免跨境 git clone），只使用 hosted 版本依赖。
- **npm**：`https://registry.npmmirror.com`（已写 `~/.npmrc` 与仓库 `.npmrc`）；Go 工具脚本用 `GOPROXY=https://goproxy.cn,direct`。
- **Android / Gradle / Maven**：受控仓库文件（`android/`）保持官方标准源（`google()`、`mavenCentral()`、官方 `services.gradle.org` wrapper），供 GitHub Actions 高速构建；**本机构建的国内 Maven 镜像统一由机器级 init 脚本 `/mnt/ci-cache/kimi-build/gradle/init.d/china-mirrors.gradle` 负责**（`env-client.sh` 与 `Makefile` 已把 `GRADLE_USER_HOME` 指向 `/mnt/ci-cache/kimi-build/gradle`，且 `~/.gradle` 软链到同一目录，本地运行 Gradle 自动加载阿里云镜像，不把国内 URL 写进受控仓库文件）。Flutter 构建产物与包缓存也统一放 `/mnt/ci-cache`：`client/build` 软链至 `/mnt/ci-cache/flutter-build/client`，`PUB_CACHE=/mnt/ci-cache/kimi-pub-cache` 且 `~/.pub-cache` 软链至该目录。
- **Docker 基础镜像**：统一经国内镜像前缀（默认 `docker.m.daocloud.io`），容器内 apt 源改 `mirrors.tuna.tsinghua.edu.cn`、npm 源改 `registry.npmmirror.com`、pub 源设 TUNA。

## 子代理模型与并发约束（用户指定）
- 子代理主用 **StepFun 国际版 DeepSeek**：调用 `Agent` 时**省略 `model` 参数**（自动绑定 `StepFun/deepseek-v4.1-flash`）。若 StepFun 不可用，新开子代理传 `model: "Alibaba/deepseek-v4.1-flash-1214"`（阿里 CN DeepSeek V4.1 Flash 1214；`resume` 不能换模型）。
- 首版暂不依赖 `pdfrx`（其 `pdfium_dart` 原生构建钩子需要宿主机 clang 并下载 PDFium 二进制；且 PLAN §7.6 首版只做 MD/图片/源码三类一等预览）。后续加 PDF 预览须先配置 clang 与 PDFium 国内镜像再评估。

## GitHub Actions 中的软件源例外（用户明确指示）
- **本机构建机**所有 Go/Dart/npm/Flutter/Docker 依赖拉取继续强制中国镜像（`Makefile`、`/mnt/game/kimi-build/env-*.sh`、`~/.npmrc`、`go env`）。
- **GitHub Actions workflow 安装依赖不走中国镜像**（runner 在海外，跨境拉中国源极慢），统一用官方源与成熟 setup action 并开启大依赖缓存：Flutter 用 `subosito/flutter-action@v2.24.0`（`cache: true`、`pub-cache: "true"` 缓存 SDK 与 pub 包）、Go 用 `actions/setup-go@v5`（`cache: true`）、Android/Gradle 用 `actions/setup-java@v4` + `gradle/actions/setup-gradle@v4`（Gradle wrapper 与依赖缓存），并配置 `concurrency` 自动取消同分支过期 CI 运行。

## README 指南同步纪律
- 两仓 `README.md` 维护安装/使用指南、30 秒快速接入指南与可复制的 Agent 接入 Markdown 代码块指南；发布或合入影响安装/启动/探针/端点的功能时必须同步更新 README，且 README 中承诺的探针（`/healthz`、`/readyz`、`/metrics`）与 `sd_notify` 行为必须真实可用，禁止虚标。
