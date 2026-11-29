# 05 — Roadmap (all phases)

Owner tags: **[AI]** agent task · **[H]** human task · **[BOTH]** joint.
Task IDs are used in agent prompts (for example `P2-03`). Each AI task ends with the report and progress update from `AGENTS.md`.
Order matters: finish a phase's human prerequisites before its AI tasks.

**Soft launch point:** after Phase 8. Town Island (Phase 9) ships as the first big update.

**Testing policy:** finish the currently planned phases first, then run a consolidated full-game playtest before beginning another development cycle. Do not block the next planned phase on phase-by-phase playtests; required world/setup prerequisites still apply.

---

## Phase 1 — Foundation
Detailed agent-ready spec: `docs/PHASE-1.md` (tasks P1-01 to P1-07, tests T1–T9).

| ID | Owner | Task |
|---|---|---|
| P1-H1 | [H] | Setup checklist in `00-HUMAN-GUIDE.md` (tools, repo, Rojo, MCP, published place, API access, ProfileStore file) |
| P1-01…07 | [AI] | Bootstrap, config/types, DataService, CurrencyService, Net, HUD, DevTools |
| P1-H2 | [H] | Run tests T1–T9, tag `phase-1-complete` |

---

## Phase 2 — Countryside Island: farm plots and crops
Spec: `systems/farming.md`.

**Human prerequisites**
- [H] Block out the **Countryside Island** (terrain, water, paths) with temporary look.
- [H] Place and tag **`FarmPlotSlot`** areas (one per max player), each containing **`FarmPlot`** tiles with `PlotIndex` attributes; place a **`Borewell`** per slot. See `06`.
- [H] Provide simple crop stage models (3 stages: seedling, growing, ready) per crop, or accept placeholder parts for now.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P2-01 | [AI] | `Config/Crops.luau`, `Config/Levels.luau`, `Types` for farm data, `Tags.luau` | Values match `02-ECONOMY.md` |
| P2-02 | [AI] | `InventoryService` (add/remove/capacity) and `LevelService` (XP, levels) | Capacity and invalid amounts rejected |
| P2-03 | [AI] | `PlotService`: assign `FarmPlotSlot` to joining player, free on leave, ownership attribute | Two players get different slots; slot reused after leave |
| P2-04 | [AI] | `FarmService` plot state machine (Empty → Tilled → Planted → Watered/Growing → Ready → Harvest) with timestamps, server validation, range checks | Cannot skip states, cannot touch other players' plots |
| P2-05 | [AI] | Borewell and water tank (units, refill by timestamp) | Watering costs units, refills over time even offline |
| P2-06 | [AI] | Offline growth and stage calculation function (pure) + unit checks via MCP | Crop with `ReadyAt` in the past is Ready on join |
| P2-07 | [AI] | `FarmController`: proximity prompts / tap UI for till, plant (seed picker), water, harvest; stage visuals from timestamps | Works with mouse and touch |
| P2-08 | [AI] | Hand-tool version of the loop (no tractor yet), first-use tutorial hooks | Full manual loop plays |
| P2-H1 | [H] | Playtest: till, plant, water, wait, harvest, mobile check; tune `Crops` numbers | Loop feels clear |

---

## Phase 3 — Trading Post and crop storage
See [PHASE-3.md](./PHASE-3.md). The current implementation scope is crop selling and persisted crop-capacity upgrades. Tractor spawning, driving, implements, and automation are explicitly deferred and are not active gameplay features.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P3-01 | [AI] | Server-validated crop sales at the Trading Post | Correct configured prices; inventory removed once; Coins respect the cap |
| P3-02 | [AI] | Persisted crop-storage upgrades | Three tiers add 30 slots each for 250/500/1,000 Coins |
| P3-03 | [AI] | Simple, icon-first Trading Post UI | Crop icons, one-tap sell-all, and a secondary storage upgrade |
| P3-04 | [AI] | Hide tractor and implement gameplay UI | Legacy saved fields remain preserved but are not exposed as active features |
| P3-H1 | [H] | Playtest sales, upgrades, persistence, rejection cases, and mobile UI | Human verification pending |

