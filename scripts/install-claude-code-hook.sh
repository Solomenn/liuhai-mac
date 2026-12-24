#!/bin/bash
# 把刘海的 PermissionRequest 钩子写进 Claude Code 的设置文件 ~/.claude/settings.json。
# 写进去以后：Claude Code 要问你“是否允许”时，先用 curl 把请求发给正在运行的刘海（127.0.0.1:47823），刘海弹出来让你点 ✓ 或 ✗。
#   刘海没在运行，或者 60 秒内没点 → curl 什么都不打印 → Claude Code 照常在终端里问你。
# 运行几次都一样：先删掉设置文件里旧的刘海钩子（命令里带 127.0.0.1:47823 的那条），再加一条新的；设置文件里别的内容原样保留。
# 用法：bash scripts/install-claude-code-hook.sh
#   想去掉这个钩子：bash scripts/install-claude-code-hook.sh --remove
set -euo pipefail
SETTINGS="${CLAUDE_SETTINGS:-$HOME/.claude/settings.json}"
mkdir -p "$(dirname "$SETTINGS")"
[ -f "$SETTINGS" ] && cp "$SETTINGS" "$SETTINGS.bak-liuhai"

/usr/bin/python3 - "$SETTINGS" "${1:-}" <<'PY'
import json, os, sys

path, mode = sys.argv[1], sys.argv[2]
command = ("curl -s --max-time 70 -X POST -H 'Content-Type: application/json' --data-binary @- "
           "http://127.0.0.1:47823/claude-code/permission-request || true")

settings = {}
if os.path.exists(path) and os.path.getsize(path) > 0:
    with open(path) as f:
        settings = json.load(f)

groups = settings.setdefault("hooks", {}).setdefault("PermissionRequest", [])
# 删掉旧的刘海钩子：每一组里去掉命令带 127.0.0.1:47823 的那条，去完变空的组也删掉
for group in groups:
    group["hooks"] = [h for h in group.get("hooks", []) if "127.0.0.1:47823" not in h.get("command", "")]
groups[:] = [g for g in groups if g.get("hooks")]

if mode != "--remove":
    groups.append({"matcher": "*", "hooks": [{"type": "command", "command": command, "timeout": 80}]})
if not groups:
    del settings["hooks"]["PermissionRequest"]

with open(path, "w") as f:
    json.dump(settings, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(("去掉了" if mode == "--remove" else "装好了") + "刘海的钩子：" + path)
PY
