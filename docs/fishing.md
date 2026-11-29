# Fishing Yard

## Player loop

1. Walk to the dock and use the seat prompt. The server checks the player's rod, movement state, seat, water spot, and tub.
2. The character sits and holds a fishing rod while the bobber and line appear in the pond.
3. Fishing uses the timer only. When it finishes, a **Catch** button appears; tapping it starts the character's pull, handoff, and tub-placement animation.
4. The player pulls in the line, reaches with the left hand to receive the fish, and leans forward to place it in the tub. While waiting, the seated character has subtle breathing and posture movement. The server records each accepted catch even if a visual animation is interrupted.
5. Use the tub prompt or the on-screen **Collect** button to move every fish in the tub into the Fish inventory. A full Fish inventory leaves the tub unchanged.
6. At the Fish Market, use **Sell Fish** in the market panel to sell all priced fish for Coins. Until a separate market is tagged, the Trading Post counter is used.

## Server authority and data

- The server owns seat sessions, catch timing, Catch validation, weighted species selection, catch completion, tub capacity, collection, and sales.
- Catch is only accepted for the active seated player after the timer completes. Leaving the seat cancels a pending catch; accepted catches are recorded even if the hook-to-hand-to-tub visuals are interrupted.
- Fish are stored in `Fishing.Tub` until collected, then in `Inventory.Fish`. `Fishing.Collection` records caught species and `Stats.FishCaught` tracks catches.
- The Inventory's Fishing Log lists discovered species. The first catch of each species grants 25 XP; later catches do not repeat the reward.
- Fish inventory capacity is enforced by `InventoryService`. Selling removes inventory before crediting Coins and attempts to restore the fish if crediting fails.
- Species, weights, colors, and sale prices live in `src/shared/Config/Fish.luau`.

## World setup

- Tag the dock Model or BasePart `FishingDock`. Its parts are anchored at runtime; a seat and five-fish tub are generated if absent.
- If there is no nearby `FishingWater`, the service creates a `FishingPond` with a basin, water surface, shore stones, and lily pads, and tags the surface `FishingWater`. The water surface is aligned to sampled terrain height; the shoreline rocks are positioned with their bases at the terrain.
- The water surface sits just above the sampled ground to remain visibly distinct from terrain, while shoreline rocks stay grounded. Pond decorations such as lily pads are excluded from vegetation cleanup.
- Existing `FishingPond` water is also realigned during world setup. If parts of the shoreline have no terrain hit, the service warns and hides rocks at those points rather than leaving floating stones.
- A nearby `FishingSpot` with `WaterType = "Lake"` is optional; the server creates an invisible spot if none exists. Keep the spot clear of grass and other props.
- The water surface is non-colliding. Runtime ripples provide visual motion; they are not a physical wave simulation.
- The placed fish school lives under `Workspace.Fish Folder`. At runtime, `FishingWorldService` disables the models' physics scripts, anchors and arranges them within the tagged water, then gives them bounded swimming paths and staggered surface jumps. The `Fish` model remains the source for catch and tub visuals; presentation clones are anchored and have their scripts disabled.
- Optionally tag a separate market Model or BasePart `FishMarket`. Without one, the existing `SellCounter` is used.

The generated yard is created when `BuildYard` runs or when the server initializes a tagged dock. The current Studio source is synced and the pond, 36 grounded shoreline rocks, seat, tub, and fishing spot are saved in Team Create. Full persistence and mobile playtests remain deferred until all planned phases are implemented.

## Verification

The source loop, timed Catch action, collection log, discovery reward, and sale path are implemented. Catch and seated-idle animation are verified in Studio; full persistence and mobile playtests remain deferred until the planned phases are complete.
