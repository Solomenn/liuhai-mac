#!/bin/bash
# 测一个提交：编译（ci/build.sh）→ 编译成功就跑 ci/test.sh → 把 shots 文件夹推到 ci-shots 分支（每次覆盖）
#   测试结果都是 yes → 再把 LiuHai.zip 传到 Releases 的 latest
# 参数：$1 是这次测的提交
set -u
cd "$(dirname "$0")/.."
SHA=$1
rm -rf shots && mkdir -p shots
echo "$SHA" > shots/sha.txt
if bash ci/build.sh > shots/build.txt 2>&1; then
  echo "build: ok" > shots/result.txt
  # 有 ci/only 文件（里面写着一个脚本的路径）→ 只跑那个脚本，不发布；没有 → 跑全部测试
  if [ -f ci/only ]; then
    bash "$(cat ci/only)" > shots/test-trace.txt 2>&1
  else
    bash ci/test.sh > shots/test-trace.txt 2>&1
  fi
else
  echo "build: failed" > shots/result.txt
  grep -E "error:|BUILD FAILED" shots/build.txt | head -60 > shots/build-errors.txt
fi
cat shots/result.txt

# 推结果：shots 文件夹单独做成一个只有一次提交的分支，强推到 ci-shots
( cd shots && rm -rf .git && git init -q -b ci-shots && git add -A \
  && git -c user.name="github-actions[bot]" -c user.email="github-actions[bot]@users.noreply.github.com" commit -qm "shots $SHA" \
  && git push -qf "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" ci-shots ) || echo "推 ci-shots 失败"

# 全部通过（result.txt 里没有 FAIL，见 ci/test.sh 的 check）→ 发布
if [ ! -f ci/only ] && ! grep -q "FAIL" shots/result.txt && grep -q "build: ok" shots/result.txt; then
  ( cd build && rm -f LiuHai.zip && ditto -c -k --keepParent LiuHai.app LiuHai.zip )
  gh release view latest >/dev/null 2>&1 && gh release upload latest build/LiuHai.zip --clobber \
    || gh release create latest build/LiuHai.zip --title "刘海 最新版" --notes "用 README 里的一行命令安装。" \
    || echo "发布失败"
fi
