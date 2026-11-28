# System: World Map, Scores, Leagues and Visiting

## 1. Concept

A separate screen (UI) showing other players' castles, a Top 10 per league, and the player's rank. Tapping a castle opens a **visit**: a read-only view of that player's town. Competition is about building and style, not just spending.

## 2. Town score formula (starter values in `Config/Score.luau`)

```
TownScore = PieceBeauty + SetBonuses + StageBonus + min(Likes, LikeCap) + min(Activity, ActivityCap)
```

- **PieceBeauty:** sum of fixed beauty points per placed piece (not related to price). Diminishing returns: the 6th+ copy of the same piece counts 50%, the 16th+ counts 10% (stops spam).
- **SetBonuses:** for completing themed sets (walls + corners + gate = "Fortified Wall" bonus; garden set; etc.).
- **StageBonus:** castle stage × fixed value.
- **Likes:** total likes received; cap per season.
- **Activity:** small bonus for days played this season, capped.
- Premium cosmetic variants have the same beauty points as free variants.
- Recomputed on the server from the saved layout, never accepted from the client.

## 3. Leagues and seasons

| League | Score band (starter) |
|---|---|
| Bronze | 0–499 |
| Silver | 500–1,999 |
| Gold | 2,000–7,999 |
| Diamond | 8,000–24,999 |
| Royal | 25,000+ |

- A season lasts 4 weeks (`Config/Time.luau`). Each league has its own Top 10 board per season.
- Boards: `OrderedDataStore` named `Score_<SeasonId>_<League>`. A player is written to the board of their current league.
- At rollover: rewards by final league and rank (cosmetics, small Diamond amount, title). Scores carry over partially (for example 50%) so new seasons feel fresh but progress is respected. Rollover must be **idempotent** (safe if run twice).
- Weekly **Showcase** theme (for example "Winter Castle"): the most-liked town with the theme tag wins cosmetic rewards. Optional in Phase 8.

## 4. Data flow

1. On layout change, `ScoreService` recomputes the score (debounced) and writes to the board at most once every few minutes per player, and on leave.
2. `ScoreService` keeps a **server cache** of each league's Top 10 refreshed every 2–5 minutes (not per request). Clients read from the cache.
3. The map shows: Top 10 of the selected league, the player's rank (approximate from board lookup, cached), and a list of online players' castles on this server.
4. Castle entries show name, level, style icon, stage, score, and likes.

Respect DataStore request limits; log budget warnings.

## 5. Visiting

1. Client sends `RequestVisit(userId)` (cooldown, for example 3 s).
2. Server loads `Town_<userId>` through a short cache, validates version, and sends **only** the compact layout, style, stage and public stats.
3. The client builds the town from piece models in a local-only **`VisitArea`**, with a camera and a "Leave" button. No interaction, no server state, and the visitor cannot affect the owner's data.
4. If the owner is on the same server, the visitor may instead walk to the island by boat (optional).
5. **Like** button: `RequestLike(userId)` → server enforces one like per visitor per day per town, not your own town, and the cap.

## 6. UI (client)

- Map screen with stylized island icons or a list-plus-map hybrid; Top 10 tab; "My castle" button.
- Visit screen with owner's name, stage, score, like button, "Leave".
- Loading states for slow data; error messages for missing/corrupt data (never crash).

## 7. Anti-abuse

- Rate limit visit and like remotes.
- Ignore likes from accounts too new (optional rule, for example account age < 1 day) and from the same user repeatedly.
- Layout size limits prevent oversized payloads.
- Never send private data (inventory, currency) to visitors.
- Names shown through Roblox's display name APIs (filtering is handled by Roblox for names). Any player-typed text (castle names, banners) must be passed through Roblox text filtering before display to others. If castle names are offered, use `TextService` filtering.

## 8. Acceptance

- Score computed from layout matches the formula in a test script.
- Top 10 refresh does not exceed DataStore limits with simulated players.
- Visit builds in under a second for a full layout on a mid-range device.
- Like abuse attempts are rejected.
- Season rollover is idempotent.
