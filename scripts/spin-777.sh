#!/bin/bash
# @raycast.schemaVersion 1
# @raycast.title Spin 777
# @raycast.mode silent
# @raycast.icon 🎰
# @raycast.packageName Raycast Jackpot
# @raycast.description Spin a floating slot machine. Hit three sevens for confetti.
# @raycast.author danosito

# Optional standalone Script Command. Change these if you prefer a different mix.
size=176
volume=0.45
pack=gamblecore  # gamblecore, chaos, arcade or classic
skin=classic     # classic or pink
jackpot=confetti # research launches 7 potentially billable Pi sessions per 777

set -eu
player="$(cd "$(dirname "$0")/.." && pwd)/assets/slots"
if [[ ! -x "$player" ]]; then
  echo 'Missing player. Extract the complete Raycast-Jackpot release ZIP or run npm run build:player.' >&2
  exit 1
fi

# Do not keep Raycast waiting for a whole spin. Each press starts a new overlay.
"$player" "$size" "$volume" random "$pack" "$skin" "$jackpot" </dev/null >/dev/null 2>&1 &
