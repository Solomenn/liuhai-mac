#!/bin/bash
# 由 ci/test.sh 最后调用：站在用户的位置把刘海走一遍，每一步截图（shots/2x-…png），给操作逻辑检查用；能自动判断的写进 shots/result.txt。
# 屏幕是 1024x768，点的位置照截图量出来。
cd "$(dirname "$0")/.."
export LIUHAI_FAKE_BATTERY=1   # 测试机没有电池，当成有：截图里点的位置是照有电池时量的
S=shots; B=build; APP=$B/LiuHai.app; CX=512
PREFS=~/Library/Containers/com.solomenn.liuhai/Data/Library/Preferences/com.solomenn.liuhai.plist
FAKE_X=$(awk '/fake notch right x/ { print $NF }' $S/result.txt)
shot() { screencapture -x "$S/$1.png"; }
check() { # check 名字 实际值 想要的值
  if [ "$2" = "$3" ]; then echo "$1: $2 (want $3)" >> $S/result.txt; else echo "FAIL $1: $2 (want $3)" >> $S/result.txt; fi
}
stop() { pkill -9 -x LiuHai; pkill -9 -f BoringNotchXPCHelper; sleep 2; }
start() { LIUHAI_FAKE_NOTCH_RIGHT_X=$FAKE_X $APP/Contents/MacOS/LiuHai -AppleLanguages "(zh-Hans)" >> $S/app-stdout.txt 2>&1 & sleep 9; }
away() { $B/Mouse move $CX 600; sleep 1.5; }
send() { # send 文件名 JSON：发一个 PermissionRequest，回复写进 shots/文件名.txt
  ( printf '%s' "$2" | curl -s --max-time 70 -X POST -H 'Content-Type: application/json' --data-binary @- \
      http://127.0.0.1:47823/claude-code/permission-request > "$S/$1.txt" ) &
}
bash_req() { python3 -c 'import json,sys;print(json.dumps({"cwd":"/Users/me/"+sys.argv[2],"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":sys.argv[1],"description":sys.argv[3]}}))' "$1" "$2" "$3"; }

# 设置窗口的几页：媒体、快捷方式、关于
$B/Mouse click 255 182; sleep 1.5; shot 20-settings-media
$B/Mouse click 255 342; sleep 1.5; shot 20-settings-shortcuts
$B/Mouse click 255 438; sleep 1.5; shot 20-settings-about
$B/Mouse click 188 76; sleep 1

# 鼠标停在 Home 标签按钮上：右边的标签按钮有没有被挤开
away; $B/Mouse click $CX 8; sleep 2
$B/Mouse hover 247 15; sleep 1; shot 21-hover-home

# agent 面板开着时：标签按钮应该不见了，点原来「菜单栏」标签的位置没有变化
away; send 22-tab "$(bash_req 'npm test' app 跑测试)"; sleep 2.5
$B/Mouse click 347 15; sleep 1.5; shot 22-agent-click-tab
$B/Mouse chord 53 0 0; sleep 1.5; shot 22b-after-deny

# 很长的命令：面板里看不看得到结尾的 rm -rf
away; LONG=$(python3 -c 'print(" && ".join("echo step%03d"%i for i in range(60)) + " && rm -rf ~/Documents")')
send 23-long "$(bash_req "$LONG" app 打印步骤)"; sleep 2.5; shot 23-long-command
# 一次滚很多行：面板不应该收起，应该滚到结尾的 rm -rf
$B/Mouse scroll 500 95 -50; sleep 1; shot 23b-scrolled-to-end
$B/Mouse chord 53 0 0; sleep 1.5

# Claude Code 那头取消了（curl 被关掉）：面板还在不在
away; send 24-cancel "$(bash_req 'npm run build' app 构建)"; sleep 2.5
pkill -x curl; sleep 2; shot 24-after-client-cancelled

# Claude Code 问选择题（AskUserQuestion）和改文件（Edit）
away; send 25-question '{"cwd":"/Users/me/app","hook_event_name":"PermissionRequest","tool_name":"AskUserQuestion","tool_input":{"questions":[{"question":"用哪个框架？","header":"框架","options":[{"label":"React","description":"组件库"},{"label":"Vue","description":"渐进式"}],"multiSelect":false}]}}'
sleep 2.5; shot 25-ask-user-question; check question-goes-to-terminal "$(cat $S/25-question.txt)" "{}"
away; send 25b-edit '{"cwd":"/Users/me/app","hook_event_name":"PermissionRequest","tool_name":"Edit","tool_input":{"file_path":"/Users/me/app/src/main.py","old_string":"def f():\n    return 1","new_string":"def f():\n    return 2"}}'
sleep 2.5; shot 25b-edit; $B/Mouse chord 53 0 0; sleep 1.5

# 两个请求排队：回答第一个以后马上看第二个
away; send 26-first "$(bash_req 'npm test' app 跑测试)"; sleep 0.5; send 26-second "$(bash_req 'git push --force' site 强推)"
sleep 2.5; shot 26-two-queued; $B/Mouse chord 36 0 0; sleep 0.3; shot 26b-second-just-shown
# 先收起，再按允许快捷键：看不见内容时会不会也允许
sleep 1.5; $B/Mouse click 788 55; sleep 1; away; shot 26c-collapsed
$B/Mouse chord 36 0 0; sleep 1.5; shot 26d-shortcut-while-collapsed
check shortcut-ignored-while-collapsed "$(cat $S/26-second.txt)" ""
$B/Mouse move $CX 10; sleep 2.5; $B/Mouse chord 53 0 0; sleep 1.5
check shortcut-works-after-reopen "$(grep -c deny $S/26-second.txt)" 1
# 刚弹出 0.4 秒就按允许快捷键：不应该生效；满 1 秒后再按拒绝：生效
away; send 26e-early "$(bash_req 'npm test' app 跑测试)"; sleep 0.4; $B/Mouse chord 36 0 0; sleep 0.2
check shortcut-ignored-in-first-second "$(cat $S/26e-early.txt)" ""
sleep 2; $B/Mouse chord 53 0 0; sleep 1.5; check shortcut-after-first-second "$(grep -c deny $S/26e-early.txt)" 1

# 没放歌时收起：橙色的“等你回答”在哪里
pkill -x FakePlayer; sleep 12; away; shot 27-no-music
send 27-nomusic "$(bash_req 'npm test' app 跑测试)"; sleep 2.5
$B/Mouse click 788 55; sleep 1; away; shot 27b-no-music-collapsed
$B/Mouse chord 53 0 0; sleep 1

$B/Mouse move $CX 10; sleep 2.5; $B/Mouse chord 53 0 0; sleep 1.5

# 没有辅助功能权限：把刘海和 XPC 助手的辅助功能记录改成“不允许” → 重启 → 看「菜单栏」标签和打开权限的按钮。测完用 ci/grant.py 恢复
stop
SQL="UPDATE access SET auth_value=0 WHERE service='kTCCServiceAccessibility' AND (client LIKE 'com.solomenn.liuhai%' OR client LIKE '%/LiuHai.app/%');"
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "$SQL"
sudo killall tccd; sleep 2
# 像双击那样用 open 打开：直接从脚本里拉起的话，系统把权限算在测试机的程序头上，删了记录也还是有权限
open --env LIUHAI_FAKE_NOTCH_RIGHT_X=$FAKE_X $APP --args -AppleLanguages "(zh-Hans)"; sleep 9; shot 28a-just-opened
away; $B/Mouse click $CX 8; sleep 4; shot 28-no-permission
$B/Mouse click 347 15; sleep 1.5; shot 28b-no-permission-tab
$B/Mouse click $CX 117; sleep 4; shot 28c-after-permission-button
log show --last 1m --predicate 'process == "tccd"' --style compact 2>/dev/null | grep -i "com.solomenn.liuhai" | grep -i "Accessib\|ATTRIBUTION" | tail -40 > $S/tcc-log.txt
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "SELECT service,client,auth_value FROM access WHERE client LIKE '%liuhai%' OR client LIKE '%BoringNotch%';" > $S/tcc-rows.txt
$B/Mouse key 53 0 0; sleep 1
stop
sudo python3 ci/grant.py "$PWD" > /dev/null; sudo killall tccd; sleep 2

# 第一次打开：点「开始使用」以后看到什么
defaults delete "$PREFS"; start; shot 29-welcome
$B/Mouse click $CX 467; sleep 2; shot 29b-onboarding-next
stop
defaults write "$PREFS" firstLaunch -bool NO
start

bash ci/walk2.sh
