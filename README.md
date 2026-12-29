# kimi-client

Kimi CLI 远程协同客户端（Flutter 手机 / 平板端）。支持多远程 Host（Gateway 协同模式与上游 `kap-server` 直连模式）、三级租户与 ACL 协作、Yjs CRDT 共享与个人持久草稿、流式对话与全折叠工具/思考渲染、Swarm 子 Agent 管理与队列协同。

- 总体设计方案：[`docs/PLAN.md`](docs/PLAN.md)（v1.5）
- 工程与协作铁律：[`AGENTS.md`](AGENTS.md)
- 配套网关仓库：`https://github.com/simiooo/kimi-gateway`

## 开发快速开始

```bash
export PATH=/home/simooo/.local/bin:/home/simooo/.local/node/bin:/mnt/ci-cache/tools/flutter/bin:$PATH
export TMPDIR=/mnt/game/kimi-build/tmp PUB_CACHE=/mnt/ci-cache/kimi-pub-cache GRADLE_USER_HOME=/mnt/game/kimi-build/gradle
flutter pub get
flutter analyze
flutter test
```
