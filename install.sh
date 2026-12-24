#!/bin/bash
# 在这台 Mac 上安装或更新刘海（LiuHai.app）。改自 Solomenn/mac-menubar-icons 的 install.sh：
#   下载最新版 → 退出旧的 → 换掉「应用程序」里的旧版 → 用这台 Mac 自己的固定签名重新签一次 → 打开
# 为什么要自己签：GitHub 上编出来的每个版本签名都不一样，系统会把更新后的刘海当成另一个程序，
#   「辅助功能」的开关看着还开着，其实对新版本无效（刘海里读不到菜单栏图标）。
#   每次都用同一张证书签，系统就一直认得是同一个刘海，开关打开一次，以后更新都有效。
# 证书只在第一次运行时生成，放在单独的钥匙串 ~/Library/Keychains/liuhai-signing.keychain-db 里，只用来签刘海，
#   私钥不离开这台 Mac；以后每次更新都复用它。
# 用法：curl -fsSL https://raw.githubusercontent.com/Solomenn/liuhai-mac/main/install.sh | bash
#   测试用的环境变量：LH_ZIP=本地 zip（不下载，用这个）；LH_APPS=安装到的文件夹（默认 /Applications）；LH_NOOPEN=1（装完不打开、也不退出正在运行的刘海）
set -euo pipefail
NAME="LiuHai Local Signing"
KC="$HOME/Library/Keychains/liuhai-signing.keychain-db"
KCPW="liuhai"
APPS="${LH_APPS:-/Applications}"
URL="https://github.com/Solomenn/liuhai-mac/releases/download/latest/LiuHai.zip"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# 1. 签名证书在不在？
#   不在 → 生成一张只能用来签代码的证书（有效期 20 年），放进新建的钥匙串
#   在 → 直接用
if [ ! -f "$KC" ]; then
  echo "第一次运行：生成签名证书"
  cat > "$TMP/cert.cnf" <<CNF
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$NAME
[ext]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
CNF
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 7300 -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/cert.cnf" 2>/dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/cert.p12" -passout pass:wt
  security create-keychain -p "$KCPW" "$KC"
  security import "$TMP/cert.p12" -k "$KC" -P wt -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KCPW" "$KC" >/dev/null
fi
security unlock-keychain -p "$KCPW" "$KC"
security set-keychain-settings "$KC"   # 不自动上锁
# 钥匙串不在搜索列表里 → 加到列表最后（原来的钥匙串都保留），codesign 才找得到证书
if ! security list-keychains -d user | grep -q "liuhai-signing"; then
  security list-keychains -d user -s $(security list-keychains -d user | xargs) "$KC"
fi

# 2. 拿到新版本：有 LH_ZIP 就用它，没有就从 GitHub 下载最新版
if [ -n "${LH_ZIP:-}" ]; then cp "$LH_ZIP" "$TMP/LiuHai.zip"; else curl -fsSL -o "$TMP/LiuHai.zip" "$URL"; fi
ditto -x -k "$TMP/LiuHai.zip" "$TMP/unzipped"

# 3. 用固定证书重新签名
#   --preserve-metadata=entitlements：保留原来的权限声明（沙盒、联网、日历等），只换签名
codesign --force --deep --preserve-metadata=entitlements --keychain "$KC" -s "$NAME" "$TMP/unzipped/LiuHai.app"
echo "签名要求：$(codesign -d -r- "$TMP/unzipped/LiuHai.app" 2>&1 | grep designated)"

# 4. 退出旧的，换成新的，打开
if [ -z "${LH_NOOPEN:-}" ]; then
  # 刘海正在运行吗？
  #   在 → 先让它正常退出，最多等 5 秒；5 秒后还在 → 强制结束（刘海不理会普通的 pkill，要用 -9），不然打开的还是旧版
  #   不在 → 不用管
  if pgrep -x LiuHai >/dev/null; then
    osascript -e 'quit app "LiuHai"' >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x LiuHai >/dev/null || break; sleep 0.5; done
    pkill -9 -x LiuHai 2>/dev/null || true
  fi
  pkill -9 -f "$APPS/LiuHai.app/" 2>/dev/null || true   # 旧版留下的后台小程序（读菜单栏图标的、读正在放的歌的）也结束
  sleep 1
fi
mkdir -p "$APPS"
rm -rf "$APPS/LiuHai.app"
mv "$TMP/unzipped/LiuHai.app" "$APPS/LiuHai.app"
xattr -dr com.apple.quarantine "$APPS/LiuHai.app" 2>/dev/null || true
if [ -z "${LH_NOOPEN:-}" ]; then open "$APPS/LiuHai.app"; fi
echo "装好了：$APPS/LiuHai.app"
