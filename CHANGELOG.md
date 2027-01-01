# LANCTL 更新日志

## v2.9.0

- **充电速度与电池健康详细信息（守护 App + 网页）**：新增「是否正在充电」「当前充电电流（充电为正/放电为负，mA）」「充电速度 W（实时电流 × 电压）」「充电类型」「电压」「温度」「健康度」「循环次数」「满电/设计容量」「电池材料」。守护 App 新增 Material 3 电池卡片并每 3 秒刷新；网页设置页电池卡片同步增强；`battery.cgi` 统一输出充电字段，`status.cgi` 增加 `charging_active` / `charge_current` / `charge_power_w` / `charge_speed_w`。
- **update.json 强制验签**：新增 `sigAlg=ecdsa-p256-sha256` 与 `signature`（r||s 64 字节 Base64）；`UpdateChecker` 与 `repo_update.cgi` 验签失败直接拒绝，内置源、镜像与自定义源全部适用；`publish-release.sh` 自动调用 `sign_update.py` 签名。
- **模块 zip 强制验签**：zip 根目录写入 `lanctl-update.manifest`（版本 + 所有文件 SHA-256）与 `lanctl-update.sig`；`customize.sh` 刷入前用内置 `bin/lanctl-verify-<arch>` 验 ECDSA P-256 签名并逐文件核对 SHA-256，版本必须与 `module.prop` 一致，失败立即中止安装。签名清单不放 `META-INF/`（安装器会排除该目录）。
- **.lcp 补丁强制验签**：`PatchCodec` 拒绝未签名/签名错误补丁；`tools/mkpatch.py` 自动签名；补丁 canonical 覆盖版本、类型、文件路径/权限/SHA-256 或 APK SHA-256。
- **守护 APK 更新固定证书**：`UpdMgr` 对 `.lcp` APK 和 Beta 直传 APK 校验证书 SHA-256（`32b6f3bc...daa33`）与包名 `com.lanctl.guard`，`pm install` 再二次校验。
- **签名密钥**：ECDSA P-256（SHA-256）一把密钥覆盖全部更新链路；私钥仅保存在构建方 `lanctl-secrets/update-signing.key`（600，不打进模块），公钥在 `keys/update-public.pem` 并硬编码进 App 与 native 验签器。
- **版本与产物**：主模块 / 守护 APK 统一 **v2.9.0 / versionCode 26**，沿用固定 APK 签名，可直接覆盖 v2.8.0；模块 zip 内置 v2.9.0 APK。
- **保留 v2.8.0 全部功能**：Material 3 守护 App、真正 HTTPS 更新检测与自定义更新源、网页/App 更新通知与下载、自动救砖、自动保护、SSE 实时危险订阅、紧急通信优先、论坛、节日日历、跨年彩蛋、性能释放不改温控、温控接口永久禁用仅预留、真实全量应用列表与图标搜索。

## v2.8.0

- **更新接口真正拉取**：`repo_update.cgi` 实际通过 HTTPS 拉取 `update.json`，对比 `versionCode` 判断是否有新版本；返回来源、源地址、当前/最新版本、zip/APK 下载链接、SHA-256、缓存是否离线等字段；缓存按更新源隔离，`force=1` 强制刷新。
- **自定义更新源**：网页「拓展 → 模块仓库更新检测」和守护 App 都可填写自定义 HTTPS `update.json` 地址；只允许 HTTPS 443 端口、公网域名，拒绝 localhost / 内网 / IP 字面量 / 用户名密码 / local 后缀，防 SSRF；自定义源保存到 `/data/adb/lanctl/custom_update_url`（权限 600），App 与网页共用，可一键恢复默认。
- **网页端更新通知**：检测到新版本时页面显示更新卡片，并可点「开启更新通知」用浏览器 Notification API 弹出系统通知（同版本去重；点击通知回到更新卡片）。
- **守护 APK 改为官方 Material Design 3**：改用 Gradle + `com.google.android.material:material:1.12.0` + `Theme.Material3.DayNight.NoActionBar`，使用官方 `MaterialToolbar` / `MaterialCardView` / `MaterialButton` / `TextInputLayout` / `Snackbar` / `MaterialAlertDialogBuilder`；启用 `DynamicColors` 动态取色；按钮使用组件自带 Material ripple，不添加自定义扩散/缩放动画。
- **App 新版本通知 + 下载界面**：守护服务后台每 6 小时检查更新，发现新版本发高优先级通知；点通知打开下载弹窗，点「下载模块 zip」后用系统 `DownloadManager` 下载到 `Download/lanctl-<版本>.zip`，下载完成后由用户在 KernelSU 管理器手动刷入并重启（App 不自动刷模块）。
- **接口安全加固**：`repo_update.cgi` 拒绝内网/明文/非常规端口更新源，响应上限 128KB，限制重定向；CGI 与守护 HTTP 响应增加 `Permissions-Policy`、`Cross-Origin-Resource-Policy`、`Content-Security-Policy` 等安全头；自定义源地址统一校验；`update.json` 与 `zipUrl` 链接均做 HTTPS 校验。
- **版本与产物**：主模块/守护 APK 统一 **v2.8.0 / versionCode 25**；守护 APK 使用同一固定 keystore 签名，可直接覆盖旧版；模块 zip 内置 v2.8.0 APK，刷入重启后自动 `pm install -r` 覆盖升级；下载的模块 zip 需用户手动到 KernelSU 刷入。
- **保留 v2.7.0 与 v2.6.0 全部功能**：KernelSU 仓库更新检测、自动救砖、自动保护、浏览器 SSE 危险订阅、紧急通信优先、论坛、节日日历、跨年彩蛋、性能释放不改温控、温控接口永久禁用仅预留、真实全量应用列表与图标搜索。

## v2.7.0

- 内置公开模块仓库更新地址：`module.prop` 新增 `updateJson` / `updateMirror`，KernelSU 管理器可直接检测并下载新模块 zip。
- 网页「拓展」新增「模块仓库更新检测」：显示当前版本、仓库最新版本、更新日志、模块 zip / 守护 APK 下载链接；10 分钟缓存，GitHub raw 拉取失败自动回退 jsDelivr 镜像。
- 守护 APK 继续内置在模块 zip 内（`guard/lanctl-guard.apk`、`guard/version`），刷入新模块并重启守护后自动 `pm install -r` 覆盖升级。
- 新增 GitHub 仓库骨架与发布脚本 `tools/publish-release.sh`、配置脚本 `tools/set-repo.sh`。
- 保留 v2.6.0 全部功能：自动救砖（少一个 CPU 核心就全部恢复并复查）、自动保护、SSE 实时危险订阅、紧急通信优先模式、论坛移除人机验证、温控接口永久禁用仅预留、节日日历与跨年彩蛋。

## v2.6.0

- 自动救砖：读取手机实际 CPU 核心数，只要少一个核心未运行就立即全部恢复，恢复后自动复查；确认全部核心在线且无严重异常才通过。
- 自动保护：每 3 秒检查 CPU 核心、负载、可用内存、电池温度，异常自动抢修/降载（不改任何温控节点）。
- 浏览器实时危险订阅（SSE）：CPU 核心缺失、负载过高、可用内存过低、电池温度过高、手机被拿起、快速移动、疑似摔落；实时告警条 + 系统通知 + 提示音 + 震动，轮询兜底。
- 紧急通信优先模式：危险时守护进程最高优先级，其他第三方应用压到最低优先级与后台 cgroup，保证守护通信。
- 交流论坛移除人机验证，文字与普通文件直接发送。
