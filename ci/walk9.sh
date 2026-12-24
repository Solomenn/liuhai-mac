#!/bin/bash
# 走暂存器右键菜单的每一项、把文件拖出去、日历、设置里的按钮布局和快捷键。单独跑：把 ci/walk9.sh 写进 ci/only。只截图（shots/9x-…png）。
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
openshelf; shot 90-shelf; $B/Mouse rclick 440 95; sleep 1.2; shot 90b-menu; $B/Mouse key 53 0 0; sleep 1
item 178; sleep 2.5; shot 91-quicklook; $B/Mouse move $CX 600; sleep 2; shot 91b-quicklook-mouse-away; $B/Mouse key 53 0 0; sleep 1; shot 91c-quicklook-esc
item 213; sleep 2; shot 92-share; $B/Mouse key 53 0 0; sleep 1; $B/Mouse move $CX 600; sleep 2; shot 92b-share-esc-away
item 307; sleep 2.5; shot 93-rename; $B/Mouse key 0 0 0; $B/Mouse key 11 0 0; sleep 0.5; shot 93b-rename-typed; $B/Mouse key 36 0 0; sleep 2; shot 93c-rename-done; list rename; openshelf; shot 93d-shelf-after-rename
openshelf; $B/Mouse rclick 440 95; sleep 1.2; $B/Mouse hover 483 248; sleep 1; shot 94-image-submenu; $B/Mouse key 124 0 0; sleep 0.3; $B/Mouse key 125 0 0; sleep 0.3; shot 94a-submenu-key; $B/Mouse key 36 0 0; sleep 2.5; shot 94b-convert; $B/Mouse key 36 0 0; sleep 3; shot 94c-convert-done; openshelf; shot 94d-shelf-after-convert
item 331; sleep 1; shot 95-copied; finder shelf-out; $B/Mouse cmd 9 0 0; $B/Mouse release 0 0; sleep 2; shot 95b-pasted; list copy-paste
rm -f ~/shelf-out/*
item 130; sleep 1.5; shot 96-openwith; $B/Mouse key 53 0 0; $B/Mouse key 53 0 0; sleep 1
finder shelf-out; openshelf; $B/Mouse down 440 95; sleep 0.3; for t in 1 2 3 4 5 6 7 8 9 10; do $B/Mouse move $((440+16*t)) $((95+36*t)); sleep 0.08; done; sleep 1; shot 97-dragging-out; $B/Mouse up 600 455; sleep 2; shot 97b-dropped-out; list drag-out; openshelf; shot 97c-shelf-after-drag-out
osascript -e 'tell application "Finder" to close every window' 2>/dev/null; away

# 日历
stop; defaults write "$PREFS" showCalendar -bool YES; start; away; $B/Mouse click $CX 8; sleep 3; shot 98-calendar; $B/Mouse click 740 60; sleep 1.5; shot 98b-click-date; $B/Mouse click 700 110; sleep 3; shot 98c-click-event; killall Calendar; away
stop; defaults write "$PREFS" showCalendar -bool NO; start

# 设置
$B/Mouse click $CX 8; sleep 2; $B/Mouse click 724 15; sleep 3; away; $B/Mouse click 188 182; sleep 1; $B/Mouse scroll 620 400 -40; sleep 1; shot 99-slots; $B/Mouse ax $(pgrep -x LiuHai) 0 > $S/99-ax-settings.txt
$B/Mouse click 188 342; sleep 1; shot 99b-shortcuts; $B/Mouse click 188 406; sleep 1; $B/Mouse scroll 620 400 -40; sleep 1; shot 99c-advanced
stop; defaults write com.apple.universalaccess reduceMotion -bool true
