# PHASE 3 — Tractor, automation and Trading Post

**Goal:** Players drive a tractor with implements (plow, seeder, sprayer, harvester), load crops, and sell them at the Trading Post.
**Specs:** `docs/systems/farming.md` (sections 6–7), `docs/02-ECONOMY.md` (tools).
**Out of scope:** fishing/mining content, Farm Mill (Town Island), shop purchases.

## Human prerequisites
- Tractor model with `VehicleSeat`, attachment points for implements, trailer model.
- `TradingPost` building with `SellCounter` part(s), `TractorSpawn` part per slot.
- Test that the tractor drives acceptably on the island terrain.

## Tasks

### P3-01 — TractorService
- Spawn one tractor per player at `TractorSpawn`, owned by that player; despawn on leave or after idle time.
- Only the owner can sit. Anti-fling: clamp velocity, reset if flipped/out of bounds, cooldown on respawn.
- **Accept:** other players cannot drive it; no lingering tractors after leave.

### P3-02 — Implements
- Equip one implement at a time (Plow, Seeder, Sprayer, Harvester), gated by level and tool tier from `Config/Tools.luau`.
- Remote `RequestTractorAction(implement, tileIndices)` is **batched but verified per tile**: tile in the player's slot, within implement range of the tractor, state machine allows it, resources available, per-implement cooldown, max tiles per call.
- Behavior: plow tills; seeder plants the selected crop and consumes seeds; sprayer waters and consumes tank units; harvester harvests Ready tiles into inventory (capacity checked).
- Reuse `FarmService` functions; do not duplicate state logic.
- **Accept:** any invalid tile in a batch is skipped and reported; no cross-slot effects.

### P3-03 — Tool tiers and unlocks
- `Config/Tools.luau` defines tiers, levels, costs (Coins + materials), implement unlocks.
- Upgrade remote validates cost and level; deduct atomically.
- **Accept:** gates enforced; costs charged once.

### P3-04 — TradingPostService
- Remotes: `RequestSellAll(category)` and `RequestSell(itemId, amount)`.
- Validate near a `SellCounter`, inventory holds items, price from config (crops now; fish/ore tables already prepared for Phases 4–5).
- Total = Σ price × amount, computed server-side; remove items and add Coins in one function; log reason `Sell`.
- Optional oversell dip: if sold amount of one item exceeds a threshold in a short window, price drops temporarily (config, can be disabled).
- **Accept:** exact totals; items cannot be sold twice; far-away calls rejected.

### P3-05 — Trailer and load flow
- Trailer capacity upgrade increases crop capacity; harvested crops go to inventory (visual load on the trailer is a client effect).
- "Backpack full" prompt with pointer to the Trading Post.
- **Accept:** capacity respected; trailer visuals optional.

### P3-06 — Mobile tractor controls
- Large on-screen drive controls, implement selector buttons, optional steering assist (auto-straighten).
- **Accept:** playable on a phone emulator.

## Tests (human)
| # | Test | Expected |
|---|---|---|
| T1 | Drive plow over tiles | Tiles tilled |
| T2 | Seeder, sprayer, harvester in sequence | Full loop with the tractor |
| T3 | Try using another player's tractor | Not allowed |
| T4 | Sell all at Trading Post | Coins correct |
| T5 | Send tile lists with far or foreign tiles (test tool) | Rejected |
| T6 | Flip tractor / drive off map | Recovers safely |
| T7 | Phone emulator | Drivable |

**Done when:** P3-01..06 ticked, T1–T7 pass, tag `phase-3-complete`.
