# kimimi-client

Kimi CLI 远程协同客户端（Flutter 手机 / 平板端）。支持多远程 Host（`kimimi-gateway` 协同模式与上游 `kap-server` 直连模式）、三级租户与 ACL 协作、Yjs CRDT 共享与个人持久草稿、流式对话与全折叠工具/思考渲染、Swarm 子 Agent 管理与队列协同。

- GitHub 仓库：`https://github.com/simiooo/kimimi-client`
- Release 下载（Android APK）：`https://github.com/simiooo/kimimi-client/releases`
- 总体设计方案：[`docs/PLAN.md`](docs/PLAN.md)（v1.5）
- 工程与协作铁律：[`AGENTS.md`](AGENTS.md)
- 配套网关仓库：`https://github.com/simiooo/kimimi-gateway`

## 下载安装 Android 测试包
从 Releases 页面下载：
- 现代手机/平板优先：`kimimi-client_<version>_android-arm64-v8a.apk`
- 不确定架构：`kimimi-client_<version>_android-universal.apk`

内部测试包使用 debug 密钥签名。若覆盖安装提示签名冲突，请先确认本地无未同步草稿后卸载旧版再装。

## 本地开发（全部走中国镜像）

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

契约快照位于 `contracts/`（来自 `kimimi-gateway/protocol/`）。从同级 gateway 目录刷新：`bash scripts/sync-contracts.sh`。

## 通过 GitHub Actions 发包
- 推送 `main` 自动跑 `CI`（分析 + 纯 Dart 包测试 + Flutter 测试）。
- 推 tag `v...` 或在 Actions 手动运行 `Release` 工作流会自动跑测试门禁并构建 arm64-v8a / armeabi-v7a / x86_64 / universal 四种 APK 发布到 GitHub Releases（附 `SHA256SUMS.txt`）。
