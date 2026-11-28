# System: Farming (Countryside Island)

## 1. Concept

Each player has **private farm plots** in their own slot on the Countryside Island. Other players cannot see changes happen to them in a way that lets them interact, and cannot harvest or water them (co-op help is a later opt-in feature).

Loop: **Till → Plant → Water → Grow → Harvest → Load → Sell at Trading Post.**

## 2. Plot state machine

| State | Meaning | Allowed action → next state |
|---|---|---|
| `Empty` | Not used (not stored, missing entry) | Till → `Tilled` |
| `Tilled` | Soil ready | Plant(cropId) → `Planted` |
| `Planted` | Seed in ground, not watered | Water → `Growing` |
| `Growing` | `ReadyAt = WateredAt + growTime` | Time passes → `Ready` (derived, not stored) |
| `Ready` | Can be harvested | Harvest → `Empty` (or `Tilled` if "keep tilled" upgrade) |

Rules:
- Growth starts **only** after watering. Stage progress = `(now - WateredAt) / growTime`.
- `Ready` is derived on read (`now >= ReadyAt`); no timers.
- Harvest adds 1–3 crops (weighted by tool tier) to Inventory (capacity check; if full, the action is rejected with a message).
- Speed-up with Diamonds sets `ReadyAt = now` (see monetization doc). Logged.
- Wilting is **not** implemented (never punish players for being away).

## 3. Server validation (every action)

1. Player and profile loaded.
2. Plot belongs to the player's slot (`PlotService` ownership).
3. Player/tractor within range of the plot (default 12 studs for hand tools, tractor measured from implement).
4. State machine allows the action.
5. Resources are sufficient (seed in inventory or Coins, water units).
6. Per-player rate limit on the remote.
Any failure returns `{ok=false, reason}`; no state changes.

## 4. Seeds

Seeds are bought with Coins at a **Seed Shop** (counter near farm, tagged `SeedShop`) or taken from a quick "seed bag" UI. Config in `Config/Crops.luau`. Unlock by player level.

## 5. Water: borewell and tank

- Each slot has a `Borewell`. Player interacts to **pump** water into their **water tank** (units).
- Tank: capacity by tier; refills slowly over time using `WaterTank.UpdatedAt` (timestamp). Starter: capacity 20, refill 1 unit / 60 s.
- Watering one plot costs 1 unit. Tier upgrades increase capacity and refill speed.
- Sprinkler tier: waters a radius automatically when crops are planted (automation tier).

## 6. Tractor and implements (Phase 3)

| Tier | Unlock | Behavior |
|---|---|---|
| Hand tools | Start | One plot per action |
| Tractor (rental → owned) | Level 5 | Driving with the plow implement tills every tile it passes over |
| Seeder implement | Level 8 | Plants the selected crop on tilled tiles driven over, consuming seeds |
| Sprayer implement | Level 10 | Waters tiles driven over, consuming water |
| Auto-harvester | Level 14 | Harvests Ready tiles driven over into the trailer |
| Auto-sprinklers | Level 16 | Waters planted tiles automatically (placed per plot group) |

Server checks each tile-affecting call: tractor owner, implement equipped, tile within implement range, state machine, resources, per-implement cooldown. Never trust client-reported tile lists in bulk without verifying every tile.

**Trailer/backpack:** harvested crops go to inventory (capacity limited). A trailer upgrade raises capacity. Selling is at the Trading Post.

## 7. Trading Post (temporary until Town Island)

- Sells: crops, fish, ore. Prices from config.
- `SellAll` and `SellItem(itemId, amount)` remotes, validated against the inventory.
- Replaced later by Farm Mill and Fish Market with same service interface.

## 8. Visuals (client-driven)

- Crop model stage chosen from `progress` computed from timestamps, updated by the client every few seconds or on proximity.
- The server keeps only data; crop visuals can be spawned client-side for the owner (and for others on the same server, optional).
- Tilled soil is a texture/material swap on the tagged tile.

## 9. Acceptance summary

- Every state transition requires the previous state and passes validation.
- Offline growth works.
- No other player can affect your plots.
- All numbers come from config.
- Works on touch devices.
