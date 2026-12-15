import { closeMainWindow, environment, getPreferenceValues } from "@raycast/api";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { join } from "node:path";

export default async function spin() {
  const { size, volume } = getPreferenceValues<{ size: string; volume: string }>();
  const player = spawn(join(environment.assetsPath, "slots"), [size, volume], {
    detached: true,
    stdio: "ignore",
  });
  // Wait for exec (so errors reach Raycast), never for the animation.
  await once(player, "spawn");
  player.unref();
  await closeMainWindow();
}
