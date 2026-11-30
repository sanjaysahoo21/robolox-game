# PHASE 2 — Farm plots and crops (hand tools)

**Goal:** On the Countryside Island each player can use every farm slot and run the full manual loop: till → water soil → prepare → plant → water crop → grow (offline-safe) → harvest → inventory. Progress is stored separately in each player's profile, keyed by farm slot and plot.
**Specs to read:** `docs/farming.md`, `docs/02-ECONOMY.md` (crops), `docs/04-DATA-MODEL.md`, `docs/06-WORLD-CONTRACT-AND-ASSETS.md`.
**Out of scope:** selling (Phase 3), fishing, mining, castle, shop, monetization.

## Human prerequisites (must be ready before AI tasks)
- Countryside Island blocked out; `FarmPlotSlot` models (one per max player, `SlotId`), each with `FarmPlot` tiles (`PlotIndex` 1–24) and a `Borewell`.
- `SeedShop` part. Crop stage models or accept placeholder parts.
- Tags and attributes exactly as in `06`.

## Tasks

### P2-01 — Config and tags
- Create `Config/Crops.luau`, `Config/Levels.luau` (XP per level, unlocks), `Config/Water.luau` (tank capacity 20, refill 1 unit/60 s). Extend `Tags.luau` with all farm tags.
- Values from `02-ECONOMY.md` only.
- **Accept:** type-checks; no numbers hardcoded elsewhere.

### P2-02 — InventoryService and LevelService
- `InventoryService`: `Add(player, category, id, amount)`, `Remove`, `Has`, `GetFreeSpace`; capacity per category from profile; reject invalid amounts; fire `InventoryChanged` signal.
- `LevelService`: `AddXP(player, amount, reason)`, level-up detection, set Player attributes `Level`, `XP`.
- Extend profile template and add migration `v2` if needed (see data model).
- **Accept:** overfilling rejected, no negatives, level-ups correct.

### P2-03 — PlotService (slot assignment)
- On data loaded, assign a `FarmPlotSlot` as the player's spawn area; store `SlotId` in memory (not saved); free on leave.
- Spawn the player in front of the SeedShop on first join; later respawns return to their assigned spawn area's first plot.
- **Accept:** two players get different slots; slot reused after leave; none left unassigned when slots run out (kick with message or queue).

### P2-04 — FarmService state machine
- Remotes: `RequestTill(slotId, plotIndex)`, `RequestPlant(slotId, plotIndex, cropId)`, `RequestWater(slotId, plotIndex)`, `RequestHarvest(slotId, plotIndex)`.
- States per `farming.md` section 2. Server validates: loaded, slot/plot exists, range, state, resources, rate limit.
- Saved sparse in the player's `Farm.Plots`, keyed by slot and plot, with `PlantedAt`, `WateredAt`, and `ReadyAt`.
- Harvest: yield 1–3 weighted, add via InventoryService, grant XP, reset the plot.
- **Accept:** cannot skip states or act from far away; progress remains per-player and per-slot; seeds deducted once.

### P2-05 — Borewell and water tank
- `RequestPump()` near `Borewell`; tank units stored with `UpdatedAt`; lazy refill calculation on read.
- Watering costs 1 unit; reject when empty.
- **Accept:** tank refills while offline; capacity enforced.

### P2-06 — Pure growth functions + checks
- `Farm/Growth.luau` (shared): `GetStage(plotData, now, cropConfig)` returns state and progress. No side effects.
- Verify with MCP `execute_luau` for: before watered, mid-growth, ready, far-future time, future-timestamp corruption (repair/log).
- **Accept:** results match expectations; crop with past `ReadyAt` is Ready on join.

### P2-07 — FarmController (client)
- Plot Hoe action for tilling, then plot prompts or tap UI for soil prep, planting (seed picker listing unlocked crops), crop watering, harvest, and pumping.
- Plot visuals from `GetStage` (update every few seconds and on proximity); soil visual change on tilled.
- Mouse and touch; clear error toasts from server `{ok=false, reason}`.
- **Accept:** full loop playable; no client-side authority.

### P2-08 — Seed shop and tutorial hooks
- Buy seeds with Coins at `SeedShop` (server-validated, unlock level respected).
- Emit tutorial events (`Till`, `Prepare`, `Plant`, `Water`, `Harvest`) for Phase 8.
- **Accept:** purchases deduct once; locked seeds refused.

## Tests (human)
| # | Test | Expected |
|---|---|---|
| T1 | Hoe a grass cell → water soil → wait 5 min → plant radish → water crop → wait 2 min → harvest | Crops in inventory, XP and level up |
| T2 | Water tilled soil, leave and rejoin after 5 min | Plot is Prepared on join |
| T3 | Plant, water, leave and rejoin after the crop timer | Plot is Ready on join |
| T4 | Two players use the same farm slot | Each sees only their own saved plot state |
| T5 | Out-of-range actions (use `/` test tools) | Rejected |
| T6 | Empty tank watering | Rejected with message |
| T7 | Full inventory harvest | Rejected clearly |
| T8 | Phone emulator | Usable controls |

**Done when:** P2-01..08 ticked, T1–T8 pass, tag `phase-2-complete`.

Implementation decisions: purchased seeds use a separate uncapped seed pouch (developer selected); crop capacity applies only to harvested produce. The Phase 2 starter progression is 100 XP per harvest and `100 × currentLevel` XP per next level, approved for this prototype and subject to playtest tuning.

Development availability: all 24 plots in every farm slot and all configured crops are unlocked in every server until final progression rules are planned. Every player can use any slot, while plot state stays in that player's separate profile. Sprint, an inventory viewer, and a free starting bicycle are added as development quality-of-life features.
