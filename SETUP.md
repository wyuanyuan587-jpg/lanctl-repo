# LANCTL 模块仓库搭建与更新步骤（给仓库拥有者）

这个仓库用于公开分发 LANCTL 的 KernelSU / Magisk / APatch 模块，并作为 KernelSU 与网页端的更新源。无需提交审核，公开即用。

## 一、更新是怎么工作的

1. 仓库根目录有一个 `update.json`，记录最新版本的 `version`、`versionCode`、模块 zip 下载地址、守护 APK 下载地址、SHA-256、更新日志地址。
2. 新版本模块的 `module.prop` 内置：
   ```properties
   updateJson=https://raw.githubusercontent.com/<owner>/<repo>/main/update.json
   updateMirror=https://cdn.jsdelivr.net/gh/<owner>/<repo>@main/update.json
   ```
   KernelSU / Magisk 管理器读取 `updateJson`，对比版本后提示更新并下载模块 zip。
3. 模块 zip 内部包含 `guard/lanctl-guard.apk` 与 `guard/version`；刷入新模块并重启后，`lanctl-daemon.sh` 会自动 `pm install -r` 升级守护 APK，所以**守护 APK 不用单独更新**。
4. LANCTL 网页新增 `repo_update.cgi`，读取同一个 `update.json` 对比当前 `versionCode`；在「拓展 → 模块仓库更新检测」显示新版本、更新日志、模块 zip 与守护 APK 下载按钮。网页只负责检测和下载，真正刷入仍在 KernelSU 中完成。
5. 网页端读取优先 GitHub raw，失败自动回退 jsDelivr 镜像；成功结果缓存 10 分钟，`检查更新` 按钮会强制刷新。手机需要能访问 GitHub/镜像网络。

## 二、你需要做的步骤

### 第 1 步：创建 GitHub 公开仓库

1. 登录 GitHub，点右上角 `+` → **New repository**。
2. Repository name 填 `lanctl-repo`（名字可自定，下文统一用这个）。
3. 选择 **Public（公开）**。
4. 建议勾选 **Add a README file**（也可以不勾），其余默认，点 **Create repository**。
5. 记下仓库地址，例如：
   `https://github.com/你的用户名/lanctl-repo`

### 第 2 步：给我一个只对这个仓库有效的 GitHub 密钥（Fine-grained token）

> 不要给我你的 GitHub 密码、短信验证码、两步验证恢复码。只创建下面这种细粒度 token，并且只授权这一个仓库，随时可以撤销。

1. GitHub 右上角头像 → **Settings**。
2. 左侧最下面 **Developer settings**。
3. **Personal access tokens** → **Fine-grained tokens** → **Generate new token**。
4. 填写：
   - **Token name**：`lanctl-release-upload`
   - **Expiration**：30 days（或 90 days，到期重新生成一个即可）
   - **Resource owner**：你的账号
   - **Repository access**：选 **Only select repositories** → 只勾选 `lanctl-repo`
5. **Repository permissions** 展开，只改这一项：
   - **Contents**：选 **Read and write**
   - **Metadata**：会自动变成 **Read-only**（GitHub 必需，正常）
   - 其他权限都不需要（Actions、Administration、Workflows 都不用给）
6. 点 **Generate token**，复制以 `github_pat_` 开头的 token（只显示一次）。
7. 把以下两样发给我：
   - 仓库地址：`https://github.com/你的用户名/lanctl-repo`
   - token：`github_pat_...`
8. 以后不想让我上传了：回到同一页面，点该 token 的 **Revoke** 即可立即失效。

### 第 3 步：我帮你配置和发布（或你自己运行脚本）

