#!/usr/bin/env bash
# 用法: bash tools/set-repo.sh <GitHub用户名> <仓库名> [模块 zip 路径]
# 作用：把 LANCTL 模块的 updateJson / updateMirror 指到你的公开 GitHub 仓库，
#       并同步更新仓库 update.json 里的 owner/repo 与 zipSha256（若找得到 update.json）。
set -euo pipefail
OWNER="${1:-}"; REPO="${2:-}"; ZIP="${3:-}"
if [ -z "$OWNER" ] || [ -z "$REPO" ]; then
  echo "用法: bash tools/set-repo.sh <GitHub用户名> <仓库名> [模块 zip 路径]" >&2
  exit 1
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
MODDIR="${LANCTL_MODULE_DIR:-$(cd "$HERE/.." && pwd)}"
if [ ! -f "$MODDIR/module.prop" ] && [ -f "$HERE/../../lanctl-module/module.prop" ]; then
  MODDIR="$(cd "$HERE/../.." && pwd)/lanctl-module"
fi
MP="$MODDIR/module.prop"
REPO_JSON=""
for cand in "$MODDIR/../lanctl-repo/update.json" "$HERE/../update.json"; do
  [ -f "$cand" ] && REPO_JSON="$cand" && break
done

if [ -f "$MP" ]; then
  python3 - "$OWNER" "$REPO" "$MP" <<'PY'
import sys, re
owner, repo, mp = sys.argv[1:4]
s = open(mp, encoding='utf-8').read()
raw = f"https://raw.githubusercontent.com/{owner}/{repo}/main/update.json"
mirror = f"https://cdn.jsdelivr.net/gh/{owner}/{repo}@main/update.json"
if re.search(r'^updateJson=', s, re.M):
    s = re.sub(r'^updateJson=.*$', 'updateJson=' + raw, s, flags=re.M)
else:
    s = re.sub(r'^(versionCode=.*)$', r'\1\nupdateJson=' + raw, s, count=1, flags=re.M)
if re.search(r'^updateMirror=', s, re.M):
    s = re.sub(r'^updateMirror=.*$', 'updateMirror=' + mirror, s, flags=re.M)
else:
    s = re.sub(r'^(updateJson=.*)$', r'\1\nupdateMirror=' + mirror, s, count=1, flags=re.M)
open(mp, 'w', encoding='utf-8').write(s)
print('module.prop 已更新:')
print('  updateJson=' + raw)
print('  updateMirror=' + mirror)
PY
else
  echo "提示：没找到模块源码 module.prop（只在仓库内更新 update.json）"
fi

if [ -n "$REPO_JSON" ]; then
  VER=""; CODE=""; SHA=""
  if [ -f "$MP" ]; then
    VER=$(sed -n 's/^version=//p' "$MP" | head -1 | tr -d '\r')
    CODE=$(sed -n 's/^versionCode=//p' "$MP" | head -1 | tr -d '\r' | tr -dc '0-9')
  else
    VER=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1],encoding="utf-8")).get("version","v2.7.0"))' "$REPO_JSON")
    CODE=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1],encoding="utf-8")).get("versionCode",24))' "$REPO_JSON")
  fi
  if [ -n "$ZIP" ] && [ -f "$ZIP" ]; then
    SHA=$(sha256sum "$ZIP" 2>/dev/null | awk '{print $1}')
  fi
  python3 - "$REPO_JSON" "$OWNER" "$REPO" "${VER#v}" "$CODE" "$SHA" <<'PY'
import json, sys
path, owner, repo, ver, code, sha = sys.argv[1:7]
d = json.load(open(path, encoding='utf-8'))
tag = 'v' + ver
base = f"https://github.com/{owner}/{repo}"
d['version'] = tag
d['versionCode'] = int(code)
d['zipUrl'] = f"{base}/releases/download/{tag}/lanctl-{tag}.zip"
d['guardUrl'] = f"{base}/releases/download/{tag}/lanctl-guard-{tag}.apk"
d['guardVersion'] = tag
d['guardVersionCode'] = int(code)
if sha:
    d['zipSha256'] = sha
d['changelog'] = f"https://raw.githubusercontent.com/{owner}/{repo}/main/CHANGELOG.md"
d['website'] = base
open(path, 'w', encoding='utf-8').write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
print('update.json 已更新: ' + d['version'] + ' -> ' + d['zipUrl'])
PY
fi
