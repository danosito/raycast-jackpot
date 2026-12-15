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

# A .rayext is compiled output, not a local installer. Ship an importable
# project with its lockfile and a standalone Script Directory instead.
version=$(node -p 'require("./package.json").version')
bundle="raycast-jackpot-v${version}.zip"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
project="$stage/Raycast-Jackpot"
mkdir "$project"
ray build -e dist -o "$stage/compiled"
test -f "$stage/compiled/spin.js"
export COPYFILE_DISABLE=1
cp -R .gitignore LICENSE README.md package.json package-lock.json tsconfig.json \
  assets artwork audio native scripts src tests tools "$project/"
(cd "$stage" && zip -q -X -r "$bundle" Raycast-Jackpot -x '*/.DS_Store' '*/__pycache__/*' '*/._*')
unzip -q "$stage/$bundle" -d "$stage/check"
check="$stage/check/Raycast-Jackpot"
for path in package-lock.json src/spin.ts assets/frames.json assets/sounds/arcade/go.wav \
  assets/pink/{cover,cabinet,glint}.png assets/research.sh assets/research.applescript; do
  test -s "$check/$path"
done
test -x "$check/scripts/spin-777.sh"
test -x "$check/assets/slots"
bash -n "$check/scripts/spin-777.sh"
bash -n "$check/assets/research.sh"
for arch in arm64 x86_64; do
  lipo "$check/assets/slots" -verify_arch "$arch"
done
codesign --verify --all-architectures "$check/assets/slots"
mv "$stage/$bundle" dist/
cd dist
shasum -a 256 "$bundle" > "$bundle.sha256"
shasum -a 256 -c "$bundle.sha256"
