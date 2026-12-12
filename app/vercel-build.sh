#!/usr/bin/env bash
# Vercel has no Flutter: fetch the pinned version, then build the web app into build/web.
# The site calls /api on its own domain, which vercel.json forwards to the backend.
set -euo pipefail
FLUTTER_VERSION=3.38.5

command -v unzip >/dev/null || dnf install -y unzip
if [ ! -x .flutter/bin/flutter ]; then
  git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git .flutter
fi
export PATH="$PWD/.flutter/bin:$PATH"
flutter config --no-analytics >/dev/null
flutter --version
flutter pub get
flutter build web --release
