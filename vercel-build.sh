#!/usr/bin/env bash
set -euo pipefail

FLUTTER_SDK_DIR="${TMPDIR:-/tmp}/avishkar-flutter-sdk"

if [ ! -x "$FLUTTER_SDK_DIR/bin/flutter" ]; then
  git clone --depth 1 --branch stable https://github.com/flutter/flutter.git "$FLUTTER_SDK_DIR"
fi

export PATH="$FLUTTER_SDK_DIR/bin:$PATH"
flutter config --enable-web
flutter pub get
flutter build web --release
