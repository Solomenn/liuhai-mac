#!/bin/bash
# 编译刘海（build/LiuHai.app）和测试工具（build/Mouse、build/DummyA.app 等三个菜单栏测试程序、build/FakePlayer、build/ListItems）。
#   签名：用 "-"（不需要开发者证书）；关掉 Hardened Runtime（不然自签名的程序加载不了里面的框架）
#   DerivedData 放在 build/dd，同一台测试机上第二次编译只重编改过的文件
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcodebuild -version
rm -rf build/dd/Build/Products/Release/LiuHai.app
status=0
xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Release \
  -derivedDataPath build/dd -destination 'generic/platform=macOS' \
  -skipPackagePluginValidation -skipMacroValidation \
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO ONLY_ACTIVE_ARCH=NO \
  build > build/xcodebuild.log 2>&1 || status=$?
grep -E "error:|BUILD (SUCCEEDED|FAILED)" build/xcodebuild.log | head -80
[ $status -eq 0 ] && [ -d build/dd/Build/Products/Release/LiuHai.app ] || { echo "BUILD FAILED（xcodebuild 返回 $status）"; tail -40 build/xcodebuild.log; exit 1; }
rm -rf build/LiuHai.app
ditto build/dd/Build/Products/Release/LiuHai.app build/LiuHai.app
codesign -dv --entitlements - build/LiuHai.app 2>&1 | head -20

swiftc -O -parse-as-library ci/Mouse.swift -o build/Mouse
swiftc -O -parse-as-library ci/DummyStatus.swift -o build/DummyStatus
for N in DummyA DummyB DummyC; do
  rm -rf "build/$N.app" && mkdir -p "build/$N.app/Contents/MacOS"
  cp build/DummyStatus "build/$N.app/Contents/MacOS/DummyStatus"
  cat > "build/$N.app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>DummyStatus</string>
<key>CFBundleIdentifier</key><string>com.solomenn.liuhai.test.$N</string>
<key>CFBundleName</key><string>$N</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
  codesign --force -s - "build/$N.app"
done
swiftc -O -parse-as-library ci/FakePlayer.swift -o build/FakePlayer
swiftc -O ci/ListItems.swift -o build/ListItems
# 一段 10 秒、很轻的 440 Hz 声音
python3 - <<'PY'
import math, struct, wave
with wave.open("build/tone.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050)
    w.writeframes(b"".join(struct.pack("<h", int(800 * math.sin(2 * math.pi * 440 * i / 22050))) for i in range(22050 * 10)))
PY
echo "BUILD OK"
