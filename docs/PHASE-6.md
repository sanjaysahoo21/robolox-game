# PHASE 6 — Player Island, castle building and travel

**Goal:** Each player owns an island with a ruined castle, builds from a modular kit, saves the layout, and travels between islands by dock.
**Specs:** `docs/systems/player-island.md`, `docs/03-ARCHITECTURE.md` (islands, travel), `docs/04-DATA-MODEL.md` (castle layout).

## Human prerequisites
- `IslandSlot` islands (one per max player) with `CastleFoundation`, `GridOrigin` (`GridCellSize`, `GridWidth`, `GridDepth`).
- `Dock` parts with `Destination`, `TravelAnchor` parts on each island.
- Kit pieces in `ReplicatedStorage.Assets.CastlePieces` with `PieceId`, footprint attribute, pivot at footprint corner. Minimum set: path, fence, wall, corner, tower, gate, keep stage 1, flower bed, banner.

## Tasks

### P6-01 — Castle config
- `Config/CastlePieces.luau`: numeric IDs (stable forever), size, cost (Coins + materials), beauty points, unlock level, category, per-type cap, variant list. `Config/Castle.luau`: stages, styles, caps (total 300), refund rules.
- **Accept:** IDs unique; matches economy doc.

### P6-02 — IslandService
- Assign a free `IslandSlot` on join; load `Town_<UserId>` and rebuild the layout in the slot; handle missing/corrupt data safely (log, start from ruin).
- **Accept:** identical layout after rejoin; slots reused.

### P6-03 — CastleService
- Server occupancy grid per island. `RequestPlace`, `RequestRemove`, `RequestMove` with all validations in `player-island.md` section 3. Costs deducted atomically with placement; refunds per config.
- Debounced save to `Town_<UserId>` (10 s) and on leave; compact array format.
- **Accept:** overlap, out-of-bounds, locked, caps, insufficient resources all rejected.

### P6-04 — CastleController
- Edit mode UI: category inventory drawer with costs and missing materials, ghost preview (green/red), grid snap, rotate, confirm/cancel, remove/move. Mobile one-finger drag, pinch zoom.
- Client validity preview is feedback only; server decides.
- **Accept:** usable on touch; never desyncs from the server layout.

### P6-05 — Castle stages and styles
- Stage requirements from config; swap central castle model by stage; style choice (free + premium placeholders).
- Update Player/Island attributes for stage and style.
- **Accept:** requirements enforced; stage persists.

### P6-06 — TravelService and TravelController
- `RequestTravel(destination)` from a `Dock`: validate distance, cooldown, no travel while driving a tractor (or auto-dismount). Fade out, move character to the destination `TravelAnchor`, fade in. Optional boat animation.
- **Accept:** cannot travel without being at a dock; no stuck states.

### P6-07 — Staged unlock
- Player Island and travel unlock after the tutorial milestone (first sale or level 3); show a clear message when locked.
- **Accept:** locked players cannot use the dock.

## Tests (human)
| # | Test | Expected |
|---|---|---|
| T1 | Place, move, remove pieces | Costs and refunds correct |
| T2 | Overlap / out-of-bounds / locked piece | Rejected with reason |
| T3 | Leave and rejoin | Exact same layout |
| T4 | Upgrade castle stage | Model changes, requirements consumed |
| T5 | Travel both ways | Smooth, no stuck character |
| T6 | Two players | Separate islands, each sees the other's castle |
| T7 | Phone emulator | Placement usable |

**Done when:** P6-01..07 ticked, T1–T7 pass, tag `phase-6-complete`.
