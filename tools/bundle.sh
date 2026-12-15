#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build dist
for arch in arm64 x86_64; do
  swiftc -swift-version 5 -target "$arch-apple-macosx13.0" -O native/*.swift -o ".build/slots-$arch"
done
lipo -create .build/slots-arm64 .build/slots-x86_64 -output assets/slots
codesign -f -s - assets/slots
version=$(node -p 'require("./package.json").version')
bundle="raycast-jackpot-v${version}.rayext"
ray bundle -o "dist/$bundle"
# The generated source map includes the build machine's absolute paths.
zip -dq "dist/$bundle" spin.js.map
# Keep attribution with the binary and preserve the executable bit across unzip.
zip -q "dist/$bundle" assets/slots LICENSE README.md audio/License.txt
check=$(mktemp -d)
trap 'rm -rf "$check"' EXIT
unzip -q "dist/$bundle" -d "$check"
test -x "$check/assets/slots"
test -f "$check/spin.js"
test -f "$check/assets/frames.json"
for arch in arm64 x86_64; do
  lipo "$check/assets/slots" -verify_arch "$arch"
done
codesign --verify --all-architectures "$check/assets/slots"
cd dist
shasum -a 256 "$bundle" > "$bundle.sha256"
shasum -a 256 -c "$bundle.sha256"
