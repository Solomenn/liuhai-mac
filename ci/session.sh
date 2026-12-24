#!/bin/bash
# 测试机上一直运行（见 .github/workflows/mac.yml）。按时间顺序：
#   1. 打开权限（ci/grant.py），一次就够
#   2. 每 5 秒拉一次 main：
#        main 上有 ci/stop 文件 → 结束
#        main 的最新提交和上次测过的一样 → 什么都不做，5 秒后再看
#        不一样 → 换到这个提交，跑 ci/round.sh（编译、测试、截图、推结果）
#   3. 跑到 5 小时 45 分 → 结束
set -u
# 先把自己复制到 /tmp 再从那里运行：下面的 git reset 会改掉仓库里的这个文件，bash 边读边执行，文件被改会出错
if [ -z "${LIUHAI_SESSION_COPY:-}" ]; then
  cp "$0" /tmp/liuhai-session.sh
  cd "$(dirname "$0")/.."
  LIUHAI_SESSION_COPY=1 exec bash /tmp/liuhai-session.sh
fi
git config user.name "github-actions[bot]"
git config user.email "github-actions[bot]@users.noreply.github.com"
sudo python3 ci/grant.py "$PWD"
last=""
while [ $SECONDS -lt $((5 * 3600 + 45 * 60)) ]; do
  git fetch -q origin main || { sleep 5; continue; }
  head=$(git rev-parse origin/main)
  if [ "$head" != "$last" ]; then
    git reset -q --hard "$head"
    last=$head
    [ -f ci/stop ] && { echo "main 上有 ci/stop，结束"; exit 0; }
    echo "=== 测 $head $(git log -1 --format=%s) ==="
    bash ci/round.sh "$head"
  fi
  sleep 5
done
