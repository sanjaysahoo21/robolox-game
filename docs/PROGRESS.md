# PROGRESS

Update after every task. Agent: tick `[x]`, add one line of notes. Humans: tick human tasks.

## Decisions log
| Date | Decision |
|---|---|
| — | Islands: Countryside (farm, hillside, fishing), Player Island, Town Island (later) |
| — | Private farm plots per player; travel by docks/boats within one place |
| — | Trading Post temporary; becomes Farm Mill + Fish Market with Town Island |

## Phase 1 — Foundation (`docs/PHASE-1.md`)
- [ ] P1-H1 Human setup
- [ ] P1-01 Bootstrap
- [ ] P1-02 Config and types
- [ ] P1-03 DataService
- [ ] P1-04 CurrencyService
- [ ] P1-05 Net helper
- [ ] P1-06 HUD
- [ ] P1-07 DevTools
- [x] P1-H2 Tests T1–T9 passed (human-reported); tag `phase-1-complete` pending

## Phase 2 — Farm plots and crops
- [ ] P2-H0 World prerequisites (island, slots, tags)
- [ ] P2-01 … P2-08
- [x] P2-H1 Playtests T1–T7 passed (human-reported)
- [ ] P2-H1 Development features (playtest pending)

## Phase 3 — Tractor, automation, Trading Post
- [ ] P3-H0 Tractor/implement/Trading Post models
- [ ] P3-01 … P3-06
- [ ] P3-H1 Playtest

## Phase 4 — Fishing Yard
- [ ] P4-H0 Lake and props
- [ ] P4-01 … P4-05
- [ ] P4-H1 Playtest

## Phase 5 — Hillside mining
- [ ] P5-H0 Hillside and mine zones
- [ ] P5-01 … P5-06
- [ ] P5-H1 Playtest

## Phase 6 — Player Island, castle, travel
- [ ] P6-H0 Islands, docks, kit pieces
- [ ] P6-01 … P6-07
- [ ] P6-H1 Playtest

## Phase 7 — World Map, scores, visiting
- [ ] P7-H0 Map UI art
- [ ] P7-01 … P7-05
- [ ] P7-H1 Multi-player test

## Phase 8 — Retention and monetization (soft launch)
- [ ] P8-H0 Products/passes created, IDs filled
- [ ] P8-01 … P8-07
- [ ] P8-H1 Compliance review

## Phase 9 — Town Island (post-launch)
- [ ] P9-H0 Town art and NPCs
- [ ] P9-01 …
- [ ] P9-H1 Playtest

## Phase 10 — Hardening and launch
- [ ] P10-01 … P10-04
- [ ] P10-H1 Mobile/low-end tests
- [ ] P10-H2 Launch checklist

## Notes from agent sessions
(Agent appends: date, task, what changed, open items "Needs human")
- 2026-03-20 — Phase 1 source implementation — Added the Rojo mapping and P1 source modules, including the vendored ProfileStore license. JSON and whitespace checks pass. Rojo/Luau tools are not available in PATH, so source sync and Studio playtests remain unverified. Needs human: verify/install Rojo, sync to the Countryside place, then run T1–T9.
- 2026-11-28 — Countryside shoreline — Rounded and tapered the island terrain, adjusted coastal props, and restored the surrounding ocean. Saved to Team Create as version 24 (not published); Phase 2 systems remain incomplete.
- 2026-11-28 — Phase 1/2 implementation playtest — Added the Phase 2 farm loop and fixed bootstrap loading; Rojo build and whitespace checks pass. Studio verified till → seed purchase → plant → water → grow → harvest (2 Radish, 100 XP, level 2), empty-tank rejection, and `/coins`, `/spend`, `/diamonds`, `/reset`. Radish stage models now scale relative to plot size; a Ready-stage close-up shows the red root clearly. DataStore API access is disabled, so persistence and rejoin tests remain unverified; a fresh play session also did not expose loaded profile data. Needs human: enable Studio Access to API Services and retest persistence, multi-player isolation, out-of-range/full-inventory cases, and phone UI. Clear tall grass from the farm tiles in the world for unobstructed crop visuals. Phases 1 and 2 are not complete.
- 2026-11-28 — Persistence retest — Human enabled Studio Access to API Services and verified P1 T3: `/coins 500` persisted after stopping and rejoining. P1 T8 and Phase 2 rejoin, multiplayer, range, inventory, and phone tests remain outstanding.
- 2026-11-28 — Farm prompt feedback — Studio diagnostics found the player at another slot's plot 14 while assigned to slot 1; the client silently ignored locked/unowned plot prompts. The controller now opens a disabled explanation instead. Rojo build passes; restart Play to load and verify the client change. For the farm test, use plots 1–4 in the assigned slot.
- 2026-11-28 — Studio farm testing — All 24 plots are now unlocked in Studio for the assigned player only; live servers keep the saved plot count and private slot ownership. The active playtest was left running.
- 2026-11-28 — Farm loop playtest — Human verified buying seeds, tilling soil, planting Radish, waiting for it to grow, and harvesting. This confirms the basic planting-to-harvest loop; crop persistence across rejoin and remaining Phase 2 checks are still unverified.
- 2026-11-28 — Phase 1/2 human tests — Human reports all Phase 1 T1–T9 and Phase 2 T1–T7 tests passed, including the full-inventory harvest rejection (P2 T6). Implementation task checkboxes remain pending verification; completion tags have not been created.
- 2026-11-28 — Development quality-of-life features — Added sprint controls, a live inventory viewer, a free bicycle with ride/walk toggle, and unlocked all plots and configured crops in every server while preserving private farm slots. Rojo build and whitespace checks pass. Needs human: sync/restart Studio and test desktop/mobile sprint, inventory updates and persistence, bicycle mounting/dismounting and respawn, and unlocked content.
- 2026-11-28 — Rideable bicycle — Riding mounts the player in a VehicleSeat and uses server-owned physics for throttle/steering. Bicycle top speed is now 30 versus sprint speed 24. Studio playtest verified sitting, W/D movement and turning, farm prompt interaction while seated, Space and Inventory dismount, and bicycle cleanup. Needs human: test mobile controls and verify final visuals, collisions, and respawn behavior.
