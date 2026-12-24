#!/bin/bash
# 走 2026-12-24 第三次改的 7 处：快速查看、子菜单、转换图片、按钮布局、改名、打开以后收起刘海。单独跑：把 ci/walk11.sh 写进 ci/only。只截图（shots/Bx-…png）。
cd "$(dirname "$0")/.."
export LIUHAI_FAKE_BATTERY=1   # 测试机没有电池，当成有：截图里点的位置是照有电池时量的
S=shots; B=build; APP=$B/LiuHai.app; CX=512
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
shot() { screencapture -x "$S/$1.png"; }
say() { echo "$*" >> $S/result.txt; }
stop() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; pkill -9 -f mediaremote-adapter; sleep 2; }
start() { $APP/Contents/MacOS/LiuHai -AppleLanguages "(zh-Hans)" >> $S/app-stdout.txt 2>&1 & sleep 9; }
away() { $B/Mouse move $CX 600; sleep 1.5; }
ask() { curl -s --max-time 40 -X POST -H 'Content-Type: application/json' -d "{\"cwd\":\"/Users/me/app\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$1\"}}" http://127.0.0.1:47823/claude-code/permission-request > "$S/$2.txt" & }
defaults write com.apple.universalaccess reduceMotion -bool false; killall cfprefsd; sleep 1
stop; pkill -x FakePlayer; pkill -x DummyStatus; $B/Mouse release 0 0; killall Finder; sleep 2
for n in 1 2 3; do $B/Mouse click 453 280; sleep 0.6; $B/Mouse click $CX 316; sleep 0.6; done
defaults write "$PREFS" firstLaunch -bool NO; defaults write "$PREFS" openShelfByDefault -bool NO; defaults write "$PREFS" boringShelf -bool YES; defaults write "$PREFS" showMirror -bool NO; defaults write "$PREFS" showCalendar -bool NO; defaults delete "$PREFS" mediaController
find ~/Library/Containers/com.solomenn.liuhai/Data/Library/Application\ Support -ipath '*shelf*' -type f -delete 2>/dev/null
start; away
rm -rf ~/shelf-in ~/shelf-out; mkdir -p ~/shelf-in ~/shelf-out; screencapture -x ~/shelf-in/photo.png
finder() { osascript -e "tell application \"Finder\"
  activate
  close every window
  open folder \"$1\" of home
  set current view of front window to icon view
  set bounds of front window to {200, 300, 800, 650}
end tell" > /dev/null 2>&1; sleep 2; }
openshelf() { $B/Mouse move $CX 600; sleep 1.5; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; }
item() { openshelf; $B/Mouse rclick 440 95; sleep 1.2; $B/Mouse click 483 $1; }   # item y：右键第一个文件，点菜单里 y 这一项
list() { say "$1 in: $(ls ~/shelf-in | tr '\n' ' ') out: $(ls ~/shelf-out | tr '\n' ' ')"; }

finder shelf-in; $B/Mouse down 450 400; sleep 0.3; for t in 1 2 3 4 5 6 7 8 9 10; do $B/Mouse move $((450+15*t)) $((400-30*t)); sleep 0.05; done; sleep 1; $B/Mouse up 600 100; sleep 2
# 1 快速查看
item 178; sleep 3; shot B1-quicklook; $B/Mouse key 53 0 0; sleep 1.5; shot B1b-esc
item 178; sleep 2; $B/Mouse key 49 0 0; sleep 1.5; shot B1c-space-closes
# 2 点有子菜单的菜单项
item 130; sleep 1; shot B2-click-openwith; $B/Mouse key 53 0 0; $B/Mouse key 53 0 0; sleep 1
item 248; sleep 1; shot B2b-click-image-actions; $B/Mouse click 620 272; sleep 2; shot B3-convert
# 7 自定义大小（下拉菜单 图片大小：选第 5 项）；3 转换完展开暂存器
$B/Mouse click 517 306; sleep 1; for n in 1 2 3 4; do $B/Mouse key 125 0 0; done; $B/Mouse key 36 0 0; sleep 1; shot B7-custom-empty
$B/Mouse click 650 306; sleep 0.5; $B/Mouse key 0 0 0; $B/Mouse key 18 0 0; $B/Mouse key 29 0 0; $B/Mouse key 29 0 0; sleep 0.5; shot B7b-typed-a100; $B/Mouse key 36 0 0; sleep 3; shot B3b-converted; away
# 生成 PDF、压缩
item 248; sleep 1; $B/Mouse click 620 296; sleep 3; shot B3c-pdf; away; item 283; sleep 3; shot B3d-zip; away
# 5 改名：打开 → 直接打字 → 回车；再改成已经有的名字；取消
item 307; sleep 2; shot B5-rename; $B/Mouse key 0 0 0; $B/Mouse key 11 0 0; sleep 0.5; shot B5b-typed; $B/Mouse key 36 0 0; sleep 3; shot B5c-renamed; list rename
echo x > ~/shelf-in/a.png; item 307; sleep 2; $B/Mouse key 0 0 0; sleep 0.3; $B/Mouse key 36 0 0; sleep 2.5; shot B5d-name-taken; $B/Mouse key 36 0 0; sleep 1; list name-taken
item 307; sleep 2; $B/Mouse key 0 0 0; $B/Mouse key 53 0 0; sleep 1; shot B5e-cancelled; list cancelled
# 6 打开以后收起
openshelf; $B/Mouse dclick 440 95; sleep 4; shot B6-double-click; killall Preview 2>/dev/null
item 154; sleep 2.5; shot B6b-show-in-finder; osascript -e 'tell application "Finder" to close every window' 2>/dev/null; away
stop; defaults write "$PREFS" showCalendar -bool YES; start; away; $B/Mouse click $CX 8; sleep 3; $B/Mouse click 720 110; sleep 6; shot B6c-calendar; killall Calendar 2>/dev/null; away
stop; defaults write "$PREFS" showCalendar -bool NO; defaults delete "$PREFS" musicControlSlots; start
# 4 按钮布局；齿轮
$B/Mouse click $CX 8; sleep 2; $B/Mouse click 724 15; sleep 2.5; shot B6d-gear; $B/Mouse click 188 182; sleep 1; $B/Mouse scroll 620 400 -40; sleep 1
$B/Mouse click 502 430; sleep 1; shot B4-click-existing; $B/Mouse click 430 430; sleep 0.7; $B/Mouse click 716 430; sleep 0.7; $B/Mouse click 788 430; sleep 1; shot B4b-full-click-favorite
stop; defaults delete "$PREFS" musicControlSlots; defaults write com.apple.universalaccess reduceMotion -bool true
