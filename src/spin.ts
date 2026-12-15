import { closeMainWindow, environment, getPreferenceValues } from "@raycast/api";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { join } from "node:path";

type Options = {
  size: string;
  volume: string;
  pack: string;
  skin: "classic" | "pink";
  jackpotAction: "confetti" | "research";
};

export default async function spin() {
  const { size, volume, pack, skin, jackpotAction } = getPreferenceValues<Options>();
  const args = [size, volume, "random", pack ?? "gamblecore", skin ?? "classic", jackpotAction ?? "confetti"];
  const player = spawn(join(environment.assetsPath, "slots"), args, {
    detached: true,
    stdio: "ignore",
  });
  // Wait for exec (so errors reach Raycast), never for the animation.
  await once(player, "spawn");
  player.unref();
  await closeMainWindow();
}
