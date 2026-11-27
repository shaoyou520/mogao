#!/bin/bash
set -e
cd "$(dirname "$0")"

echo "==> 编译 Swift 源码..."
swiftc -parse-as-library -O -o mogao_bin Sources/Mogao/*.swift

echo "==> 打包 .app..."
rm -rf 墨稿.app
mkdir -p 墨稿.app/Contents/MacOS
mkdir -p 墨稿.app/Contents/Resources
cp mogao_bin 墨稿.app/Contents/MacOS/mogao

cat > 墨稿.app/Contents/Info.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>mogao</string>
    <key>CFBundleIdentifier</key><string>com.mogao.writer</string>
    <key>CFBundleName</key><string>墨稿</string>
    <key>CFBundleDisplayName</key><string>墨稿</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>LSUIElement</key><false/>
    <!-- 允许连接局域网自建 AI 服务（HTTP 明文端点） -->
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsArbitraryLoads</key><true/>
    </dict>
    <key>NSLocalNetworkUsageDescription</key><string>用于连接局域网内的自建 AI 服务（如本地大模型服务）。</string>
</dict>
</plist>
EOF

# 生成 icns 图标（若存在 png 源则转换，否则用系统默认）
if [ -f appicon.icns ]; then
    cp appicon.icns 墨稿.app/Contents/Resources/AppIcon.icns
fi

echo "==> 完成: $(pwd)/墨稿.app"
echo "==> 启动应用: open 墨稿.app"
