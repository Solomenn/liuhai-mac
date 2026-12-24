#!/bin/bash
# 走暂存器里的操作、拖文件时有 agent 请求、点 AirDrop 方块。单独跑：把 ci/walk4.sh 写进 ci/only。只截图（shots/4x-…png）。
cd "$(dirname "$0")/.."
export LIUHAI_FAKE_BATTERY=1   # 测试机没有电池，当成有：截图里点的位置是照有电池时量的
S=shots; B=build; CX=512
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
shot() { screencapture -x "$S/$1.png"; }
say() { echo "$*" >> $S/result.txt; }
stop() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; sleep 2; }
away() { $B/Mouse move $CX 600; sleep 1.5; }
drag() { # drag 目标x 目标y：把访达里的 photo.png 拖到目标上，停住 1.5 秒（还没松开）
  $B/Mouse down 563 400; sleep 0.3
  for t in 1 2 3 4 5 6 7 8 9 10; do $B/Mouse move $((563 + ($1-563)*t/10)) $((400 + ($2-400)*t/10)); sleep 0.08; done
  sleep 1.5
}
stop; pkill -x FakePlayer; pkill -x DummyStatus; $B/Mouse release 0 0
for n in 1 2 3; do $B/Mouse click 453 280; sleep 0.6; $B/Mouse click $CX 316; sleep 0.6; done
osascript -e 'tell application "Finder" to close every window' 2>/dev/null

defaults write "$PREFS" boringShelf -bool YES; $B/Mouse key 53 0 0; $B/Mouse release 0 0; sleep 1
open /Applications/LiuHai.app; sleep 8; away

# 6. 暂存器
shot 40-installed; mkdir -p ~/shelf-test && [ -f ~/shelf-test/hello.txt ] || echo hello > ~/shelf-test/hello.txt
cp $S/40-installed.png ~/shelf-test/photo.png
osascript -e 'tell application "Finder"
  activate
  open folder "shelf-test" of home
  set current view of front window to icon view
  set bounds of front window to {200, 300, 800, 650}
end tell' > /dev/null 2>&1
sleep 2; shot 45-finder
drag 600 100; $B/Mouse up 600 100; sleep 2; away
$B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; shot 45b-shelf
$B/Mouse click 440 95; sleep 1; shot 45c-selected
$B/Mouse key 51 0 0; sleep 1; shot 45d-after-delete-key
$B/Mouse key 49 0 0; sleep 1.5; shot 45e-after-space-key; $B/Mouse key 53 0 0; sleep 1
# 移除以后按 ⌘Z；松开 ⌘
$B/Mouse rclick 440 95; sleep 1.5; shot 45i-menu; $B/Mouse key 53 0 0; sleep 1
# 原文件被删掉以后，暂存器里那一个怎么样了
away; rm -f ~/shelf-test/photo.png; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 2; shot 45h-original-deleted
cp $S/40-installed.png ~/shelf-test/photo.png; sleep 1

# 7. agent 正等回答时拖文件过来
away; ( curl -s --max-time 70 -X POST -H 'Content-Type: application/json' -d '{"cwd":"/Users/me/app","tool_name":"Bash","tool_input":{"command":"npm test"}}' http://127.0.0.1:47823/claude-code/permission-request > $S/46-agent.txt ) &
sleep 2.5; shot 46a-agent; drag 600 100; shot 46-drag-over-agent; $B/Mouse up 600 100; sleep 2; shot 46b-dropped-on-agent
say "agent reply after drop: [$(cat $S/46-agent.txt)]"; lsof -nP -iTCP:47823 >> $S/result.txt; pkill -x curl; sleep 2; away; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; shot 46c-shelf-after
# 设置里关掉暂存器以后拖文件过来
stop; defaults write "$PREFS" boringShelf -bool NO; open /Applications/LiuHai.app; sleep 8
drag 600 100; shot 47-drag-shelf-off; $B/Mouse up 600 100; sleep 2; shot 47b-dropped-shelf-off
away; stop; defaults write "$PREFS" boringShelf -bool YES

# 9. 点一下 AirDrop 方块：打开选文件的窗口，刘海挡不挡它；按 Esc 取消
stop; open /Applications/LiuHai.app; sleep 8; osascript -e 'tell application "Finder" to close every window' 2>/dev/null
$B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; $B/Mouse click 293 95; sleep 3; shot 49-airdrop-click
away; shot 49b-airdrop-mouse-away; $B/Mouse key 53 0 0; sleep 1.5; shot 49c-airdrop-after-esc
stop
