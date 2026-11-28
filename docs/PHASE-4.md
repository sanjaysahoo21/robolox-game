# PHASE 4 — Fishing Yard

**Goal:** Cast, wait, reel, collect fish, log species, and sell at the Trading Post.
**Specs:** `docs/systems/fishing.md`, `docs/02-ECONOMY.md` (fish, tools).

## Human prerequisites
- Lake and docks with `FishingSpot` parts (`WaterType`, optional `Zone`), rod model with a tip attachment, bobber model, optional splash effects and sounds.

## Tasks

### P4-01 — Fish config and rod tiers
- `Config/Fish.luau`: species (id, name, rarity, value range, size range, optional zone and event window), rarity weights.
- Rod tiers in `Config/Tools.luau` (bite time modifiers, reel window width, rarity shift).
- **Accept:** matches economy doc; IDs stable and unique.

### P4-02 — FishingService
- `RequestCast(spotId, power)`: validate near spot, rod equipped, free inventory space, no active cast, cooldown. Create a single-use **cast token** with a server-chosen bite time; expire after about 15 s.
- Fire `BiteStarted(token)` at bite time. `RequestReel(token)` accepted only inside the reel window.
- Rare+ fish: second-stage timing check validated by server elapsed-time ranges (no client success flags).
- Loot: weighted rarity (rod/bait/zone shifts) → species → size. Add to inventory, update `Fishing.Collection`, XP, first-catch reward.
- Reject: early/late reel, reused tokens, casting while driving, spamming.
- **Accept:** a 10,000-cast simulation script (via MCP) matches weights within tolerance.

### P4-03 — FishingController
- Cast button, bobber state, bite indicator, timing bar with a generous mobile target.
- Handles error messages ("Too early", "The fish got away").
- **Accept:** works with mouse and touch; no client authority.

### P4-04 — Collection log and rewards
- UI grid of species (silhouettes until caught), rarity colors, best size; one-time first-catch reward.
- **Accept:** persists after rejoin.

### P4-05 — Selling fish
- Extend `TradingPostService` with fish prices from config (hook into the existing `RequestSell` flow).
- **Accept:** totals correct; fish removed once.

### P4-06 — Bait (optional, small)
- Bait items bought with Coins; consumed on cast; small rarity bonus.
- **Accept:** consumption exact; no negative counts.

## Tests (human)
| # | Test | Expected |
|---|---|---|
| T1 | Cast and reel correctly | Fish added, log updated |
| T2 | Reel too early/late, double reel | Rejected |
| T3 | Fish 50 times | Rarity feels reasonable |
| T4 | Full backpack | Clear message, no loss |
| T5 | Rejoin | Collection and inventory intact |
| T6 | Phone emulator | Timing bar usable |

**Done when:** P4-01..05 ticked (P4-06 optional), T1–T6 pass, tag `phase-4-complete`.
