#!/bin/bash
# Builds the web app on Vercel, see vercel.json. Flutter is not there, so this
# takes the version that the checks on GitHub use.
set -euo pipefail
cd "$(dirname "$0")/../.."

version=$(sed -n 's/.*FLUTTER_VERSION: "\(.*\)"/\1/p' .github/workflows/ci.yml)
git clone --quiet --depth 1 --branch "$version" https://github.com/flutter/flutter.git /tmp/flutter
export PATH="/tmp/flutter/bin:$PATH"

(cd app && flutter pub get)
make gen
make build-web
