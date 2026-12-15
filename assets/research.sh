#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Called only by the opt-in Research action. No prompts come from IPC or a web page.
set -euo pipefail
umask 077
mode=${1:-}
case "$mode" in
  --launch|--preview) ;;
  *) echo 'Usage: research.sh --preview | --launch' >&2; exit 2 ;;
esac
assets=$(cd "$(dirname "$0")" && pwd)
# Finder/Raycast usually does not inherit the login shell PATH.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/.bun/bin"
cd "$HOME"
pi_bin=$(command -v pi) || { echo 'Pi is not installed or not on PATH.' >&2; exit 1; }
# Bridge versions use either spelling. Never silently substitute a different model/provider.
models=$(NO_COLOR=1 "$pi_bin" --list-models | awk '$1 == "claude-bridge" {print $2}')
if grep -Fxq 'claude-fable-5.2' <<<"$models"; then
  model=claude-fable-5.2
elif grep -Fxq 'claude-fable-5-2' <<<"$models"; then
  model=claude-fable-5-2
else
  echo 'Pi cannot find Claude Fable 5.2 on claude-bridge. Check pi --list-models.' >&2
  exit 1
fi

# Poincare was solved. Use two independent approaches to P versus NP.
labels=(01-p-np 02-hodge 03-riemann 04-yang-mills 05-navier-stokes 06-bsd 07-sat)
tasks=(
  'P versus NP: investigate a separation via lower bounds for Boolean circuits. Account for the known barriers.'
  'Hodge conjecture: determine whether every rational Hodge class on a smooth complex projective variety is a rational combination of algebraic cycle classes.'
  'Riemann hypothesis: determine whether every nontrivial zero of the Riemann zeta function has real part 1/2. Audit any claimed proofs against the precise statement.'
  'Yang-Mills existence and mass gap: construct a nontrivial quantum Yang-Mills theory on R^4 for each compact simple gauge group and establish a positive mass gap.'
  'Navier-Stokes existence and smoothness: investigate global smoothness or finite-time breakdown in three dimensions. Check recent claims against the exact Clay conditions.'
  'Birch and Swinnerton-Dyer conjecture: relate the rank of an elliptic curve over Q to the order of vanishing of its L-function at s=1.'
  'P versus NP: independently investigate the algorithmic direction via a deterministic polynomial-time SAT algorithm or a rigorous obstruction to that approach.'
)

base="$HOME/Raycast-Jackpot-Research"
if [[ $mode == --preview ]]; then
  run="$base/preview"
else
  mkdir -p "$base"
  run=$(mktemp -d "$base/run.XXXXXXXX")
fi
commands=()
for i in "${!tasks[@]}"; do
  dir="$run/${labels[$i]}"
  if [[ $mode == --launch ]]; then mkdir "$dir"; fi
  prompt="Clay Millennium Prize Problem: ${tasks[$i]} Check the current status and official statement first. Distinguish proven results from conjecture; report gaps honestly. Keep your work in this directory. research until u get the answer"
  printf -v line 'cd %q && %q --provider claude-bridge --model %q %q' "$dir" "$pi_bin" "$model" "$prompt"
  commands+=("$line")
done
if [[ $mode == --preview ]]; then
  printf '%s\n' "${commands[@]}"
  exit 0
fi
exec /usr/bin/osascript "$assets/research.applescript" "${commands[@]}"
