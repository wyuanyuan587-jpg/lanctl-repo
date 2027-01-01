# LANCTL 模块仓库（公开更新源）

这是 **LANCTL 局域网手机控制器** 的公开 KernelSU / Magisk / APatch 模块更新仓库。

- 模块更新接口：`update.json`（本仓库根目录，`main` 分支）
- KernelSU / Magisk 管理器读取模块 `module.prop` 中的：
  - `updateJson=https://raw.githubusercontent.com/wyuanyuan587-jpg/lanctl-repo/main/update.json`
  - `updateMirror=https://cdn.jsdelivr.net/gh/wyuanyuan587-jpg/lanctl-repo@main/update.json`（国内镜像备用）
- 每个新版本的模块 zip 与守护 APK 放在 GitHub **Releases**：
  - `lanctl-vX.Y.Z.zip`：可直接在 KernelSU 刷入的模块（**守护 APK 已内置在 zip 的 `guard/lanctl-guard.apk`**，刷入重启后自动覆盖升级）
  - `lanctl-guard-vX.Y.Z.apk`：单独守护 APK（仅用于临时覆盖安装，一般刷模块 zip 即可）
- 网页端 `repo_update.cgi` 会读取同一个 `update.json`，对比当前 `versionCode`，在「拓展 → 模块仓库更新检测」显示新版本、更新日志与下载按钮。

## 仓库拥有者搭建

见 [SETUP.md](SETUP.md)：如何创建公开仓库、创建只授权该仓库的 Fine-grained token（Contents: Read and write）、配置 `updateJson`、发布 v2.7.0 及后续版本。

## 安装

1. 下载最新 Release 里的 `lanctl-vX.Y.Z.zip`。
2. 在 KernelSU / Magisk / APatch 中刷入，重启手机。
3. 浏览器打开 `https://<手机IP>:8080`，在「拓展」页可看到「模块仓库更新检测」。

## 更新流程（维护者）

推荐在仓库中保留以下文件：`update.json`、`CHANGELOG.md`、`README.md`、`tools/publish-release.sh`。

1. 修改 LANCTL 源码，编译新的 `lanctl-vX.Y.Z.zip`（内部 `guard/version` 与 `guard/lanctl-guard.apk` 同步更新）。
2. 运行发布脚本（需要仓库 `Contents: Read and write` 权限的 GitHub token）：
   ```bash
   GITHUB_TOKEN=ghp_xxx bash tools/publish-release.sh wyuanyuan587-jpg/lanctl-repo vX.Y.Z dist/lanctl-vX.Y.Z.zip dist/lanctl-guard-vX.Y.Z.apk CHANGELOG.md
   ```
   脚本会创建 GitHub Release、上传两个附件，并自动更新仓库根目录的 `update.json` / `CHANGELOG.md`。
3. 之后 KernelSU 管理器和 LANCTL 网页都会自动检测到新版本。

也可以不用脚本：在 GitHub 网页手动创建 Release（tag 如 `v2.7.0`），上传 `lanctl-v2.7.0.zip` 和 `lanctl-guard-v2.7.0.apk`，再手动把 `update.json` 的 `version/versionCode/zipUrl/guardUrl` 改成本次版本即可。

## update.json 字段

| 字段 | 说明 |
| --- | --- |
| `version` | 最新版本号，如 `v2.7.0` |
| `versionCode` | 最新 versionCode（整数，用于和模块内比较） |
| `zipUrl` | 新模块 zip 的下载地址 |
| `guardUrl` | 守护 APK 下载地址（可选） |
| `guardVersion` / `guardVersionCode` | 守护 APK 版本 |
| `zipSha256` | 模块 zip 的 SHA-256 校验值（可选） |
| `changelog` | 更新日志地址 |
| `website` | 仓库主页 |
