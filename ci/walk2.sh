#!/bin/bash
# 由 ci/walk.sh 最后调用：走 ci/walk.sh 没走到的地方（暂存器、日历、镜子、设置其余几页、引导页后半段、⌃⌥I），只截图（shots/3x-…png）。
cd "$(dirname "$0")/.."
S=shots; B=build; APP=$B/LiuHai.app; CX=512
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
FAKE_X=$(awk '/fake notch right x/ { print $NF }' $S/result.txt)
shot() { screencapture -x "$S/$1.png"; }
stop() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; sleep 2; }
start() { LIUHAI_FAKE_NOTCH_RIGHT_X=$FAKE_X $APP/Contents/MacOS/LiuHai -AppleLanguages "(zh-Hans)" >> $S/app-stdout.txt 2>&1 & sleep 9; }
away() { $B/Mouse move $CX 600; sleep 1.5; }
killall UserNotificationCenter universalAccessAuthWarn 2>/dev/null
for T in Calendar Reminders Camera; do tccutil reset $T; done > /dev/null 2>&1   # 上一轮点过的允许 / 不允许都忘掉，这一轮重新问

# 设置其余几页（齿轮在展开的刘海右上角）
away; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 724 15; sleep 3; away
i=0; for y in 118 150 214 246 278 310 406; do
  i=$((i+1)); $B/Mouse click 255 $y; sleep 1; shot "30-settings-$i"
  $B/Mouse scroll 620 400 -40; sleep 1; shot "30-settings-$i-bottom"
done
$B/Mouse click 188 76; sleep 1

# ⌃⌥I 展开刘海，鼠标移到刘海里：3 秒后应该还开着
away; $B/Mouse chord 34 0 0; sleep 1; shot 31-hotkey-open
$B/Mouse hover 500 100; sleep 3.5; shot 31b-hotkey-open-after-3s-mouse-inside
$B/Mouse chord 34 0 0; sleep 1; shot 31b2-hotkey-again-closes
# agent 在等回答、刘海先收起，再按 ⌃⌥I 展开：3 秒后面板应该还在
away; ( curl -s --max-time 70 -X POST -H 'Content-Type: application/json' -d '{"cwd":"/Users/me/app","tool_name":"Bash","tool_input":{"command":"npm test"}}' http://127.0.0.1:47823/ > $S/31-agent.txt ) &
sleep 2.5; $B/Mouse click 788 55; sleep 1; away; $B/Mouse chord 34 0 0; sleep 2; shot 31c-agent-hotkey-open; sleep 2.5; shot 31d-agent-after-3s
pkill -x curl; sleep 1

# 暂存器：空的 → 从访达拖一个文件进来 → 右键菜单 → 移除
away; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; shot 32-shelf-empty; away
mkdir -p ~/shelf-test && echo hello > ~/shelf-test/hello.txt && cp $S/00-first-launch.png ~/shelf-test/photo.png
osascript -e 'tell application "Finder"
  activate
  open folder "shelf-test" of home
  set current view of front window to icon view
  set bounds of front window to {200, 300, 800, 650}
end tell' > $S/32-finder.txt 2>&1
sleep 2; shot 32b-finder
FX=$(osascript -e 'tell application "Finder" to get position of file "photo.png" of folder "shelf-test" of home' 2>>$S/32-finder.txt); echo "photo.png position: $FX" >> $S/32-finder.txt
PX=563; PY=400   # photo.png 的图标在屏幕上的位置，照截图量的
$B/Mouse down $PX $PY; sleep 0.3
for t in 1 2 3 4 5 6 7 8 9 10; do $B/Mouse move $(( PX + (560-PX)*t/10 )) $(( PY + (100-PY)*t/10 )); sleep 0.08; done
sleep 1.5; shot 32c-dragging; $B/Mouse move 600 100; $B/Mouse move 565 105; sleep 0.3; $B/Mouse up 565 105; sleep 2; shot 32d-dropped
away; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; shot 32e-shelf-reopened
$B/Mouse rclick 410 95; sleep 2; shot 32f-shelf-context-menu; $B/Mouse key 53 0 0; sleep 1
away; shot 32g-after-menu
osascript -e 'tell application "Finder" to close every window' 2>/dev/null

# 日历打开、镜子打开、还没问过权限：刘海里应该写着需要日历权限和「允许」→ 点「允许」→ 弹窗里点不允许 → 再展开，应该变成「打开系统设置」
stop; defaults write "$PREFS" showCalendar -bool YES; defaults write "$PREFS" showMirror -bool YES; defaults write "$PREFS" openShelfByDefault -bool NO; start
away; $B/Mouse click $CX 8; sleep 3; shot 33-calendar-not-asked
$B/Mouse click 700 131; sleep 3; shot 33b-after-allow
$B/Mouse click $CX 316; sleep 2; shot 33c-reminders; $B/Mouse click $CX 316; sleep 2; away
$B/Mouse click $CX 8; sleep 3; shot 33d-calendar-denied
$B/Mouse click 297 15; sleep 1; $B/Mouse click 690 15; sleep 3; shot 33e-after-mirror-click
$B/Mouse click 455 280; sleep 2; shot 33f-camera-denied

# 引导页：欢迎 → 辅助功能 → 音乐 → 返回到辅助功能 → 音乐 → 完成
stop; defaults delete "$PREFS"; start
$B/Mouse click $CX 467; sleep 2; shot 34-onboarding-1
$B/Mouse click 483 528; sleep 2; shot 34-onboarding-2
$B/Mouse click 338 93; sleep 2; shot 34-onboarding-3-back
$B/Mouse click 483 528; sleep 2; $B/Mouse click $CX 636; sleep 2; shot 34-onboarding-4
$B/Mouse click $CX 640; sleep 3; shot 34-onboarding-5-closed
stop; defaults write "$PREFS" firstLaunch -bool NO; start
