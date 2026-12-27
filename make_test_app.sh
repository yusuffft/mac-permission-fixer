#!/bin/bash
# Builds "Permission Test.app", a throwaway app for trying a real repair safely.
# Usage: ./make_test_app.sh 1   then allow Accessibility, quit, and run
#        ./make_test_app.sh 2   to swap in a version with a different signature.
set -euo pipefail

VERSION=${1:-}
if [ "$VERSION" != "1" ] && [ "$VERSION" != "2" ]; then
    echo "Usage: ./make_test_app.sh 1 (or 2)"
    exit 1
fi

PROJ=$(cd "$(dirname "$0")"; pwd)
cd "$PROJ"
if [ -f "$PROJ/local.env" ]; then source "$PROJ/local.env"; fi
SWIFTC=${SWIFTC:-$(xcrun --find swiftc)}
SDK=${SDK:-$(xcrun --sdk macosx --show-sdk-path)}
APP="$PROJ/Permission Test.app"
mkdir -p "$PROJ/.build-cache" "$APP/Contents/MacOS"

cat > "$PROJ/.build-cache/permission_test.swift" << SWIFT_EOF
import AppKit
import ApplicationServices

// Asks for Accessibility, then shows whether macOS allows it. It never uses the permission.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let prompt = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
let allowed = AXIsProcessTrustedWithOptions(prompt)
DispatchQueue.main.async {
    app.activate(ignoringOtherApps: true)
    let alert = NSAlert()
    alert.messageText = "Permission Test, version $VERSION"
    alert.informativeText = allowed ? "Accessibility: allowed" : "Accessibility: not allowed"
    alert.addButton(withTitle: "Quit")
    alert.runModal()
    app.terminate(nil)
}
app.run()
SWIFT_EOF

cat > "$APP/Contents/Info.plist" << PLIST_EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
    <key>CFBundleIdentifier</key><string>io.github.yusufftatari-tech.PermissionTest</string>
    <key>CFBundleName</key><string>Permission Test</string>
    <key>CFBundleExecutable</key><string>PermissionTest</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION.0</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST_EOF

rm -f "$APP/Contents/MacOS/PermissionTest"
"$SWIFTC" -sdk "$SDK" -target "$(uname -m)-apple-macosx14.0" \
    -framework AppKit -framework ApplicationServices \
    -o "$APP/Contents/MacOS/PermissionTest" "$PROJ/.build-cache/permission_test.swift"
codesign --force --sign - "$APP"
echo "Built version $VERSION: $APP"
