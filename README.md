# Kimimi（kimimi-client）

Kimi CLI 远程客户端（Flutter，手机与平板）。连接电脑上的 [`kimimi-gateway`](https://github.com/simiooo/kimimi-gateway)，随时随地查看项目、发消息、审批权限、多人协同与跟踪子代理任务；也支持直连本机 `kap-server`。

- 应用安装包（APK）：[GitHub Releases](https://github.com/simiooo/kimimi-client/releases)
- 电脑端网关下载与安装：[kimimi-gateway](https://github.com/simiooo/kimimi-gateway)
- 工程规范与协作约定：`AGENTS.md` ｜ 设计文档：`docs/PLAN.md`

## 功能概览

- **多电脑同时管理**：没有全局「当前电脑」，可同时添加多台电脑并保持连接。「项目」页按电脑分组聚合各台项目，一台离线不影响其它台浏览。
- **项目管理**：新建、编辑（先选目标电脑，再浏览该电脑目录，支持多个附加文件夹）、查看、成员管理、归档与恢复；项目卡片可展开查看内联会话并自动刷新状态。
- **会话与消息**：实时流式回复，思考、工具与活动记录默认折叠；支持图片默认压缩预览与点击原图查看、图片/附件上传、@ 引用文件、`/` 斜杠命令（友好名称与互斥提示）、排队/插队与撤回。
- **协同与草稿**：多人共享草稿实时同步（光标、在线成员、正在输入），草稿在个人/共享间切换；切会话再回来保留未发送文字与阅读滚动位置。
- **任务与模型**：Goal 与 Plan 模式、Swarm 子代理卡片/详情/停止、后台 Bash 任务与子代理运行时的呼吸灯悬浮入口；模型（优先显示名称）与思考等级选择、上下文占用查看、会话压缩与分叉。
- **账号与安全**：每台电脑独立的登录会话，30 天滑动续期自动刷新，弱网断线自动恢复；权限分实例、项目、会话三级；权限请求、任务完成或出错支持前台提醒与系统通知。

## 30 秒快速接入

1. **电脑端启动 `kimi web` 与 `kimimi-gateway`**：
   - 安装并启动方法见 [`kimimi-gateway` 安装指南](https://github.com/simiooo/kimimi-gateway#一30-秒快速接入指南最短路径跑通)（支持 Linux `systemd --user`、macOS launchd、Windows 自启动）。
   - 电脑防火墙放行网关端口（默认 `18800`）。在电脑上验证就绪探针：
     ```bash
     curl -fsS http://127.0.0.1:18800/readyz
     ```
2. **下载安装 APK**：
   - 现代手机/平板下载 `kimimi-client_<版本>_android-arm64-v8a.apk`（模拟器/x86 选 `android-x86_64.apk`）。
   - 可用 Release 中的 `SHA256SUMS.txt` 校验完整性。自 `0.2.0-alpha.5` 起所有版本固定签名，可互相覆盖升级且保留数据；`alpha.4` 及更早版本首次升级需先卸载（先备份草稿）。
   - App 内自更新：设置页底部点版本号进入「应用更新」（冷启动也会静默检查一次 GitHub 最新正式版）；按设备 ABI 自动选包，支持下载进度/取消与 `SHA256SUMS` 校验后再安装；Android 8+ 未允许「安装未知应用」时会跳转系统授权页并在返回后自动续装，也可在浏览器中打开 Release 页手动下载（手机需可访问 GitHub）。
3. **手机添加并登录电脑**：
   - 首次启动跟随引导（第二步也可点「跳过」），在「扫码连接 / 粘贴链接 / 手动输入」中任选一种：输 IP 会自动补全为 `http://192.168.x.x:18800`。
   - 手动输入账号密码、扫码或粘贴初始化/邀请链接后补全账号密码，均在引导第二步内一步完成登录并进入项目页，无需二次跳转。
4. **进入项目页选择项目**：点卡片展开会话、点「全部会话」进入列表或直接新建会话发消息。

## 日常使用说明

- **管理某台电脑**：进「电脑」页点该电脑卡片进详情，可重连、查看延迟与网络波动、编辑连接地址与密钥、进入实例维护后台。电脑管理界面将两套账户严格分开：**「Kimi 官方账户」**卡提供账户与套餐用量（OAuth 设备码登录、套餐 5 小时/每周/每月限额与重置倒计时、额度重置卡、空间切换、退出登录）和**「模型供应商」**管理（内置 `Kimi 订阅` 卡片与自定义供应商分离展示；供应商支持来源预设、API 协议、Base URL、模型 ID/上下文/显示名与模型高级配置（最大输出、思考等级、读图/读视频/动态加载工具）、「获取模型列表」及从 models.dev 目录快速拉取补全表单）；**「Gateway 账户」**卡管理连接这台电脑所用的 Gateway 登录态、修改密码、权限规则与 Gateway 成员/邀请。登录/退出 Kimi 官方账户会自动同步内置 `Kimi 订阅` 供应商并刷新会话内可选模型。
  - 远程修改供应商、OAuth 登录/退出及读取订阅用量需要当前登录的 Gateway 账户具备**管理员（admin）**权限；非管理员在入口会看到「仅管理员」标识。
  - 多管理员协同：通过 Gateway 连接时支持基于版本号（ETag/`If-Match`）的乐观并发控制，他人同时修改会弹出冲突合并选择（载入最新或保留当前输入强制覆盖），后台静默同步不会覆盖未保存的编辑；多个管理员发起 Kimi 登录默认共享同一未过期设备码流程。
  - Gateway 模式需 `kimimi-gateway >= 0.2.0-alpha.18` 以获得完整代理与并发保护；直连 `kimi web` 模式直接调用上游同名接口。models.dev 目录由电脑端上游服务拉取并内置离线快照兜底。 维护后台「概览」页底部提供**版本更新**入口（管理员可用）：电脑端网关以 `supervise` 托管模式启动时，可一键检查并在线更新网关；更新只短暂重启网关自身连接服务（约数秒），不中断 Kimi CLI 正在运行的任务，启动异常自动回滚原版本，重启断连期间界面会自动重连并恢复进度。
- **会话内操作**：点输入框左侧 `+` 可拍照、从相册选图（默认压缩至约 2048px）或上传文件；点模型名切换模型与思考等级；点右上角上下文指示环查看占用或手动压缩。
- **多窗口/多实例并行**：不同电脑下的同名工作区互不混淆；会话与新建会话链接都明确归属某台电脑。

## 常见问题

- **添加电脑连不上**：确认手机与电脑在同一局域网（或外网已用 HTTPS 反代），电脑网关监听地址允许外部访问（如 `0.0.0.0:18800`）且防火墙放行 `18800`。若连接状态页按钮没反应，请升级到最新 APK。
- **电脑卡片显示「已连接未认证」**：到这台电脑的详情页点登录，登录后项目页会自动刷新，无需切 Tab。
- **图片提示「不在可访问目录内」**：Gateway 预览只放行项目目录和 `allowed_parent_roots` 内的文件。让 Kimi 把图片保存到项目目录里即可显示，或在电脑端 `config.yaml` 的 `projects.allowed_parent_roots` 加上对应目录后重启网关。
- **后台收不到系统通知**：Android 13+ 需允许通知权限，并避免系统彻底清理 App 后台；电脑端 Gateway 需保持运行。

## 给 AI Agent 的接入指南

把下面代码块整段发给宿主机上的 AI Agent，让它帮你检查/安装网关、配置自启动并完成手机接入验收。提示：把尖括号占位替换为你的实际信息，密码和 token 不要贴在公开聊天里。

```markdown
# 任务：帮我完成 Kimimi App 接入 kimimi-gateway 的部署与联通验收

目标：在宿主机上让 `kimi web` + `kimimi-gateway` 稳定运行（含开机自启动），并让手机 App 能登录、选项目、发第一条消息。

参考仓库：
- Gateway：https://github.com/simiooo/kimimi-gateway（README 有各平台安装与自启动步骤，Release 提供二进制与 SHA256SUMS.txt）
- 客户端 APK：https://github.com/simiooo/kimimi-client/releases

## 执行步骤
1. 确认宿主机已安装 Kimi CLI；`kimi web` 保持在 `127.0.0.1:58627` 运行（只绑本机回环）。
2. 下载对应系统/架构的 Gateway Release，先用 `SHA256SUMS.txt` 校验 sha256 再解压安装。按系统配置开机自启动：
   - Linux：`systemd --user`（Type=notify、Restart=always），`systemctl --user enable --now kimimi-gateway` 并 `loginctl enable-linger "$USER"`；
   - macOS / Windows：按 Gateway README 的 launchd / 自启动方式配置。
3. 验证三个探针全部 200 再继续：`/healthz`、`/readyz`、`/metrics`，以及 `GET /api/v1/gateway/info` 返回实例信息。未全通过先排查修复。
4. 检查初始化状态：`GET /api/v1/auth/bootstrap-status`。
   - 若 `needs_bootstrap: true`：从终端启动输出或 `<data_dir>/bootstrap_token` 获取 8 位初始化码，引导我扫码或在 App「初始化」页输入并自设密码；可用 `POST /api/v1/auth/bootstrap` 代为初始化，但**不要在聊天里明文打印密码或 token**。
   - 若需邀请其他成员：执行 `kimimi-gateway pair --config <配置路径> --json` 获取 `pair_url`/`code` 给我分享。
5. 网络连通：
   - 同一局域网：确认网关 `listen_addr` 为 `0.0.0.0:18800`（或局域网可达地址），防火墙放行 18800，用局域网 IP 测 `curl http://<电脑IP>:18800/readyz` 返回 200。
   - 异地/公网：用 Nginx 或 Caddy 配置 HTTPS 反代（开启 WebSocket Upgrade、`proxy_buffering off`、长 `proxy_read_timeout`）；**严禁把无 TLS 的 18800 明文 HTTP 直接映射到公网**，也不要对外暴露上游 58627。
6. 联通自测（不回显密钥到聊天输出）：用临时变量调 `POST /api/v1/auth/login` 拿 token → 带 `Authorization: Bearer <token>` 调 `GET /api/v1/auth/me` 确认 200 → 再确认 `/readyz` 为 200。
7. 最后告诉我：① 手机应填的连接地址；② 首次该选登录、初始化还是扫码；③ 给我三步上手路径（选电脑 → 选/建项目 → 新建会话发消息）。如环境有 adb 且我授权了安装，帮我把最新 arm64 APK 安装到手机（覆盖安装前先确认签名一致）。
```

## 本地开发

```bash
flutter pub get
flutter analyze
flutter test
```

提交前请按 `AGENTS.md` 执行 `dart format` 与相关测试；版本发布由 GitHub Actions `release.yml` 统一完成。
