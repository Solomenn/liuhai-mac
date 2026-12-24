#!/bin/bash
# 在测试机上测刘海的三个新功能，每一步截图放进 shots，结果一行一行写进 shots/result.txt（不对的行带 FAIL）。
# 刘海用简体中文界面启动（-AppleLanguages），截图里看得到中文翻译。
# 测试机没有刘海屏，所以：
#   菜单栏图标：启动刘海时带环境变量 LIUHAI_FAKE_NOTCH_RIGHT_X，假装刘海右边缘在三个测试程序 DummyA、DummyB、DummyC 的图标右边 → 这三个图标算“被刘海挡住”
#   歌词：FakePlayer 假装在放 晴天 - 周杰伦
#   agent：用 curl 发一个和 Claude Code 一样的 PermissionRequest 请求
# 屏幕是 1024x768，下面点的位置都是照这个大小的截图量出来的。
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
quit_app() {
  osascript -e 'quit app "LiuHai"' 2>/dev/null; sleep 1; pkill -9 -x LiuHai
  for i in 1 2 3 4 5 6 7 8 9 10; do pgrep -x LiuHai >/dev/null || break; sleep 0.5; done
}
start_app() { # 用简体中文界面启动，带假刘海位置
  LIUHAI_FAKE_NOTCH_RIGHT_X=$FAKE_X $APP/Contents/MacOS/LiuHai -AppleLanguages "(zh-Hans)" >> $S/app-stdout.txt 2>&1 &
  sleep 10
}

$B/Mouse release 0 0   # 上一轮发的快捷键可能让系统以为 ⌃ 还按着，先松开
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

# 2. 第一次启动（清掉上一轮留下的设置，截欢迎窗口）→ 退出 → 写设置：不显示欢迎窗口 → 再启动
defaults delete "$PREFS" 2>/dev/null
$APP/Contents/MacOS/LiuHai -AppleLanguages "(zh-Hans)" > $S/app-stdout.txt 2>&1 &
sleep 8
shot 00-first-launch
quit_app
check first-instance-gone "$(pgrep -x LiuHai >/dev/null && echo no || echo yes)" yes
defaults write "$PREFS" firstLaunch -bool NO
defaults write "$PREFS" showWhatsNew -bool NO
start_app
pgrep -x LiuHai >/dev/null && check running yes yes || check running no yes
shot 01-closed-music-lyrics

# 3. 点刘海 → 展开 → 鼠标停在「菜单栏」标签按钮上（看提示）→ 点它 → 点第一格 → 它的菜单弹出来
$B/Mouse move $CX 400; sleep 0.5
$B/Mouse click $CX 8
sleep 2
shot 02-open
$B/Mouse hover 347 15
sleep 1
shot 02a-tab-hover-label
$B/Mouse click 347 15
sleep 1.5
shot 02b-menubar-tab
$B/Mouse click 259 75
sleep 2
shot 02c-after-click-icon
$B/Mouse key 53 0 0   # Esc 收起菜单
sleep 1

