#!/usr/bin/env bash
# LANCTL 模块仓库一键发布脚本
# 用法:
#   GITHUB_TOKEN=github_pat_xxx bash tools/publish-release.sh <owner/repo> v2.7.0 \
#       dist/lanctl-v2.7.0.zip dist/lanctl-guard-v2.7.0.apk CHANGELOG.md
#
# 需要 token 权限：对该仓库 Contents: Read and write（Fine-grained token 即可）
# 功能：创建/复用 GitHub Release → 上传模块 zip 与守护 APK → 更新仓库根目录 update.json 与 CHANGELOG.md
set -euo pipefail

REPO="${1:-}"; TAG="${2:-}"; ZIP="${3:-}"; GUARD="${4:-}"; CHANGELOG="${5:-CHANGELOG.md}"
if [ -z "$REPO" ] || [ -z "$TAG" ] || [ -z "$ZIP" ] || [ -z "$GUARD" ]; then
  echo "用法: GITHUB_TOKEN=xxx bash tools/publish-release.sh <owner/repo> vX.Y.Z <模块zip> <守护apk> [CHANGELOG.md]" >&2
  exit 1
fi
case "$TAG" in v*) ;; *) TAG="v$TAG" ;; esac
[ -n "${GITHUB_TOKEN:-}" ] || { echo "缺少环境变量 GITHUB_TOKEN" >&2; exit 1; }
[ -f "$ZIP" ] || { echo "找不到模块 zip: $ZIP" >&2; exit 1; }
[ -f "$GUARD" ] || { echo "找不到守护 APK: $GUARD" >&2; exit 1; }
command -v python3 >/dev/null || { echo "需要 python3" >&2; exit 1; }
command -v curl >/dev/null || { echo "需要 curl" >&2; exit 1; }

API="https://api.github.com"
H_AUTH="Authorization: Bearer $GITHUB_TOKEN"
H_ACC="Accept: application/vnd.github+json"
H_API="X-GitHub-Api-Version: 2022-11-28"

ZIP_NAME=$(basename "$ZIP")
GUARD_NAME=$(basename "$GUARD")
ZIP_SHA=$(sha256sum "$ZIP" | awk '{print $1}')
GUARD_SHA=$(sha256sum "$GUARD" | awk '{print $1}')

# 从模块 zip 的 module.prop 读取真实版本（防止参数写错）
MP_TMP=$(mktemp)
unzip -p "$ZIP" module.prop > "$MP_TMP"
VER=$(sed -n 's/^version=//p' "$MP_TMP" | head -1 | tr -d '\r')
CODE=$(sed -n 's/^versionCode=//p' "$MP_TMP" | head -1 | tr -d '\r' | tr -dc '0-9')
GV_TMP=$(unzip -p "$ZIP" guard/version 2>/dev/null | tr -dc '0-9' || true)
rm -f "$MP_TMP"
[ -n "$VER" ] && [ -n "$CODE" ] || { echo "无法从模块 zip 读取 version/versionCode" >&2; exit 1; }
[ -n "$GV_TMP" ] || GV_TMP="$CODE"
TAG_NUM="${TAG#v}"
VER_NUM="${VER#v}"
if [ "$TAG_NUM" != "$VER_NUM" ]; then
  echo "警告：参数 tag=$TAG 与模块 zip 版本=$VER 不一致，以模块版本为准" >&2
  TAG="v$VER_NUM"
fi
echo "准备发布 $TAG (versionCode=$CODE, guardCode=$GV_TMP)"
echo "  zip:   $ZIP ($ZIP_SHA)"
echo "  guard: $GUARD ($GUARD_SHA)"

# 检查 token / 仓库
curl -fsSL -H "$H_AUTH" -H "$H_ACC" -H "$H_API" "$API/repos/$REPO" >/dev/null || {
  echo "无法访问仓库 $REPO，请检查 token 权限（Contents: Read and write）和仓库名" >&2; exit 1;
}

# 取更新日志中对应版本的段落作为 release body
BODY_FILE=$(mktemp)
if [ -f "$CHANGELOG" ]; then
  python3 - "$CHANGELOG" "$TAG" > "$BODY_FILE" <<'PY'
import sys, re
text = open(sys.argv[1], encoding='utf-8').read()
tag = sys.argv[2]
pat = re.compile(r'^##\s+' + re.escape(tag) + r'\s*$', re.M)
m = pat.search(text)
if m:
    rest = text[m.end():]
    nxt = re.search(r'^##\s+', rest, re.M)
    sys.stdout.write(rest[:nxt.start() if nxt else len(rest)].strip())
else:
    sys.stdout.write(text.strip()[:3000])
PY
else
  echo "LANCTL $TAG 发布" > "$BODY_FILE"
fi