---

## Phase 4 — Fishing Yard
Spec: `docs/fishing.md`.

**Human prerequisites**
- [H] Lake water tagged `FishingWater` and dock tagged `FishingDock`; the server creates a spot if no `FishingSpot` is tagged.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P4-01 | [AI] | Fish species, catch interval, tub capacity, weights, colors, and prices | Configured, server-side rolls |
| P4-02 | [AI] | `FishingService`: seated catches, tub, and collection | Server validated; full tub pauses |
| P4-03 | [AI] | `FishingController`: compact tub status and Collect | Touch-friendly |
| P4-04 | [AI] | Species log and first-catch rewards | Discovered species persist; each new species grants 25 XP once |
| P4-05 | [AI] | Sell fish at `FishMarket` (fallback: Trading Post counter) | Server range/value validation |
| P4-H1 | [H] | Playtest after all planned phases are implemented | Deferred |

## Dairy Farm — requested addition before Phase 5
Spec: `docs/farming.md` section 10.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| DF-01 | [AI] | Shared 20-minute visible day cycle and stable in-game day ID | Lighting reaches 06:00 dawn each cycle; servers agree on day ID |
| DF-02 | [AI] | Three-cow Dairy Yard in the Countryside world | Tagged cow models have unique stable `CowId` values |
| DF-03 | [AI] | Persisted per-player, per-cow milking with procedural character motion | One Milk per cow per day; interrupted motions do not consume the claim |
| DF-04 | [AI] | Milk inventory icon and interaction feedback | Milk appears in Materials; duplicate same-day collection is rejected |
| DF-H1 | [H] | Playtest after all planned phases are implemented | Deferred |

---

## Phase 5 — Hillside mining
Spec: `systems/mining.md`.

**Human prerequisites**
- [H] Hillside terrain, cave entrances, **`MineZone`** volumes (attributes `Layer`, `Size`), pickaxe model, ore block visuals (or accept simple colored blocks).

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P5-01 | [AI] | `Config/Ores.luau`, depth layers, loot tables | Matches economy doc |
| P5-02 | [AI] | `MiningService`: chunked cell grid per `MineZone`, hit validation (range, cooldown, tier, hardness), loot to inventory | Cannot mine out of range/twice |
| P5-03 | [AI] | Regrowth sweep: mined cells get `RespawnAt` random in range; batched restore every 30 s; client updated by chunk | Holes refill at random times |
| P5-04 | [AI] | Treasure chests: random timed spawns with server-held positions, loot rolls, small daily Diamond cap | Cap enforced, no duplicate claim |
| P5-05 | [AI] | `MiningController`: swing input, hit feedback, block removal visuals, backpack full UI | Works on touch |
| P5-06 | [AI] | Tool upgrades using Materials (hook into tools config) | |
| P5-H1 | [H] | Playtest pace and lag with several players; tune hardness and drops | |

---

## Phase 6 — Player Island and castle building, travel
Specs: `systems/player-island.md`, travel in `03-ARCHITECTURE.md`.

**Human prerequisites**
- [H] **Player Island** slots (`IslandSlot`) each with a **`CastleFoundation`** ruin, grid bounds attributes.
- [H] **Docks** (`Dock` with `Destination` attribute) and anchors (`TravelAnchor`) on each island; a boat model if wanted.
- [H] Castle piece models (kit), at least: path, fence, wall, corner, tower, gate, small keep stage 1, flower bed, banner. Each with `PieceId` attribute and pivot at grid corner.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P6-01 | [AI] | `Config/CastlePieces.luau` (IDs, size, cost, materials, beauty points, unlock level) | IDs unique and stable |
| P6-02 | [AI] | `IslandService`: slot assignment, load saved layout at join | Same layout after rejoin |
| P6-03 | [AI] | `CastleService`: placement validation (bounds, collision grid, ownership, unlock, caps, costs), remove/move, layout save to `Town_<id>` | Illegal placement rejected |
| P6-04 | [AI] | `CastleController`: ghost preview, grid snap, rotate, confirm, edit mode, mobile controls | |
| P6-05 | [AI] | Castle stages (ruin → stage 1…4) and style selection | |
| P6-06 | [AI] | `TravelService` and `TravelController`: dock prompt, fade, move between islands, cooldown | No travel while carrying vehicle, if rule set |
| P6-07 | [AI] | Staged unlock flow (island unlocks after first milestones) | |
| P6-H1 | [H] | Playtest building feel; adjust piece pivots/sizes; add more pieces | |

