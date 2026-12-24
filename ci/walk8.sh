#!/bin/bash
# 走 2026-12-24 第二次改的 5 处：电池小窗、没装的音乐来源、旁白、没有电池、名字。单独跑：把 ci/walk8.sh 写进 ci/only。只截图（shots/8x-…png）。
cd "$(dirname "$0")/.."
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
$B/FakePlayer "$PWD/$B/tone.wav" > $S/fakeplayer.txt 2>&1 & sleep 3; stop; export LIUHAI_FAKE_BATTERY=1; start; away

# 3. 没有电池
stop; unset LIUHAI_FAKE_BATTERY; start; away; $B/Mouse click $CX 8; sleep 2; shot 83-no-battery; $B/Mouse click 786 15; sleep 3; away; shot 83b-gear-opens-settings; export LIUHAI_FAKE_BATTERY=1

# 4. 没装的 Spotify
stop; defaults write "$PREFS" mediaController -string "Spotify"; start; away; $B/Mouse chord 4 0 0; sleep 1; shot 84-hotkey; sleep 2; $B/Mouse click $CX 8; sleep 2; shot 84b-open; $B/Mouse click 582 154; sleep 2; $B/Mouse click 298 110; sleep 2; shot 84c-play-clicked
$B/Mouse click 724 15; sleep 3; away; $B/Mouse click 188 180; sleep 1.5; shot 84d-media-settings; $B/Mouse click 780 167; sleep 1.5; shot 84e-source-menu; $B/Mouse click 740 191; sleep 1; $B/Mouse key 53 0 0; sleep 1; shot 84f-after-click-youtube; say "source after clicking uninstalled: $(defaults read "$PREFS" mediaController)"
defaults delete "$PREFS" mediaController
