#!/bin/bash
# 走 ci/walk6.sh 没点准的几步，加上别的程序全屏时来 agent 请求。单独跑：把 ci/walk7.sh 写进 ci/only。只截图（shots/7x-…png）。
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
stop; pkill -x FakePlayer; pkill -x DummyStatus; $B/Mouse release 0 0
for n in 1 2 3; do $B/Mouse click 453 280; sleep 0.6; $B/Mouse click $CX 316; sleep 0.6; done
defaults write "$PREFS" firstLaunch -bool NO; defaults write "$PREFS" openShelfByDefault -bool NO; defaults write "$PREFS" boringShelf -bool YES; defaults write "$PREFS" showMirror -bool NO; defaults write "$PREFS" showCalendar -bool NO; defaults write "$PREFS" openNotchOnHover -bool YES
$B/FakePlayer "$PWD/$B/tone.wav" > $S/fakeplayer.txt 2>&1 & sleep 3; start; away

# 1. 拖进度条
$B/Mouse click $CX 8; sleep 2; shot 70-before
$B/Mouse down 480 108; sleep 0.2; for x in 520 560 600 640 680; do $B/Mouse move $x 108; sleep 0.05; done; sleep 0.4; shot 70b-dragging; $B/Mouse up 680 108; sleep 0.3; shot 70c-just-released; sleep 1.5; shot 70d-later
$B/Mouse hover 298 110; sleep 1; shot 70e-hover-cover; $B/Mouse click 298 110; sleep 2; shot 70f-click-cover; away

# 2. 连点两下允许
ask "npm test" 71-a; sleep 0.3; ask "git push --force" 71-b; sleep 3; $B/Mouse click 735 172; $B/Mouse click 735 172; sleep 0.5; say "double click allow: first [$(cat $S/71-a.txt)] second [$(cat $S/71-b.txt)]"; shot 71-after-double-click
pkill -x curl; sleep 2; away

# 3. 电池小窗：再点一次电池；鼠标进小窗再出来
$B/Mouse click $CX 8; sleep 2; $B/Mouse click 770 15; sleep 1.2; $B/Mouse click 770 15; sleep 1.2; shot 72-battery-click-again
$B/Mouse click $CX 100; sleep 1; $B/Mouse click 770 15; sleep 1.2; $B/Mouse hover 720 100; sleep 0.6; $B/Mouse hover 720 400; sleep 2; shot 72b-battery-in-and-out; away

# 4. 菜单栏图标的菜单、重新启动
PID=$(pgrep -x LiuHai); $B/Mouse click 747 12; sleep 1.2; shot 73-menu; $B/Mouse hover 780 80; sleep 0.5; shot 73b-menu-restart; $B/Mouse click 780 80; sleep 10; shot 73c-after-restart; say "restart: $PID -> $(pgrep -x LiuHai | tr '\n' ' ')"
$B/Mouse key 53 0 0; ask "ls" 73-ask; sleep 3; shot 73d-ask-after-restart; pkill -x curl; sleep 1; stop

# 5. 访达全屏：收着的刘海、鼠标移上去、来请求
start; away
osascript -e 'tell application "Finder"
  activate
  open folder "shelf-test" of home
  set bounds of front window to {200, 300, 800, 650}
end tell' > /dev/null 2>&1
sleep 2; $B/Mouse click 272 326; sleep 4; $B/Mouse move $CX 600; sleep 1; shot 74-fullscreen
ask "npm test" 74-ask; sleep 3; shot 74b-fullscreen-ask; $B/Mouse click 788 55; sleep 1; away; shot 74c-fullscreen-collapsed; $B/Mouse hover $CX 3; sleep 2; shot 74d-fullscreen-hover
pkill -x curl; sleep 1.5; away; $B/Mouse hover $CX 3; sleep 2; shot 74e-fullscreen-hover-no-ask; away; killall Finder; sleep 3

# 6. 音乐来源选成没装的 Spotify
stop; defaults write "$PREFS" mediaController -string "Spotify"; start; away; $B/Mouse click $CX 8; sleep 2; shot 75-spotify; $B/Mouse click 582 154; sleep 2; shot 75b-play-clicked; $B/Mouse click 298 110; sleep 2; shot 75c-cover-clicked
$B/Mouse click 724 15; sleep 3; away; $B/Mouse click 188 148; sleep 1; shot 75d-media-settings
stop; defaults delete "$PREFS" mediaController; pkill -x FakePlayer
defaults write com.apple.universalaccess reduceMotion -bool true
