#!/bin/bash
# 走 2026-12-24 改的 9 处。单独跑：把 ci/walk5.sh 写进 ci/only。只截图（shots/5x-…png）。
cd "$(dirname "$0")/.."
export LIUHAI_FAKE_BATTERY=1   # 测试机没有电池，当成有：截图里点的位置是照有电池时量的
S=shots; B=build; CX=512
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
shot() { screencapture -x "$S/$1.png"; }
say() { echo "$*" >> $S/result.txt; }
stop() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; sleep 2; }
away() { $B/Mouse move $CX 600; sleep 1.5; }
drag() { # drag 目标x 目标y [起点x]：把访达里的文件（默认 photo.png，450 是 hello.txt）拖到目标上，停住 1.5 秒（还没松开）
  local F=${3:-563}; $B/Mouse down $F 400; sleep 0.3
  for t in 1 2 3 4 5 6 7 8 9 10; do $B/Mouse move $(($F + ($1-$F)*t/10)) $((400 + ($2-400)*t/10)); sleep 0.08; done
  sleep 1.5
}
stop; pkill -x FakePlayer; pkill -x DummyStatus; $B/Mouse release 0 0
for n in 1 2 3; do $B/Mouse click 453 280; sleep 0.6; $B/Mouse click $CX 316; sleep 0.6; done
osascript -e 'tell application "Finder" to close every window' 2>/dev/null

defaults write "$PREFS" boringShelf -bool YES; $B/Mouse key 53 0 0; $B/Mouse release 0 0; sleep 1
( cd build && rm -f t.zip && ditto -c -k --keepParent LiuHai.app t.zip )
LH_ZIP=$PWD/build/t.zip bash install.sh > $S/50-install.txt 2>&1; sleep 8
# 再装一次（更新）：运行的要换成新的那个，旧版的后台小程序不能留着
OLD=$(pgrep -x LiuHai); LH_ZIP=$PWD/build/t.zip bash install.sh > $S/50-update.txt 2>&1; say "update exit: $?"; sleep 6; NEW=$(pgrep -x LiuHai)
[ -n "$NEW" ] && [ "$OLD" != "$NEW" ] && say "new version running after update: yes" || say "new version running after update: no ($OLD -> $NEW)"
say "adapters after update: $(pgrep -f /Applications/LiuHai.app/Contents/Resources/mediaremote-adapter | wc -l)"; away

# 6、7：重复打开；没放歌时按 ⌃⌥H
$B/Mouse chord 4 0 0; sleep 1; shot 50-hotkey-no-music; sleep 3
open /Applications/LiuHai.app; sleep 2.5; shot 50b-opened-again
$B/Mouse cmd 13 0 0; $B/Mouse release 0 0; sleep 1.5; shot 50c-closed-settings

# 1：点一下选中、⌘ 点多选、点空白取消
rm -rf ~/shelf-test; mkdir -p ~/shelf-test; echo hello > ~/shelf-test/hello.txt; screencapture -x ~/shelf-test/photo.png
osascript -e 'tell application "Finder"
  activate
  open folder "shelf-test" of home
  set current view of front window to icon view
  set bounds of front window to {200, 300, 800, 650}
end tell' > /dev/null 2>&1
sleep 2; shot 51-finder
drag 600 100; $B/Mouse up 600 100; sleep 2; away
drag 700 100 450; $B/Mouse up 700 100; sleep 2; away
openshelf() { $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; }
openshelf; shot 51b-shelf
$B/Mouse click 440 95; sleep 1; shot 51c-click
$B/Mouse cmdclick 553 95; $B/Mouse release 0 0; sleep 1; shot 51d-cmd-click
$B/Mouse click 760 95; sleep 1; shot 51e-click-blank

# 8：压缩成功；原文件读不了时压缩失败
$B/Mouse rclick 440 95; sleep 1.5; $B/Mouse click 483 283; sleep 3; shot 52-compressed
chmod 000 ~/shelf-test/photo.png; away; openshelf
$B/Mouse rclick 440 95; sleep 1.5; $B/Mouse click 483 283; sleep 3; shot 52b-compress-failed
$B/Mouse key 36 0 0; sleep 1.5; chmod 644 ~/shelf-test/photo.png; shot 52c-after-ok

# 3：点 AirDrop 方块 → 选文件的窗口；Esc
away; openshelf; $B/Mouse click 293 95; sleep 3; shot 53-airdrop-panel
$B/Mouse key 53 0 0; sleep 2; shot 53b-after-esc

# 5：原文件删掉
away; rm -f ~/shelf-test/hello.txt; openshelf; sleep 1; shot 54-missing
$B/Mouse rclick 553 95; sleep 1.5; shot 54b-missing-menu; $B/Mouse key 53 0 0; sleep 1

# 2：agent 等回答时拖文件过来
echo two > ~/shelf-test/hello.txt; away; sleep 1
( curl -s --max-time 70 -X POST -H 'Content-Type: application/json' -d '{"cwd":"/Users/me/app","tool_name":"Bash","tool_input":{"command":"npm test"}}' http://127.0.0.1:47823/claude-code/permission-request > $S/55-agent.txt ) &
sleep 2.5; echo three > ~/shelf-test/a.txt; sleep 1
drag 600 100 450; shot 55-drag-over-agent; $B/Mouse up 600 100; sleep 2; shot 55b-dropped
$B/Mouse move 520 120; sleep 1; $B/Mouse chord 36 0 0; $B/Mouse release 0 0; sleep 1.5; say "agent reply after drop: [$(cat $S/55-agent.txt)]"
away; openshelf; shot 55c-shelf-after

# 4：设置里关掉暂存器
stop; defaults write "$PREFS" boringShelf -bool NO; open /Applications/LiuHai.app; sleep 8
drag 600 100; shot 56-drag-shelf-off; $B/Mouse up 600 100; sleep 2; shot 56b-after
away; defaults write "$PREFS" boringShelf -bool YES

# 9：README 里的卸载命令，从 README 里原样取出来运行（“卸载”那一节的第二段代码）
if [ "$(python3 -c 'print(open("README.md").read().split("## 卸载")[1].count("```bash"))')" = 2 ]; then
  python3 -c 'print(open("README.md").read().split("## 卸载")[1].split("```bash")[2].split("```")[0])' > /tmp/uninstall.sh
  ps -axo pid,ppid,lstart,command | grep -i "[l]iuhai" > $S/57-ps-before.txt; pkill -9 -f build/LiuHai.app/
  bash /tmp/uninstall.sh > $S/57-uninstall.txt 2>&1; sleep 2
  for f in /Applications/LiuHai.app ~/Library/Keychains/liuhai-signing.keychain-db ~/Library/Containers/com.solomenn.liuhai; do [ -e "$f" ] && say "left: $f" || say "gone: $f"; done
  pgrep -f "/LiuHai.app/" > /dev/null && say "still running after uninstall"; ps -axo pid,ppid,lstart,command | grep -i "[l]iuhai" > $S/57-ps-after.txt; security list-keychains -d user >> $S/result.txt
fi
osascript -e 'tell application "Finder" to close every window' 2>/dev/null
# 卸载时把辅助功能权限也关了 → 重新打开，后面别的测试要用
sudo python3 ci/grant.py "$PWD" > /dev/null; sudo killall tccd; defaults write "$PREFS" firstLaunch -bool NO
