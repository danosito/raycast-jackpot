// SPDX-License-Identifier: GPL-2.0-only
// Validate the full shell argument vector, without contacting iTerm or an AI.
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const home = mkdtempSync(join(tmpdir(), "Jackpot's test "));
const env = { HOME: home, PATH: `${home}:/usr/bin:/bin` };
const preview = ["assets/research.sh", "--preview"];
try {
  writeFileSync(join(home, "pi"), `#!/bin/bash
if [[ $1 == --list-models ]]; then
  echo 'other-provider claude-fable-5.2'
  echo "claude-bridge $FAKE_MODEL"
else
  printf '%s\\n' "$@"
fi
`, { mode: 0o755 });
  for (const model of ["claude-fable-5.2", "claude-fable-5-2"]) {
    env.FAKE_MODEL = model;
    const lines = execFileSync("/bin/bash", preview, { env, encoding: "utf8" }).trim().split("\n");
    assert.equal(lines.length, 7);
    const prompts = new Set();
    const dirs = ["01-p-np", "02-hodge", "03-riemann", "04-yang-mills", "05-navier-stokes", "06-bsd", "07-sat"];
    for (const [i, line] of lines.entries()) {
      const folder = join(home, "Raycast-Jackpot-Research", "preview", dirs[i]);
      mkdirSync(folder, { recursive: true });
      const args = execFileSync("/bin/zsh", ["-fc", line], { env, encoding: "utf8" }).trim().split("\n");
      assert.deepEqual(args.slice(0, 4), ["--provider", "claude-bridge", "--model", model]);
      assert.equal(args.length, 5);
      assert.ok(args[4].endsWith("research until u get the answer"));
      prompts.add(args[4]);
    }
    assert.equal(prompts.size, 7);
  }
  env.FAKE_MODEL = "unsupported";
  assert.notEqual(spawnSync("/bin/bash", preview, { env }).status, 0);
  if (existsSync("/Applications/iTerm.app")) {
    execFileSync("/usr/bin/osacompile", ["-o", join(home, "Research.scpt"), "assets/research.applescript"]);
  }
  console.log("OK: seven distinct prompts, both Fable 5.2 IDs, no fallback to another provider");
} finally {
  rmSync(home, { recursive: true, force: true });
}
