# Squish Stack (Roblox)

A cozy ASMR stacking simulator. Drop squishies onto your pedestal, watch each one land with a
squash-and-bounce wobble, then **SQUISH!** the whole tower flat to cash it in. The taller the stack,
the bigger the payout. Spend coins on upgrades and new squishies, and rebirth for a permanent multiplier.

## Gameplay loop
1. **Drop** (button, hold `E`, or gamepad R2): stacks your equipped squishy on your pedestal.
2. **Squish** (button, `Q`, or gamepad X): flattens the stack for coins.
   Payout = sum of squishy values x (1 + 10% per squishy in the stack) x your multiplier.
3. **Shop**: buy upgrades (Taller Stack, Quick Hands, Extra Squishy, Auto Dropper, Auto Squish)
   and unlock squishies (Butter Block, Strawberry Mochi, Lime Jelly, Toasty Marshmallow, Cotton Cloud, Galaxy Goo).
4. **Rebirth**: reset coins, upgrades and squishies for +50% value forever.

Each player gets their own plot with a name sign. Progress saves with DataStores, and leaderstats show
Coins, Best Stack and Rebirths.

## Files
| File | Roblox location | Type |
|---|---|---|
| `src/shared/Config.lua` | ReplicatedStorage > **Shared** (Folder) > **Config** | ModuleScript |
| `src/server/GameServer.server.lua` | ServerScriptService > **GameServer** | Script |
| `src/server/World.server.lua` | ServerScriptService > **World** | Script |
| `src/client/SquishClient.client.lua` | StarterPlayer > StarterPlayerScripts > **SquishClient** | LocalScript |

## Fastest way: open the ready-made place
`SquishStack.rbxlx` is a complete place with the scripts, a grass baseplate, a spawn point and lighting.

1. Download `SquishStack.rbxlx` and double-click it (or in Studio: **File > Open from File**).
2. Press **Play** to test.
3. To put it on Roblox: **File > Publish to Roblox**, choose **Create new experience**, and give it a
   name, description and genre.
4. In the Creator Hub (create.roblox.com), open your experience to add an icon and thumbnails, then set it
   to **Public** when you're ready for players.
5. Back in Studio, enable **Game Settings > Security > Enable Studio Access to API Services** so saving
   works when you test in Studio. Published servers save automatically.

To rebuild the place after editing the scripts: `rojo build default.project.json -o SquishStack.rbxlx`.

## Manual setup in Roblox Studio (copy and paste)
1. Create a new place from the **Baseplate** template.
2. In **ReplicatedStorage**, add a **Folder** named `Shared`. Inside it, add a **ModuleScript** named `Config`
   and paste in `Config.lua`.
3. In **ServerScriptService**, add a **Script** named `GameServer` and paste in `GameServer.server.lua`.
4. In **StarterPlayer > StarterPlayerScripts**, add a **LocalScript** named `SquishClient` and paste in
   `SquishClient.client.lua`.
5. Press **Play**.

Names matter: the scripts look for `ReplicatedStorage.Shared.Config`.

**Saving:** publish the place, then turn on *Game Settings > Security > Enable Studio Access to API Services*.
Until you do, the game still runs but prints a warning and doesn't save. It deliberately won't overwrite
saved data that it failed to load.

### Alternative: Rojo
If you use [Rojo](https://rojo.space), `default.project.json` maps everything for you. Run `rojo serve` and
connect from the Studio plugin.

## World and gamepasses
- **Dessert Meadow world** (`World.server.lua`): pastel pink-haze sky, soft clouds, bloom, lollipop trees,
  glassy gumdrop bushes, bobbing floating clouds, a breathing giant mascot squishy with a title sign at spawn,
  and paths to the plots. Recolor everything via `THEME` at the top of the file.
- **Gamepasses** (shop > Gamepasses): 2x Coins, VIP (+50% coins and a gold name sign), Speedy Hands (2x drop speed)
  and Auto Squish. To turn them on:
  1. Publish the game first.
  2. On create.roblox.com, open your experience > **Monetization > Passes > Create a Pass**, upload an image,
     then open the pass's **Sales** tab, switch on **Item for Sale**, and set a Robux price.
  3. Copy the pass's ID number into `Config.GamePasses` (replace the `0`), rebuild or re-paste, and publish again.
  Until an ID is set, the button shows **SOON**.

## Make it yours
- **Sounds (the ASMR part):** in `Config.Sounds`, paste audio ids from the Creator Store
  (Toolbox > Audio; search "squish", "slime", "pop", "bubble"), for example `"rbxassetid://123456789"`.
  Each drop's pitch is randomized slightly so repeated sounds don't get tiring.
- **New squishies:** add an entry to `Config.Squishies` (color, size, `Block` or `Sphere`, value, cost,
  and optionally `material`). The shop picks it up automatically.
- **Balance:** all formulas (capacity, cooldown, payout, upgrade and rebirth costs) are at the top of `Config.lua`.
- **Ideas to add next:** Robux game passes (2x coins, auto-squish), daily rewards, a global leaderboard for
  tallest stack (OrderedDataStore), particles and confetti on big squishes, and custom MeshPart squishies
  with faces.

## Notes
- The server is authoritative: it enforces cooldowns, capacity and all purchases, so exploiters can't
  spawn coins by firing remotes.
- Drop and squash animations run on each client, so they stay smooth for everyone watching.
