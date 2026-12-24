#!/bin/bash
# 走加了动画以后的操作：快速进出、动画没播完就点、连点两下、重新启动刘海、关掉悬停打开、电池小窗、拖进度条、旁白。单独跑：把 ci/walk6.sh 写进 ci/only。只截图（shots/6x-…png）。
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

# 1. 快速进出
for n in 1 2 3 4; do $B/Mouse hover $CX 8; $B/Mouse move $CX 600; done; sleep 1.5; shot 60-flick-through
for n in 1 2 3; do $B/Mouse hover $CX 8; sleep 0.45; $B/Mouse move $CX 600; sleep 0.2; done; sleep 1.5; shot 60b-in-out-ends-outside
$B/Mouse hover $CX 8; sleep 2; $B/Mouse move $CX 600; sleep 0.2; $B/Mouse hover $CX 60; sleep 1.5; shot 60c-back-while-closing
away; shot 60d-away

# 2. 动画没播完就点
$B/Mouse click $CX 8; sleep 2; echo "-- 点暂存器标签后马上点原来播放按钮的位置" >> $S/fakeplayer.txt
$B/Mouse click 297 15; $B/Mouse click 582 154; sleep 1.5; shot 61-click-old-page
$B/Mouse click 247 15; $B/Mouse click 297 15; $B/Mouse click 247 15; sleep 1.5; shot 61b-tabs-fast
echo "-- 连点三下播放暂停" >> $S/fakeplayer.txt; for n in 1 2 3; do $B/Mouse click 582 154; done; sleep 2; shot 61c-pause-x3
$B/Mouse click 582 154; sleep 1; echo "-- 连点四下下一首" >> $S/fakeplayer.txt; for n in 1 2 3 4; do $B/Mouse click 622 154; done; sleep 2; shot 61d-next-x4

# 3. 拖进度条：从 1/4 拖到 3/4
echo "-- 拖进度条" >> $S/fakeplayer.txt; $B/Mouse down 480 124; sleep 0.2; for x in 520 560 600 640 680; do $B/Mouse move $x 124; sleep 0.05; done; sleep 0.4; shot 62-dragging-slider; $B/Mouse up 680 124; sleep 0.3; shot 62b-just-released; sleep 1.5; shot 62c-later
PID=$(pgrep -x LiuHai); $B/Mouse ax $PID 0 > $S/63-ax-home.txt; $B/Mouse hover 724 15; sleep 1; shot 63-hover-gear
$B/Mouse click 297 15; sleep 1; $B/Mouse ax $PID 0 > $S/63-ax-shelf.txt

# 4. 电池小窗：点开 → 鼠标直接移到屏幕下面 → 几秒后还在不在；Esc；点别处
$B/Mouse click 770 15; sleep 1.5; shot 64-battery; $B/Mouse move $CX 600; sleep 3; shot 64b-battery-mouse-away
$B/Mouse key 53 0 0; sleep 1.5; shot 64c-battery-esc; $B/Mouse click $CX 600; sleep 2; shot 64d-battery-click-outside

# 5. 连点两下允许：第二个请求不能跟着被允许
away; ask "npm test" 65-a; sleep 0.3; ask "git push --force" 65-b; sleep 3; $B/Mouse click 735 172; $B/Mouse click 735 172; sleep 0.5; say "double click allow: first [$(cat $S/65-a.txt)] second [$(cat $S/65-b.txt)]"; shot 65-after-double-click
$B/Mouse ax $PID 0 > $S/63-ax-agent.txt; pkill -x curl; sleep 1.5; shot 65b-cancelled
# 收着、鼠标刚好正在展开时来请求
away; $B/Mouse hover $CX 8; sleep 0.35; ask "ls" 65-c; sleep 2; shot 65c-ask-while-opening; $B/Mouse move $CX 600; sleep 1.5; shot 65d-ask-mouse-away
pkill -x curl; sleep 2; shot 65e-after-cancel

# 6. 菜单栏的刘海图标 → 菜单；重新启动
away; $B/ListItems > $S/66-items.txt; X=$(awk '/LiuHai|liuhai/ { print int($2 + $4/2); exit }' $S/66-items.txt); say "icon x: $X"
if [ -n "$X" ]; then
  $B/Mouse click $X 12; sleep 1.2; shot 66-menu
  $B/Mouse click $((X+30)) 78; sleep 10; shot 66b-after-restart; say "restart: $PID -> $(pgrep -x LiuHai | tr '\n' ' ')"
  $B/Mouse key 53 0 0; ask "ls" 66-ask; sleep 3; shot 66c-ask-after-restart; pkill -x curl; sleep 1
fi

# 7. 关掉“鼠标移上去时打开”：停着、点一下、移开、双指下滑
stop; defaults write "$PREFS" openNotchOnHover -bool NO; start; away
$B/Mouse hover $CX 8; sleep 2; shot 67-hover-off; $B/Mouse click $CX 8; sleep 1.5; shot 67b-click; away; shot 67c-away
$B/Mouse scroll $CX 8 6; sleep 1.5; shot 67d-swipe-down; $B/Mouse scroll $CX 100 -6; sleep 1.5; shot 67e-swipe-up; away
$B/Mouse click $CX 8; sleep 1.5; $B/Mouse key 53 0 0; sleep 1; shot 67f-esc-open-notch
stop; defaults write "$PREFS" openNotchOnHover -bool YES

# 8. 音乐来源选成没装的 Spotify
defaults write "$PREFS" mediaController -string '"Spotify"'; defaults read "$PREFS" mediaController >> $S/result.txt; start; away; $B/Mouse click $CX 8; sleep 2; shot 68-spotify-not-installed; $B/Mouse click 582 154; sleep 2; shot 68b-play-clicked
$B/Mouse click 724 15; sleep 3; away; $B/Mouse click 188 134; sleep 1; shot 68c-media-settings
stop; defaults delete "$PREFS" mediaController; pkill -x FakePlayer
defaults write com.apple.universalaccess reduceMotion -bool true
