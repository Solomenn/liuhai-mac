#!/bin/bash
# 查退出：各种退出办法用几秒、退不退得掉；退不掉就用 sample 看卡在哪。单独跑：把 ci/quit.sh 写进 ci/only。
cd "$(dirname "$0")/.."
S=shots; APP=$PWD/build/LiuHai.app
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
say() { echo "$*" >> $S/result.txt; }
fresh() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; pkill -9 -f mediaremote-adapter; sleep 2; open "$APP"; sleep 8; }
gone() { # gone 名字：最多等 10 秒，写下几秒后退出的
  for i in $(seq 0 20); do pgrep -x LiuHai > /dev/null || { say "$1: gone after $((i/2)) s, helpers left: $(pgrep -f 'mediaremote-adapter|BoringNotchXPCHelper' | wc -l)"; return; }; sleep 0.5; done
  say "$1: STILL RUNNING"; sample LiuHai 2 -file $S/sample-$1.txt > /dev/null 2>&1
}
fresh; defaults write "$PREFS" firstLaunch -bool NO
fresh; pkill -x LiuHai; say "pkill exit $?"; gone sigterm
fresh; kill -TERM $(pgrep -x LiuHai); gone kill-term
fresh; osascript -e 'quit app "LiuHai"' > $S/osascript.txt 2>&1 & P=$!; sleep 14; gone osascript; kill $P 2>/dev/null
ls /private/tmp > /dev/null
