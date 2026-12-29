# 冻结契约快照

本目录是 `kimimi-gateway` 仓库 `protocol/openapi.yaml` 与 `protocol/ws-protocol.schema.json` 的冻结快照，供客户端模型实现与契约一致性测试离线/在 GitHub Actions 上自包含使用。

从同级 gateway 工作区刷新快照：`bash scripts/sync-contracts.sh`（默认读取 `../gateway/protocol/` 或 `GATEWAY_PROTOCOL_DIR` 指定的目录）。
