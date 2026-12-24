#!/bin/bash
# 录动画：每个动作录一段屏幕（shots/m-….mov），拿回去拆成一帧一帧看。单独跑：把 ci/motion.sh 写进 ci/only。
# 传环境变量 REDUCE=1 → 先打开系统的「减弱动态效果」再录（文件名前面是 r-）
cd "$(dirname "$0")/.."
S=shots; B=build; APP=$B/LiuHai.app; CX=512
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
say() { echo "$*" >> $S/result.txt; }
stop() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; pkill -9 -f mediaremote-adapter; sleep 2; }
start() { $APP/Contents/MacOS/LiuHai -AppleLanguages "(zh-Hans)" >> $S/app-stdout.txt 2>&1 & sleep 9; }
rec() { screencapture -v -V "$2" "$S/$P$1.mov" & R=$!; sleep 1.5; }   # rec 名字 秒数：开始录，马上返回
done_rec() { wait $R; }
away() { $B/Mouse move $CX 600; sleep 1.5; }
ask() { curl -s --max-time 70 -X POST -H 'Content-Type: application/json' -d "{\"cwd\":\"/Users/me/app\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$1\"}}" http://127.0.0.1:47823/claude-code/permission-request > /dev/null & }

stop; pkill -x FakePlayer; pkill -x DummyStatus; $B/Mouse release 0 0
for n in 1 2 3; do $B/Mouse click 453 280; sleep 0.6; $B/Mouse click $CX 316; sleep 0.6; done
defaults write "$PREFS" firstLaunch -bool NO; defaults write "$PREFS" openShelfByDefault -bool NO; defaults write "$PREFS" boringShelf -bool YES
defaults write "$PREFS" hudReplacement -bool YES
$B/FakePlayer "$PWD/$B/tone.wav" > $S/fakeplayer.txt 2>&1 &
sleep 3

run() {
  stop; start; away
  rec 1-open-close 7;  $B/Mouse hover $CX 8; sleep 2.6; $B/Mouse move $CX 600; done_rec
  $B/Mouse click $CX 8; sleep 2
  rec 2-tabs 6;        $B/Mouse click 297 15; sleep 1.5; $B/Mouse click 247 15; done_rec
  rec 3-pause-play 6;  $B/Mouse click 582 154; sleep 1.8; $B/Mouse click 582 154; done_rec
  rec 4-next-song 6;   $B/Mouse click 622 154; done_rec
  screencapture -x $S/${P}home.png; away
  rec 5-lyrics 14; done_rec
  rec 6-agent 12; ask "npm test"; ask "git push --force"; sleep 3; $B/Mouse click 288 172; sleep 2.5; $B/Mouse click 735 172; done_rec
  away; rec 7-volume 6; $B/Mouse media 1 0; sleep 0.5; $B/Mouse media 1 0; sleep 0.5; $B/Mouse media 0 0; done_rec
  rm -rf ~/shelf-test; mkdir -p ~/shelf-test; echo hello > ~/shelf-test/hello.txt; screencapture -x ~/shelf-test/photo.png
  osascript -e 'tell application "Finder"
    activate
    open folder "shelf-test" of home
    set current view of front window to icon view
    set bounds of front window to {200, 300, 800, 650}
  end tell' > /dev/null 2>&1
  sleep 2
  rec 8-shelf-drop 8; $B/Mouse down 563 400; sleep 0.3
  for t in 1 2 3 4 5 6 7 8 9 10; do $B/Mouse move $((563 + 37*t/10)) $((400 - 300*t/10)); sleep 0.05; done
  sleep 1.2; $B/Mouse up 600 100; done_rec
  $B/Mouse hover 600 110; sleep 1; screencapture -x $S/${P}shelf.png
  rec 9-shelf-remove 7; $B/Mouse rclick 440 95; sleep 1.2; $B/Mouse click 483 366; done_rec
  osascript -e 'tell application "Finder" to close every window' 2>/dev/null; away
  screencapture -x $S/${P}end.png
}
P=m-; run
if [ "${REDUCE:-}" = 1 ] || [ -f ci/motion-reduce ]; then
  sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "select 1" > /dev/null
  defaults write com.apple.universalaccess reduceMotion -bool true 2>> $S/result.txt; sleep 1
  say "reduce motion: $(osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion')"
  P=r-; run
  defaults write com.apple.universalaccess reduceMotion -bool false 2>/dev/null
fi
pkill -x FakePlayer; defaults write "$PREFS" hudReplacement -bool NO; stop
