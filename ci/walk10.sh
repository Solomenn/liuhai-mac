#!/bin/bash
# 确认 ci/walk9.sh 里可疑的几处：快速查看、点有子菜单的菜单项、点日程、按钮布局。单独跑：把 ci/walk10.sh 写进 ci/only。只截图（shots/Ax-…png）。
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
wins() { osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); ObjC.import("Foundation"); const l=ObjC.deepUnwrap($.CFBridgingRelease($.CGWindowListCopyWindowInfo(1,0))); l.filter(w=>w.kCGWindowLayer<1000).map(w=>w.kCGWindowOwnerName+" L"+w.kCGWindowLayer+" "+JSON.stringify(w.kCGWindowBounds)).join("\n")' > $S/$1.txt 2>&1; }
item 178; sleep 5; shot A1-quicklook-5s; wins A1-wins; $B/Mouse key 53 0 0
openshelf; $B/Mouse click 440 95; sleep 0.5; $B/Mouse rclick 440 95; sleep 1.2; $B/Mouse click 483 178; sleep 5; shot A1b-quicklook-again; $B/Mouse key 53 0 0
item 130; sleep 1; shot A2-click-openwith; $B/Mouse key 53 0 0; sleep 1
item 248; sleep 1; shot A2b-click-image-actions; $B/Mouse key 53 0 0; sleep 1
item 106; sleep 5; shot A3-open; killall Preview 2>/dev/null; sleep 1
openshelf; $B/Mouse dclick 440 95; sleep 5; shot A3b-double-click; killall Preview 2>/dev/null
osascript -e 'tell application "Finder" to close every window' 2>/dev/null; away

stop; defaults write "$PREFS" showCalendar -bool YES; start; away; $B/Mouse click $CX 8; sleep 3; $B/Mouse click 750 70; sleep 2; shot A4-click-25; $B/Mouse click 710 70; sleep 2; shot A4b-click-24; $B/Mouse click 680 110; sleep 8; shot A4c-click-event; say "Calendar running: $(pgrep -x Calendar || echo no)"; killall Calendar 2>/dev/null; away
stop; defaults write "$PREFS" showCalendar -bool NO; defaults delete "$PREFS" musicControlSlots; start

$B/Mouse click $CX 8; sleep 2; $B/Mouse click 724 15; sleep 3; away; $B/Mouse click 188 182; sleep 1; $B/Mouse scroll 620 400 -40; sleep 1
$B/Mouse click 430 430; sleep 1; shot A5-add-shuffle; $B/Mouse click 716 430; sleep 1; shot A5b-add-repeat; $B/Mouse click 788 430; sleep 1; shot A5c-add-favorite-when-full; $B/Mouse click 502 430; sleep 1; shot A5d-add-previous-again
$B/Mouse scroll 600 430 0; $B/Mouse click 806 512; sleep 1; shot A5e-reset
$B/Mouse down 536 326; sleep 0.3; for x in 560 600 640 670 700 716; do $B/Mouse move $x 322; sleep 0.08; done; sleep 0.8; shot A6-dragging-to-trash; $B/Mouse up 716 322; sleep 1; shot A6b-cleared
stop; defaults delete "$PREFS" musicControlSlots; defaults write com.apple.universalaccess reduceMotion -bool true