收到仓库地址和 token 后，我会：
1. 运行 `bash tools/set-repo.sh <你的用户名> lanctl-repo`，把模块的 `updateJson` / `updateMirror` 从占位符 `OWNER/REPO` 改成你的真实仓库地址。
2. 重新打包带真实更新地址的 `lanctl-v2.7.0.zip`。
3. 运行 `tools/publish-release.sh`：创建 `v2.7.0` Release，上传 `lanctl-v2.7.0.zip` 和 `lanctl-guard-v2.7.0.apk`，并把仓库根目录 `update.json`、`CHANGELOG.md` 提交好。
4. 检查 `raw.githubusercontent.com` 上的 `update.json` 是否可访问。
5. 之后每次版本更新，你只要说“发布 vX.Y.Z”，我就编译、上传 Release、更新 `update.json`；你在 KernelSU 里点更新即可。

如果你想自己动手（需要电脑，有 git / curl / python3 / unzip）：
```bash
# 1) 把仓库文件推上 main 分支
cd lanctl-repo
git init && git branch -M main
git add . && git commit -m "init LANCTL repo"
git remote add origin https://github.com/<你的用户名>/lanctl-repo.git
git push -u origin main

# 2) 用仓库中的 dist 里的成品发布 v2.7.0（需先按第 4 步改好模块地址并重新打包）
GITHUB_TOKEN=github_pat_xxx bash tools/publish-release.sh <你的用户名>/lanctl-repo v2.7.0 \
  dist/lanctl-v2.7.0.zip dist/lanctl-guard-v2.7.0.apk CHANGELOG.md
```

### 第 4 步：手动安装一次 v2.7.0

因为 v2.6.0 还没有内置 `updateJson`，**需要手动刷一次带真实仓库地址的 v2.7.0**，之后才能自动收到更新：

1. 把配置好真实仓库地址的 `lanctl-v2.7.0.zip` 拷到手机。
2. 打开 KernelSU 管理器 → 模块 → 安装 → 选择该 zip → 重启手机。
3. 重启后打开网页 `https://<手机IP>:8080` → 「拓展」→ 滑到「模块仓库更新检测」，应显示当前 v2.7.0 和仓库最新版本。
4. 打开 KernelSU 管理器 → 模块 → 检查更新，应能读到你仓库的 `update.json`。
5. 以后发布新版本，KernelSU 里出现更新，点下载并刷入即可；守护 APK 在模块 zip 内会自动升级。

## 三、如果不给 token（手动发布方式）

也可以完全不给 token：
1. 你自行把 `lanctl-repo` 里的 `README.md`、`CHANGELOG.md`、`update.json`、`tools/` 上传到 GitHub 仓库。
2. 在 GitHub 网页 **Releases → Draft a new release**：
   - Tag 填 `v2.7.0`
   - 上传 `lanctl-v2.7.0.zip`、`lanctl-guard-v2.7.0.apk`
   - 发布 Release
3. 手动编辑仓库根目录 `update.json`，填好 `version`、`versionCode`、`zipUrl`、`guardUrl`、`guardVersion`、`guardVersionCode`、`zipSha256`。
4. 以后每个版本重复上传与修改 `update.json`。这种方式更安全但每次需要你手动操作。

## 四、仓库文件说明

| 文件 | 用途 |
| --- | --- |
| `update.json` | 更新接口文件，KernelSU 与网页都读取它 |
| `CHANGELOG.md` | 更新日志（网页和 Release 说明来源） |
| `README.md` | 公开仓库介绍与使用说明 |
| `SETUP.md` | 本文件（给拥有者的搭建步骤，可保留在仓库） |
| `tools/publish-release.sh` | 一键创建 Release、上传 zip/APK、更新 update.json 与 CHANGELOG |
| `tools/set-repo.sh` | 把模块源码的 `module.prop` 与 `update.json` 指向你的仓库 |
| `dist/lanctl-v2.7.0.zip` | 已构建的 v2.7.0 模块（在运行 set-repo 之前是 `OWNER/REPO` 占位地址，**不要直接发布或刷入占位版**） |
| `dist/lanctl-guard-v2.7.0.apk` | 单独守护 APK（模块 zip 内已包含） |

## 五、安全提醒

- token 只给 `Contents: Read and write` + 只选这一个仓库；泄露或不用了就立刻 Revoke。
- 不要在公开仓库里放 token、密码、手机 IP、设备密钥。
- 公开仓库任何人可见、可下载；不要放私人配置。