# 创建或复用 Release
REL_JSON=$(curl -sS -H "$H_AUTH" -H "$H_ACC" -H "$H_API" "$API/repos/$REPO/releases/tags/$TAG" || true)
REL_ID=$(printf '%s' "$REL_JSON" | python3 -c 'import sys,json
try:
 d=json.load(sys.stdin); print(d.get("id","") if isinstance(d,dict) and "id" in d else "")
except Exception: print("")')
if [ -z "$REL_ID" ]; then
  echo "创建 Release $TAG ..."
  REL_JSON=$(python3 - "$TAG" "$REPO" "$BODY_FILE" <<'PY' | curl -fsSL -X POST -H "$H_AUTH" -H "$H_ACC" -H "$H_API" -H "Content-Type: application/json" -d @- "$API/repos/$REPO/releases"
import sys, json
tag, repo, body_file = sys.argv[1:4]
body = open(body_file, encoding='utf-8').read()
print(json.dumps({"tag_name": tag, "name": f"LANCTL {tag}", "body": body, "draft": False, "prerelease": False}))
PY
)
  REL_ID=$(printf '%s' "$REL_JSON" | python3 -c 'import sys,json; print(json.load(sys.stdin).get("id",""))')
  [ -n "$REL_ID" ] || { echo "创建 Release 失败: $REL_JSON" >&2; exit 1; }
else
  echo "Release $TAG 已存在，复用 id=$REL_ID（继续上传/覆盖附件）"
fi
rm -f "$BODY_FILE"

# 删除同名旧附件（如果存在）
curl -sS -H "$H_AUTH" -H "$H_ACC" -H "$H_API" "$API/repos/$REPO/releases/$REL_ID/assets" > /tmp/lanctl_assets.json || true
python3 - "$ZIP_NAME" "$GUARD_NAME" <<'PY' > /tmp/lanctl_old_assets.txt
import sys, json
try:
    arr = json.load(open('/tmp/lanctl_assets.json', encoding='utf-8'))
except Exception:
    arr = []
want = set(sys.argv[1:3])
for a in arr if isinstance(arr, list) else []:
    if a.get('name') in want:
        print(a.get('id'))
PY
while read -r aid; do
  [ -n "$aid" ] || continue
  curl -fsSL -X DELETE -H "$H_AUTH" -H "$H_ACC" -H "$H_API" "$API/repos/$REPO/releases/assets/$aid" >/dev/null
done < /tmp/lanctl_old_assets.txt
rm -f /tmp/lanctl_assets.json /tmp/lanctl_old_assets.txt

upload_asset() { # $1=file $2=name $3=content-type
  echo "上传 $2 ..."
  curl -fsSL -X POST -H "$H_AUTH" -H "$H_ACC" -H "$H_API" \
    -H "Content-Type: $3" --data-binary @"$1" \
    "https://uploads.github.com/repos/$REPO/releases/$REL_ID/assets?name=$2" >/dev/null
}
upload_asset "$ZIP" "$ZIP_NAME" "application/zip"
upload_asset "$GUARD" "$GUARD_NAME" "application/vnd.android.package-archive"

# 生成并提交 update.json（仓库 main 分支根目录）
UPD_TMP=$(mktemp)
python3 - "$REPO" "$TAG" "$CODE" "$ZIP_NAME" "$GUARD_NAME" "$GV_TMP" "$ZIP_SHA" "$GUARD_SHA" > "$UPD_TMP" <<'PY'
import sys, json
repo, tag, code, zip_name, guard_name, guard_code, zip_sha, guard_sha = sys.argv[1:9]
base = f"https://github.com/{repo}"
obj = {
  "version": tag,
  "versionCode": int(code),
  "zipUrl": f"{base}/releases/download/{tag}/{zip_name}",
  "guardUrl": f"{base}/releases/download/{tag}/{guard_name}",
  "guardVersion": tag,
  "guardVersionCode": int(guard_code),
  "zipSha256": zip_sha,
  "guardSha256": guard_sha,
  "changelog": f"https://raw.githubusercontent.com/{repo}/main/CHANGELOG.md",
  "website": base,
}
print(json.dumps(obj, ensure_ascii=False, indent=2))
PY

put_repo_file() { # $1=仓库内路径 $2=本地文件 $3=提交说明
  local path="$1" local="$2" msg="$3" sha b64
  sha=$(curl -sS -H "$H_AUTH" -H "$H_ACC" -H "$H_API" "$API/repos/$REPO/contents/$path?ref=main" \
    | python3 -c 'import sys,json
try:
 d=json.load(sys.stdin); print(d.get("sha","") if isinstance(d,dict) else "")
except Exception: print("")')
  b64=$(base64 < "$local" | tr -d '\n')
  python3 - "$msg" "$b64" "$sha" <<'PY' | curl -fsSL -X PUT -H "$H_AUTH" -H "$H_ACC" -H "$H_API" -H "Content-Type: application/json" -d @- "$API/repos/$REPO/contents/$path" >/dev/null
import sys, json
msg, content, sha = sys.argv[1:4]
d = {"message": msg, "content": content, "branch": "main"}
if sha: d["sha"] = sha
print(json.dumps(d))
PY
  echo "已更新仓库文件: $path"
}
put_repo_file "update.json" "$UPD_TMP" "release: LANCTL $TAG (update.json)"
if [ -f "$CHANGELOG" ]; then
  put_repo_file "CHANGELOG.md" "$CHANGELOG" "release: LANCTL $TAG (CHANGELOG)"
fi
rm -f "$UPD_TMP"

echo ""
echo "发布完成："
echo "  Release: https://github.com/$REPO/releases/tag/$TAG"
echo "  update.json: https://raw.githubusercontent.com/$REPO/main/update.json"
echo "  KernelSU 会从模块 module.prop 的 updateJson 读取该文件并提示更新。"
