# System: Farming (Countryside Island)

## 1. Concept

Each player's profile stores independent farm progress for every farm slot and plot on the Countryside Island. During development, the player can use any farm slot; one player's plot state never appears in another player's save.

Loop: **Till → Water soil → Prepare → Plant → Water crop → Grow → Harvest → Sell all at the Trading Post.** Each farm slot has 24 grass cells; during development, each player can use every slot and has independent saved progress.

## 2. Plot state machine

| State | Meaning | Allowed action → next state |
|---|---|---|
| `Empty` | Grass cell, not used (not stored, missing entry) | Equip Plot Hoe from HUD or Inventory and activate nearby → `Tilled` |
| `Tilled` | Soil has not been watered | Water soil → `Preparing` |
| `Preparing` | Watered soil; `PreparationReadyAt = PreparationStartedAt + 5 minutes` | Time passes → `Prepared` (derived, not stored) |
| `Prepared` | Soil is ready for seeds | Plant(cropId) → `Planted` |
| `Planted` | Seed in ground, not watered | Water → `Growing` |
| `Growing` | `ReadyAt = WateredAt + growTime` | Time passes → `Ready` (derived, not stored) |
| `Ready` | Can be harvested | Harvest → `Empty` (or `Tilled` if "keep tilled" upgrade) |

Rules:
- Tilling requires the equipped Plot Hoe; the server checks that the farm slot and plot exist and that the player is within interaction range.
- Use the Plot Hoe HUD icon or its Inventory tile to equip or unequip it. Activating it on an available grass tile plays the tilling animation.
- The equipped Hoe shows a compact guide to the next plot. Plot prompts directly till, water, or harvest when appropriate; `Prepared` plots open seed selection. If the tank is empty, guidance points toward a Borewell.
- Watering tilled soil consumes one tank unit and starts a persisted five-minute preparation timer. Seeds cannot be planted until it finishes.
- After planting, water the crop separately to start crop growth. Stage progress = `(now - WateredAt) / growTime`.
- `Ready` is derived on read (`now >= ReadyAt`); no server-side ticking timers.
- `Prepared` is derived on read from the saved preparation timestamps; no server-side ticking timer.
- A local billboard over each planted crop says `Water to start` until watered, shows a `M:SS` countdown while growing, and switches to `Ready!` at zero. The countdown uses the synced server time.
- Seeds can be bought at the Seed Shop with either Coins or Diamonds; each crop's prices are configured in `Config/Crops.luau`.
- Harvest adds 1–3 crops to Inventory (capacity check; if full, the action is rejected with a message).
- Speed-up with Diamonds sets `ReadyAt = now` (see monetization doc). Logged.
- Wilting is **not** implemented (never punish players for being away).

## 3. Server validation (every action)

1. Player and profile loaded.
2. Farm slot and plot exist; plot progress is read from the acting player's profile and keyed by slot and plot.
3. Player within interaction range of the plot (default 12 studs).
4. Tilling requires the Plot Hoe to be equipped; the state machine allows the action.
5. Resources are sufficient (seed in inventory or Coins, water units).
6. Per-player rate limit on the remote.
Any failure returns `{ok=false, reason}`; no state changes.

## 4. Seeds

Seeds are bought with Coins at a **Seed Shop** (counter near farm, tagged `SeedShop`) or taken from a quick "seed bag" UI. Config in `Config/Crops.luau`. Unlock by player level.

## 5. Water: borewell and tank

- Each slot has a `Borewell`. Player can interact with any nearby Borewell to **pump** water into their **water tank** (units).
- Tank: capacity by tier; refills slowly over time using `WaterTank.UpdatedAt` (timestamp). Starter: capacity 20, refill 1 unit / 60 s.
- Watering one plot costs 1 unit. Tier upgrades increase capacity and refill speed.
- Sprinkler tier: waters a radius automatically when crops are planted (automation tier).

## 6. Trading Post (temporary until Town Island)

- Sells: crops, fish, ore. Prices from config.
- `SellAll` and `SellItem(itemId, amount)` remotes, validated against the inventory.
- Replaced later by Farm Mill and Fish Market with same service interface.

## 7. Visuals (client-driven)

- Crop model stage chosen from `progress` computed from timestamps, updated by the client every few seconds or on proximity.
- The server keeps profile data; crop visuals are spawned client-side from the local player's slot-and-plot state.
- Tilled soil is a texture/material swap on the tagged tile.

## 8. Acceptance summary

- Every state transition requires the previous state and passes validation.
- All 24 starting cells are grass; a Plot Hoe is granted in the player's tools.
- Preparation timestamps persist across rejoins and unlock planting after five minutes.
- Offline growth works.
- Farm progress is saved per player and per slot/plot; profiles are never combined.
- All numbers come from config.
- Works on touch devices.

## 9. Dairy Farm

- The shared Countryside Dairy Yard is placed beside the Seed Shop and measures 90 by 76 studs. Its three cows use the user's rigged Cow model from Farm Plot 10, with its behavior, animation, and moo-sound scripts preserved. Each cow has a stable ID and milking prompt. Roaming is limited around each home point, and transparent collision-group barriers close the yard perimeter (including the open gate) to cows while still letting players pass.
- The visible server day lasts 60 minutes and begins at 06:00. A cow can be milked any time after dawn until the next dawn; missed days do not accumulate extra milk.
- Approach a cow and use its **Milk** prompt. The server validates profile state, distance, and the per-cow daily limit. A four-second procedural animation bends the player's body and moves both arms/hands; it supports both legacy `Motor6D` rigs and modern `AnimationConstraint` rigs and is rendered on every client.
- After the sequence completes, one `Milk` item per cow is added to `Inventory.Materials`. Interrupted sequences do not consume the daily claim. Milk sells at the Trading Post for 5 Coins each; crafting is outside the current scope.
- `Dairy.LastMilkedDay[cowId]` persists the per-player daily limit. The server day ID is derived from the shared configured cycle so it is consistent across servers and rejoins.
- The cow market prompt is inside the dairy shed. The shared yard holds at most 20 cows total: three public cows plus up to 17 purchased cows. Players can buy cows for 300 Coins or 5 Diamonds each until the shared yard reaches capacity; having more currency never bypasses this limit. The shop shows the total yard count and reports `You reached the maximum cow limit for this yard.` when full. Purchased-cow count is saved in `Dairy.OwnedCowCount`; owned cows respawn in the shared expanded yard when capacity is available and only their owner can milk them. Public cows stay public.
