#!/bin/bash
# 走安装脚本、重复打开、暂存器里的操作、媒体键、拖文件时有 agent 请求。单独跑：把 ci/walk3.sh 写进 ci/only。只截图（shots/4x-…png）。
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

# 1. 安装脚本：装两次（第二次等于更新）。签名要求要一样，沙盒声明要还在，装完要开着
( cd build && rm -f t.zip && ditto -c -k --keepParent LiuHai.app t.zip )
defaults write "$PREFS" firstLaunch -bool NO
for n in 1 2; do LH_ZIP=$PWD/build/t.zip bash install.sh > $S/40-install-$n.txt 2>&1; say "install $n exit: $?"; sleep 5; codesign -d -r- /Applications/LiuHai.app 2>&1 | grep designated > $S/40-req-$n.txt; done
cmp -s $S/40-req-1.txt $S/40-req-2.txt && say "same signature: yes" || say "same signature: no"
codesign --verify --deep --strict /Applications/LiuHai.app 2>&1 | head -3 > $S/40-verify.txt; say "verify lines: $(wc -l < $S/40-verify.txt)"
codesign -d --entitlements - /Applications/LiuHai.app 2>/dev/null | grep -c app-sandbox | xargs -I{} echo "sandbox entitlement: {}" >> $S/result.txt
pgrep -x LiuHai > /dev/null && say "installed app running: yes" || say "installed app running: no"
away; shot 40-installed; $B/Mouse click $CX 8; sleep 3; shot 40b-open; away

# 2. 软件已经开着，用户又在「应用程序」里双击它一次：看得到反应吗
open /Applications/LiuHai.app; sleep 2.5; shot 41-opened-again

# 3. Claude Code 钩子：安装脚本；刘海没开时钩子要马上结束、什么都不打印
export CLAUDE_SETTINGS=/tmp/cc-settings.json; rm -f $CLAUDE_SETTINGS
bash scripts/install-claude-code-hook.sh > $S/42-hook-install.txt 2>&1; say "hook install exit: $?"
HOOK=$(python3 -c 'import json;print(json.load(open("/tmp/cc-settings.json"))["hooks"]["PermissionRequest"][0]["hooks"][0]["command"])')
stop; T0=$(date +%s); OUT=$(echo '{"tool_name":"Bash","tool_input":{"command":"ls"}}' | sh -c "$HOOK"); say "hook without app: exit $? output [$OUT] seconds $(( $(date +%s) - T0 ))"
open /Applications/LiuHai.app; sleep 8

# 4. ⌃⌥H 短暂显示歌名：没放歌、放着歌
away; $B/Mouse chord 4 0 0; sleep 1; shot 43-hotkey-song-no-music
$B/FakePlayer "$PWD/$B/tone.wav" > /dev/null 2>&1 &
sleep 6; $B/Mouse chord 4 0 0; sleep 1; shot 43b-hotkey-song-music; sleep 3

# 5. 设置窗口：⌘, 打不打得开（刘海在后台）、⌘W 关不关得掉、关掉以后程序坞图标在不在
$B/Mouse rclick $CX 15; sleep 1.5; shot 44-right-click-notch; $B/Mouse key 53 0 0; sleep 1; away
$B/Mouse click $CX 8; sleep 2; $B/Mouse click 724 15; sleep 3; away; shot 44b-settings
$B/Mouse cmd 13 0 0; $B/Mouse release 0 0; sleep 1.5; shot 44c-after-cmd-w

# 6. 暂存器
mkdir -p ~/shelf-test && [ -f ~/shelf-test/hello.txt ] || echo hello > ~/shelf-test/hello.txt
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
$B/Mouse click 293 95; sleep 3; shot 45f-airdrop-click; $B/Mouse key 53 0 0; sleep 1.5; shot 45g-after-esc
# 原文件被删掉以后，暂存器里那一个怎么样了
away; rm -f ~/shelf-test/photo.png; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 2; shot 45h-original-deleted
cp $S/40-installed.png ~/shelf-test/photo.png; sleep 1

# 7. agent 正等回答时拖文件过来
away; ( curl -s --max-time 70 -X POST -H 'Content-Type: application/json' -d '{"cwd":"/Users/me/app","tool_name":"Bash","tool_input":{"command":"npm test"}}' http://127.0.0.1:47823/claude-code/permission-request > $S/46-agent.txt ) &
sleep 2.5; drag 600 100; shot 46-drag-over-agent; $B/Mouse up 600 100; sleep 2; shot 46b-dropped-on-agent
pkill -x curl; sleep 2; away; $B/Mouse click $CX 8; sleep 2; $B/Mouse click 297 15; sleep 1.5; shot 46c-shelf-after
# 设置里关掉暂存器以后拖文件过来
stop; defaults write "$PREFS" boringShelf -bool NO; open /Applications/LiuHai.app; sleep 8
drag 600 100; shot 47-drag-shelf-off; $B/Mouse up 600 100; sleep 2; shot 47b-dropped-shelf-off
away; stop; defaults write "$PREFS" boringShelf -bool YES

# 8. 换掉系统提示框：按音量键
defaults write "$PREFS" hudReplacement -bool YES; open /Applications/LiuHai.app; sleep 8; away
$B/Mouse media 1 0; sleep 0.7; shot 48-volume; sleep 3
$B/Mouse media 7 0; sleep 0.7; shot 48b-mute; $B/Mouse media 7 0; sleep 3
$B/Mouse media 2 0; sleep 0.7; shot 48c-brightness; sleep 2
defaults read "$PREFS" hudReplacement >> $S/result.txt
stop; defaults write "$PREFS" hudReplacement -bool NO
pkill -x FakePlayer; osascript -e 'tell application "Finder" to close every window' 2>/dev/null
