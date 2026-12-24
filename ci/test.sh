#!/bin/bash
# 在测试机上测刘海的三个新功能，每一步截图放进 shots，结果一行一行写进 shots/result.txt（不对的行带 FAIL）。
# 测试机没有刘海屏，所以：
#   菜单栏图标：启动刘海时带环境变量 LIUHAI_FAKE_NOTCH_RIGHT_X，假装刘海右边缘在三个测试程序 DummyA、DummyB、DummyC 的图标右边 → 这三个图标算“被刘海挡住”
#   歌词：FakePlayer 假装在放 晴天 - 周杰伦
#   agent：用 curl 发一个和 Claude Code 一样的 PermissionRequest 请求
set -x
cd "$(dirname "$0")/.."
S=shots
B=build
APP=$B/LiuHai.app
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
shot() { screencapture -x "$S/$1.png"; }
check() { # check 名字 实际值 想要的值
  if [ "$2" = "$3" ]; then echo "$1: $2 (want $3)" >> $S/result.txt; else echo "FAIL $1: $2 (want $3)" >> $S/result.txt; fi
}

W=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSScreen.mainScreen.frame.size.width')
H=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSScreen.mainScreen.frame.size.height')
echo "screen: ${W}x${H}" >> $S/result.txt
CX=$((W / 2))

# 1. 打开三个菜单栏测试程序和 FakePlayer
for N in DummyA DummyB DummyC; do open "$B/$N.app"; done
$B/FakePlayer "$PWD/$B/tone.wav" > $S/fakeplayer.txt 2>&1 &
sleep 3
$B/ListItems > $S/menubar-items.txt
# 三个测试程序图标里最靠右的那个的右边缘 + 2 → 假装刘海右边缘在这里
FAKE_X=$(awk '$1 ~ /^Dummy/ { r = $2 + $4; if (r > m) m = r } END { print m + 2 }' $S/menubar-items.txt)
echo "fake notch right x: $FAKE_X" >> $S/result.txt

# 2. 第一次启动（建好沙盒文件夹）→ 退出 → 写设置：不显示欢迎窗口 → 带环境变量再启动
open $APP
sleep 8
shot 00-first-launch
pkill -x LiuHai; sleep 2
defaults write "$PREFS" firstLaunch -bool NO
defaults write "$PREFS" showWhatsNew -bool NO
LIUHAI_FAKE_NOTCH_RIGHT_X=$FAKE_X $APP/Contents/MacOS/LiuHai > $S/app-stdout.txt 2>&1 &
sleep 10
pgrep -x LiuHai >/dev/null && check running yes yes || check running no yes
shot 01-closed-music-lyrics

# 3. 点刘海 → 展开
$B/Mouse move $CX 400; sleep 0.5
$B/Mouse click $CX 8
sleep 2
shot 02-open
for i in 1 2 3 4 5 6; do shot "02-open-frame$i"; sleep 0.4; done

# 4. agent：发一个 PermissionRequest 请求，刘海展开显示命令 → 截图
$B/Mouse move $CX 600; sleep 1.5
shot 03-before-agent
cat > /tmp/req.json <<'JSON'
{"session_id":"t","cwd":"/Users/runner/work/liuhai-mac","permission_mode":"default","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"rm -rf node_modules && npm install","description":"重装依赖"}}
JSON
( curl -s --max-time 70 -X POST -H 'Content-Type: application/json' --data-binary @/tmp/req.json \
    http://127.0.0.1:47823/claude-code/permission-request > $S/agent-reply.txt; echo "exit $?" >> $S/agent-reply.txt ) &
CURL=$!
sleep 2.5
shot 04-agent-ask
for i in 1 2 3 4 5 6; do shot "04-agent-frame$i"; sleep 0.4; done
wait $CURL
check agent-reply-received "$(grep -c '^exit 0' $S/agent-reply.txt)" 1

pgrep -x LiuHai >/dev/null && check still-running yes yes || check still-running no yes
log show --last 5m --predicate 'process == "LiuHai" OR process == "BoringNotchXPCHelper"' --style compact > $S/app-log.txt 2>&1 || true
