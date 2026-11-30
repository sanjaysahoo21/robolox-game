# PROGRESS

Update after every task. Agent: tick `[x]`, add one line of notes. Humans: tick human tasks.

## Decisions log
| Date | Decision |
|---|---|
| — | Islands: Countryside (farm, hillside, fishing), Player Island, Town Island (later) |
| — | Private farm plots per player; travel by docks/boats within one place |
| — | Trading Post temporary; becomes Farm Mill + Fish Market with Town Island |
| 2026-11-29 | Phase 3 scope is crop selling and crop-storage upgrades only |
| 2026-11-29 | Keep farming steps simple and icon-led; selling the harvest is one tap |
| 2026-11-29 | Defer full-game playtesting until all planned phases are implemented; do not make phase-by-phase playtests a blocker for starting the next phase |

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

## Phase 3 — Trading Post and crop storage
- [x] P3-H0 Trading Post and tagged SellCounter found in the Studio place
- [x] P3-01 Crop selling service
- [x] P3-02 Persisted crop-storage upgrades
- [x] P3-03 Trading Post UI
- [ ] P3-H1 Human playtest (pending; not verified)

## Phase 4 — Fishing Yard
- [x] P4-H0 Tag the dock, generate and verify the pond, and save the place
- [x] P4-01 Fish config and weighted species
- [x] P4-02 Seated catch loop, tub, and server-validated collection
- [x] P4-03 Fishing tub status and Collect UI
- [x] P4-04 Species log and one-time first-catch rewards
- [x] P4-05 Server-validated fish sales
- [ ] P4-H1 Playtest (deferred until all planned phases are implemented)

