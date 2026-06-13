#!/bin/bash
set -e

SCHEME="JCApnsClient"
APP_NAME="JC APNs Client"
BUNDLE_ID="com.jc.JCApnsClient"
APP_BUNDLE="build/${SCHEME}.app"
VERSION="1.0"

# 支持 --release 参数
CONFIGURATION="debug"
SWIFT_BUILD_FLAGS=()
if [[ "$1" == "--release" ]]; then
    CONFIGURATION="release"
    SWIFT_BUILD_FLAGS=(-c release)
fi

BINARY_SRC=".build/${CONFIGURATION}/${SCHEME}"

swift build "${SWIFT_BUILD_FLAGS[@]}"

# 先关闭正在运行的实例，避免 cp 时 "Text file busy"
if pgrep -x "${SCHEME}" > /dev/null; then
    pkill -x "${SCHEME}" || true
    sleep 0.5
fi

mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "${BINARY_SRC}" "${APP_BUNDLE}/Contents/MacOS/${SCHEME}"

# Copy icon
if [ -f "AppIcon.icns" ]; then
    cp "AppIcon.icns" "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"
fi

cat > "${APP_BUNDLE}/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>${SCHEME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>MacOSX</string>
    </array>
</dict>
</plist>
EOF

# Ad-hoc 签名（放在所有 bundle 内容写入之后，避免签名失效）
codesign --force --sign - "${APP_BUNDLE}"

# --release 模式下额外打包 .pkg 安装包，用于团队分发
if [[ "$1" == "--release" ]]; then
    PKG_PATH="build/${APP_NAME}.pkg"
    pkgbuild \
        --root "${APP_BUNDLE}" \
        --identifier "${BUNDLE_ID}" \
        --version "${VERSION}" \
        --install-location "/Applications/${APP_NAME}.app" \
        "${PKG_PATH}"
    echo "✅ 安装包已生成: ${PKG_PATH}"
fi

open "${APP_BUNDLE}"
