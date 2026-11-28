# PHASE 5 — Hillside mining

**Goal:** Dig a block-grid mine on the hillside, collect ore and treasure, and watch holes refill at random times.
**Specs:** `docs/systems/mining.md`, `docs/02-ECONOMY.md` (ores, tools), `docs/03-ARCHITECTURE.md` (budgets).

## Human prerequisites
- Hillside terrain and cave entrances; `MineZone` volumes with attributes (`Layer`, `SizeX/Y/Z`, `CellSize`, `Seed`); `MineEntrance` parts.
- Pickaxe model. Ore block visuals (colored Parts are fine at first). Cave lighting.

## Tasks

### P5-01 — Ore config
- `Config/Ores.luau`: layers, ore probabilities by depth, hardness, drops, XP, sell values; refill ranges by hardness; daily Diamond cap (3).
- **Accept:** matches economy doc.

### P5-02 — MiningService core
- Per zone: deterministic ore type per cell from `seed + cellIndex + depth`; sparse table of mined cells `{cellIndex → RespawnAt}`.
- `RequestMine(zoneId, cellIndex)`: validate player in bounds, reach, cell unmined, tool tier ≥ requirement, swing cooldown, inventory space. Hit counters per player/cell with short expiry; break when hits ≥ `ceil(Hardness / ToolPower)`.
- Loot to inventory (server RNG), XP, `Stats.BlocksMined`.
- **Accept:** out-of-range, mined, too-hard, too-fast hits rejected.

### P5-03 — Regrowth sweep
- On break: `RespawnAt = now + random(min,max)`. Sweep every 30 s restores due cells in batches and notifies clients of affected chunks only.
- Delay respawn if a player occupies the cell volume. Cap mined cells per zone.
- **Accept:** holes refill at varied times; stable over hours (simulate with time skip via DevService).

### P5-04 — Chunk streaming to clients
- Client receives chunk data (mined set + seed) for nearby chunks only; builds blocks locally; removal/restore events update visuals.
- Start with Parts; keep an interface that allows a mesh-based renderer later.
- **Accept:** stays within budget; no hitching when entering the mine.

### P5-05 — Treasure chests
- Random timed spawns (count-limited per zone) at server-known cells; hint only when near.
- `RequestOpenChest(id)` validated by distance, existence, single claim; loot rolls; Diamond cap via `Mining.DailyDiamondsFound` and `DailyResetAt` (UTC).
- **Accept:** cap enforced across rejoin; no double claim.

### P5-06 — MiningController
- Swing input (click/hold; touch button with auto-target), hit cracks, break particles, backpack-full UI, return-to-surface button with cooldown.
- **Accept:** works on touch; no player trapped.

### P5-07 — Tool upgrades and selling
- Pickaxe tiers use Coins + materials; ore sells at Trading Post (reuse P3-04); materials kept for castle (Phase 6).
- **Accept:** costs charged once; ore sell totals correct.

## Tests (human)
| # | Test | Expected |
|---|---|---|
| T1 | Mine several block types | Correct drops and XP |
| T2 | Wait for refill | Cells return at different times |
| T3 | Hit unreachable cells (test tool) | Rejected |
| T4 | Two players mining | Server stays smooth |
| T5 | Find chests; rejoin and retry | Single claim; daily cap holds |
| T6 | Fill backpack | Clear message |
| T7 | Phone emulator | Playable |

**Done when:** P5-01..07 ticked, T1–T7 pass, tag `phase-5-complete`.