---

## Phase 7 — World Map, scores, leagues, visiting
Spec: `systems/world-map.md`.

**Human prerequisites**
- [H] World Map UI art (frame, castle icons per style), visit area (`VisitArea`) location.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P7-01 | [AI] | `ScoreService`: compute town score from layout, write to OrderedDataStore with throttling | Score matches formula |
| P7-02 | [AI] | Leagues and season boards; cached Top 10 per league (refresh 2–5 min) | No DataStore budget warnings |
| P7-03 | [AI] | `MapController`: map screen, castle list/pins, Top 10, own rank | |
| P7-04 | [AI] | `VisitService` + client visit builder from compact layout, read-only | Visitor cannot change anything |
| P7-05 | [AI] | Likes (1 per visitor per day per town, capped) | Duplicates rejected |
| P7-H1 | [H] | Test with 2–4 players, mobile, and slow connection | |

---

## Phase 8 — Retention, monetization and polish (soft launch point)
Specs: `systems/monetization.md`, `08-RETENTION-AND-SOCIAL.md`.

**Human prerequisites**
- [H] Create Developer Products and Game Passes on the Roblox dashboard, copy IDs into `Config/Products.luau`, set prices.
- [H] Icons, store UI art, sounds.

| ID | Owner | Task | Acceptance |
|---|---|---|---|
| P8-01 | [AI] | `ShopService` with `ProcessReceipt` (idempotent), pass checks, diamond grants, logging | Duplicate receipt grants once |
| P8-02 | [AI] | Shop UI and Diamond sinks (speed-up, plots, cosmetics, backpack) | |
| P8-03 | [AI] | `DailyService` (streak rewards), `QuestService` (daily/weekly quests), soft quest arrow | |
| P8-04 | [AI] | `SeasonService`: season rollover, rewards, league promotion | Rollover is safe and idempotent |
| P8-05 | [AI] | Co-op help: friends in the same server can water each other's crops for a bonus (no stealing) | |
| P8-06 | [AI] | `TutorialController` with staged unlocks | New player finishes tutorial |
| P8-07 | [AI] | Analytics events (funnel steps, session length, purchases) | |
| P8-H1 | [H] | Compliance review (odds disclosure if any random paid item, no pressure tactics), soft launch plan | |

---

## Phase 9 — Town Island (jobs and NPCs) — post-launch update 1
Spec: `systems/town-jobs.md`.

**Human prerequisites**
- [H] Town Island, 5 buildings (Pizza, Barber, Café, Supermarket, Mechanic), NPC models and animations, job tools.

| ID | Owner | Task |
|---|---|---|
| P9-01…0x | [AI] | `JobService`, `NpcQueueService` (lazy queue with cap), job mini-games, ingredient bonus from farm items, Farm Mill and Fish Market replacing Trading Post, job XP and tips |
| P9-H1 | [H] | Playtest pacing and cap numbers |

---

## Phase 10 — Hardening, performance and launch
Specs: `07-TESTING-AND-SECURITY.md`, `09-LAUNCH.md`.

| ID | Owner | Task |
|---|---|---|
| P10-01 | [AI] | Security audit pass against checklist; fix findings |
| P10-02 | [AI] | Performance pass (budgets in `03`), remote and DataStore usage report |
| P10-03 | [AI] | Data migration tests with old sample profiles |
| P10-04 | [BOTH] | Exploit attempt session (humans try; agent patches) |
| P10-H1 | [H] | Mobile and low-end device testing |
| P10-H2 | [H] | Launch checklist (`09-LAUNCH.md`) |
