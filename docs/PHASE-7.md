# PHASE 7 — World Map, scores, leagues and visiting

**Goal:** A map screen with Top 10 per league, town scores, visiting any castle (even offline owners) in read-only mode, and daily likes.
**Specs:** `docs/systems/world-map.md`, `docs/04-DATA-MODEL.md`.

## Human prerequisites
- World Map UI art (frame, castle style icons), `VisitArea` location, a "Leave" button style.
- Decide initial league bands and score numbers (starter values exist in the doc).

## Tasks

### P7-01 — Score config and ScoreService
- `Config/Score.luau`: beauty points source, diminishing returns thresholds, set bonuses, stage bonus, caps for likes and activity, league bands.
- Compute score from the saved layout on the server; recompute on layout change (debounced); write to `OrderedDataStore` at most once every few minutes per player and on leave.
- **Accept:** test script confirms formula results on sample layouts; no client input affects score.

### P7-02 — Leagues, seasons, cached Top 10
- League from score band; board key `Score_<SeasonId>_<League>`. Server cache refreshed every 2–5 min per league; clients read the cache only.
- Season ID from `Config/Time.luau`. Rollover logic belongs to Phase 8 but the data layout must support it.
- **Accept:** simulated load stays within DataStore budgets; cache handles failures gracefully.

### P7-03 — MapController
- Map screen: league tabs, Top 10 list with name/level/style/stage/score/likes, own rank (approximate), online castles on this server, "My castle" shortcut.
- Loading and error states; icons per style/stage.
- **Accept:** opens fast; never blocks gameplay if data fails.

### P7-04 — VisitService and visit builder
- `RequestVisit(userId)` with cooldown: server loads `Town_<userId>` via cache, validates version, sends compact layout, style, stage and public stats only.
- Client builds the town locally in `VisitArea` from the kit; camera-only mode; "Leave" returns to the previous place.
- **Accept:** under a second for a full layout on a mid-range device; visitor can change nothing; corrupt data shows a friendly message.

### P7-05 — Likes
- `RequestLike(userId)`: one per visitor per day per town, not own town, season cap, optional minimum account age rule; rate limited.
- **Accept:** duplicates and abuse rejected.

### P7-06 — Names and text safety
- If castle names are supported, filter via `TextService` before showing to others; otherwise use display names only.
- **Accept:** unfiltered text never reaches other players.

## Tests (human)
| # | Test | Expected |
|---|---|---|
| T1 | Build, check score | Matches formula |
| T2 | Two accounts at different scores | Correct league and Top 10 ordering after refresh |
| T3 | Visit offline player's castle | Exact layout, no interaction |
| T4 | Like twice / like own town | Rejected |
| T5 | Disconnect DataStore (Studio setting) | Map shows an error state, game still works |
| T6 | Phone emulator | Map and visit usable |

**Done when:** P7-01..06 ticked, T1–T6 pass, tag `phase-7-complete`.
