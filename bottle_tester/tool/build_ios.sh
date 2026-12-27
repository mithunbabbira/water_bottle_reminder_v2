#!/bin/bash
# Native Dart hooks keep PATH but drop DEVELOPER_DIR. Resolve the iPhone SDK
# for this build only, including Macs where xcode-select uses CommandLineTools.
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
/usr/bin/xcrun --sdk iphoneos --show-sdk-path >/dev/null
mkdir -p build
tools=$(mktemp -d "$PWD/build/xcode-tools.XXXXXX")
trap 'unlink "$tools/xcrun"; rmdir "$tools"' EXIT
printf '#!/bin/bash\nexport DEVELOPER_DIR=%q\nexec /usr/bin/xcrun "$@"\n' "$DEVELOPER_DIR" > "$tools/xcrun"
chmod +x "$tools/xcrun"
export PATH="$tools:$PATH"
flutter build ios "$@"