# 4. agent
cat > /tmp/req.json <<'JSON'
{"session_id":"t","cwd":"/Users/runner/work/liuhai-mac","permission_mode":"default","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"rm -rf node_modules && npm install","description":"重装依赖"}}
JSON
# ask 文件名：发一个请求（在后台等回复，回复写进 shots/文件名.txt）
ask() {
  ( curl -s --max-time 70 -X POST -H 'Content-Type: application/json' --data-binary @/tmp/req.json \
      http://127.0.0.1:47823/claude-code/permission-request > "$S/$1.txt"; echo >> "$S/$1.txt"; echo "exit $?" >> "$S/$1.txt" ) &
}
$B/Mouse move $CX 600; sleep 1.5

# 4a. 请求来了 → 刘海展开 → 0.3 秒内截图（按钮应该是灰的）→ 2 秒后截图（按钮变亮）
#     → 点右上角的收起按钮 → 刘海收起，下面有橙色终端图标 → 鼠标移到刘海上重新展开 → 按 ⌃⌥↩ → 回复里是 allow
ask 04-agent-collapse-allow
sleep 0.3
shot 04a-just-appeared
sleep 2
shot 04b-ready
for i in 1 2 3 4 5 6; do shot "04b-frame$i"; sleep 0.4; done
$B/Mouse click 788 55
sleep 1
$B/Mouse move $CX 600
sleep 1.5
shot 04c-collapsed-marker
$B/Mouse move $CX 10
sleep 2
shot 04d-reopened
$B/Mouse chord 36 0 0   # ⌃⌥↩
sleep 1.5
shot 04e-after-hotkey-allow
check agent-collapse-then-hotkey-allow "$(grep -c '"behavior":"allow"' $S/04-agent-collapse-allow.txt)" 1

# 4b. 再来一个 → 按 ⌃⌥⎋ → 回复里是 deny
$B/Mouse move $CX 600; sleep 1.5
ask 05-agent-hotkey-deny
sleep 2.5
shot 05a-ask
$B/Mouse chord 53 0 0   # ⌃⌥⎋
sleep 1.5
check agent-hotkey-deny "$(grep -c '"behavior":"deny"' $S/05-agent-hotkey-deny.txt)" 1

# 4c. 没有请求时按 ⌃⌥↩：快捷键这时是关着的，刘海应该照常运行
$B/Mouse chord 36 0 0
sleep 1
pgrep -x LiuHai >/dev/null && check alive-after-idle-hotkey yes yes || check alive-after-idle-hotkey no yes

# 4d. 再来一个，不回答 → 30 秒时截图（细条剩一半左右）→ 等到 60 秒以后 → 回复是 {}，刘海收起
$B/Mouse move $CX 600
ask 06-agent-timeout
sleep 30
shot 06a-half-time
sleep 34
shot 06b-after-timeout
check agent-timeout-empty "$(head -1 $S/06-agent-timeout.txt)" "{}"

# 5. 设置窗口：点展开的刘海右上角的齿轮 → 设置窗口 → 截图（看左边栏有没有 Claude Code）
$B/Mouse click $CX 8
sleep 2
$B/Mouse click 724 15
sleep 3
shot 07-settings
$B/Mouse click 255 374   # 左边栏的 Claude Code
sleep 1.5
shot 07b-settings-claude-code

# 6. 标签按钮：鼠标停在 Home 上 → 截图（看右边两个标签按钮有没有被挤开）
$B/Mouse move $CX 600; sleep 1.5
$B/Mouse click $CX 8
sleep 2
$B/Mouse hover 247 15
sleep 1
shot 08-hover-home-tab

# 7. 没有辅助功能权限时：删掉刘海的辅助功能记录 → 重启刘海 → 展开 → 截图（应该有「菜单栏」标签）→ 点它 → 截图
#    测完再用 ci/grant.py 把权限打开，下一轮测试照常
quit_app
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "DELETE FROM access WHERE service='kTCCServiceAccessibility' AND client LIKE '%liuhai%' OR client LIKE '%LiuHai%' OR client LIKE '%BoringNotchXPCHelper%';"
sqlite3 ~/Library/Application\ Support/com.apple.TCC/TCC.db "DELETE FROM access WHERE service='kTCCServiceAccessibility' AND (client LIKE '%liuhai%' OR client LIKE '%LiuHai%' OR client LIKE '%BoringNotchXPCHelper%');" 2>&1 | head -2
sudo killall tccd 2>/dev/null; sleep 2
pkill -f BoringNotchXPCHelper; sleep 1
start_app
$B/Mouse move $CX 600; sleep 1
$B/Mouse click $CX 8
sleep 4
shot 09-no-permission-open
$B/Mouse click 347 15
sleep 1.5
shot 09b-no-permission-tab
sudo python3 ci/grant.py "$PWD" > /dev/null
sudo killall tccd 2>/dev/null

pgrep -x LiuHai >/dev/null && check still-running yes yes || check still-running no yes
log show --last 8m --predicate 'process == "LiuHai" OR process == "BoringNotchXPCHelper"' --style compact > $S/app-log.txt 2>&1 || true