## Dairy Farm — requested addition before Phase 5
- [x] DF-01 Shared 60-minute visible day cycle
- [x] DF-02 Three-cow Dairy Yard
- [x] DF-03 Persisted per-cow milking and procedural animation
- [x] DF-04 Milk inventory icon and interaction feedback
- [ ] DF-H1 Full playtest (containment and R15 motion checks passed; profile-backed inventory and persistence remain unverified)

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
- 2026-11-29 — Fishing character motion — Added client-side pose animation for Motor6D and AnimationConstraint rigs, including subtle seated idle movement and a left-hand fish handoff/place motion. Studio Play loaded the controller, showed non-identity idle joint transforms, and completed a catch into the tub; Team Create saved as version 161.
- 2026-11-29 — Guaranteed fishing catches — Reproduced the slipped-fish message: the active avatar uses AnimationConstraint joints, while the fishing animation required a right-shoulder Motor6D. Fish catches are now awarded to the tub even when the visual sequence cannot complete; non-Motor6D rigs continue with hook/fish visuals. Studio Play verified a Catch advancing the tub to 1/5 and showing Collect without the slip-off message; Team Create saved as version 159.
(Agent appends: date, task, what changed, open items "Needs human")
- 2026-11-29 — Inventory icon-grid UI — Replaced item rows with two-column icon tiles grouped by category, retaining counts, capacities, the fishing log, tool details, and the Bicycle Ride/Walk action. Pinned Rojo build and whitespace checks pass. Needs human: sync and review the layout in Studio; gameplay testing remains deferred until all planned phases are implemented.
- 2026-03-20 — Seated fishing implementation — Added server-authoritative timed catches, a persisted five-fish tub, collect-to-inventory UI, pond ripples/vegetation cleanup, and Fish Market sale UI/service. Rojo build and Luau diagnostics passed. An earlier Studio setup/save verification was reported, but a later inspection found no pond in the current Studio view; see the follow-up below. Dock descendants are anchored at runtime, and gameplay testing remains deferred until all planned phases are implemented.
- 2026-03-20 — Fishing yard sync follow-up — The current Studio view does not show a pond, so the earlier P4-H0 saved-place claim is not verified. The source builds a pond at runtime when a tagged dock has no nearby tagged water. The Rojo plugin is disconnected and showing port 34872, while this checkout's Rojo server is on 34873. Needs follow-up: connect the plugin to this checkout, build and verify the yard in Studio, then save the place. Gameplay testing remains deferred until all planned phases are implemented.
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
- 2026-11-29 — Phase 3 — Added server-validated crop sales, persisted three-tier crop-storage upgrades, Trading Post prompts/UI, and a full-inventory harvest hint. Rojo build and whitespace checks pass. Needs human: playtest sales, upgrades, persistence, rejection cases, and mobile UI in Studio.
- 2026-11-29 — Farming UI simplification — Added visual crop/action and coin/gem icons, hid unavailable seed choices, and reduced the Trading Post to crop visuals plus one-tap sell-all; the optional bag upgrade is secondary. Needs human: review icon clarity and test on phone in Studio.
- 2026-11-29 — Plant harvest timer — Added an icon-led billboard over planted crops showing `Water to start`, a server-synced `M:SS` countdown, and `Ready!`; timer text updates every second without rebuilding crop visuals. Needs human: verify timer placement, readability, and watering-to-ready timing in Studio.
- 2026-11-29 — Currency, crop pacing, and UI polish — Added Diamond seed purchases, 10 starting Diamonds (new profiles only), 2–30 minute crop timings, four Robux Diamond pack definitions with safe receipt processing, compact side-anchored panels, and category icons for inventory rows. Starter Coins remain 100 and crop sale prices remain crop-specific. Rojo build and `git diff --check` pass. Developer Product IDs still need Creator Dashboard setup; gameplay testing is deferred until the planned phases are implemented, as requested.
- 2026-11-29 — Fishing-yard interaction and pond grounding — Added the player-triggered BITE/reel sequence with procedural arm motion, hook-to-hand fish movement, and tub placement; bite input is enabled after the bobber cue. Grounded the existing pond, added a 36-stone shoreline, preserved lily pads during vegetation cleanup, and saved the tagged dock, seat, tub, pond, and fishing spot to Team Create (version 129). Gameplay, persistence, animation-feel, and mobile testing remain deferred until all planned phases are implemented.
- 2026-11-29 — Fishing collection log — Added the persistent species log to Inventory and a one-time 25 XP reward for each newly discovered species. Existing `Fishing.Collection` data is sanitized and reused; no profile schema migration was needed. Failed reward grants remain retryable. Saved to Team Create (version 131). Gameplay testing remains deferred as requested.
- 2026-11-29 — Dairy Farm cow integration — Moved the user-provided rigged cow from Farm Plot 10 into the Dairy Yard, preserved its Behavior, Animate, and Sound scripts, animations, and moo sounds, and cloned it for Daisy, Bessie, and Clover. Added stable IDs, DairyCow tags, and milking prompts; bounded roaming and pause while milking. Saved to Team Create (version 140). Gameplay testing remains deferred until all planned phases are complete.
- 2026-11-29 — Dairy Yard stabilization — Corrected the shed to a centered gable, added cow-only containment walls, bounded cow roaming, and replaced the Motor6D-only milking pose with client-side procedural motion for AnimationConstraint rigs. Play mode confirmed moving R15 joint transforms, a successful Milk response after pressing E, and a cow stopping at the east wall; the default/player collision group remains pass-through. The profile reported unloaded after the interaction, so saved inventory and daily-claim state could not be independently verified and the test may have used Daisy's claim for today. Removed temporary animation helpers and saved Team Create version 144. Needs human: verify Milk in Inventory with a loaded profile and check the yard on-device.
- 2026-11-30 — Dairy profile-backed verification attempt — Studio reported DataStore access, but `DataService` did not load the current profile during the test session; no profile data was changed. Inventory and rejoin persistence remain unverified. Needs human: close any other sessions using the same profile, then retry the Dairy test.
- 2026-03-20 — Dairy and legacy equipment cleanup follow-up — The v6→v7 migration passed a synthetic Studio test, preserving the active tools and unrelated profile fields while removing retired equipment keys. Rojo build and whitespace checks passed; no retired-equipment references remain in the repository or Studio hierarchy. Saved the Team Create place as version 169. After the user closed other sessions, another 40-second Play retry still did not load the profile; Dairy inventory and rejoin persistence remain unverified and no player profile data was changed. Needs human: check for another live session or remaining profile lock before retrying; do not force-steal a lock.
- 2026-11-30 — Dairy inventory visibility — Milk was present in the inventory snapshot but its Materials section was below the initial scroll viewport. Moved Materials near the top of the icon grid; Studio Play confirmed the Milk icon and count are visible without scrolling.
- 2026-11-30 — Dairy market sale — Added a server-validated Trading Post action to sell all stored Milk for 5 Coins each, with inventory rollback if crediting Coins fails. Play verified the market shows 9 Milk for 45 Coins and the server/client controllers load; no sale was made against the live profile. Needs human: verify inventory deduction and Coins credit with a test profile or explicit live-sale authorization.
- 2026-11-30 — Farm plot sign numbering — Reindexed the twelve farm slots from the row nearest the Seed Shop, left-to-right and then away from the shop. Replaced floating camera-facing labels with SurfaceGuis attached to each sign board; the Edit viewport confirms FARM 01 is printed directly on the board. Saved Team Create version 173.
- 2026-11-30 — Remaining sign labels attached — Converted the Fishing Yard and Welcome Arch labels from camera-facing BillboardGuis to SurfaceGuis on their sign boards. Audited the environment: all 12 farm labels and both other static sign labels are board-mounted, with no static sign BillboardGuis remaining. Moved the Welcome text clear of the arch beam. Saved Team Create version 175.
- 2026-11-29 — Fishing motion and spawn polish — Reversed the Pull, Take, and Place arm rotations; Play checks confirmed both hands move forward during Pull and Place. Added bounded fish swimming and staggered surface jumps, disabled the fish models' conflicting scripts, and kept the fish visible at the waterline. First spawn now faces the SeedShop from SeedShopApproach; later farm respawns remain unchanged. Rojo build, whitespace check, and Studio Play checks passed. Saved Team Create version 164.
- 2026-11-30 — Farm service startup and day-cycle recovery — Corrected a Luau syntax error that prevented FarmService from loading and blocked the FarmSync remote, which stalled client controller initialization. Slowed the synchronized day/night and in-game daily cycle from 20 to 60 minutes. Rojo build passes; restart Play to verify controller loading and the slower cycle.
- 2026-11-30 — Development farm access — Opened all tagged farm slots for plotting. Each player's plot state is saved independently by slot and plot, and legacy farm records migrate to that player's assigned spawn slot. Rojo build and whitespace checks pass; needs Studio playtest of plots across multiple slots and separate profile persistence.