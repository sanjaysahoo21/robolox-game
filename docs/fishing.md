# System: Fishing Yard (Countryside Island)

## 1. Concept

Relaxing, skill-light loop: cast → wait → reel at the right moment → collect fish → sell at the Trading Post (later Fish Market) or keep for the collection log.

## 2. World requirements (human)

- Lake with docks. `FishingSpot` parts along the shore/docks (attribute `WaterType` = `Lake`, optional `Zone` for rarity bonus).
- Rod model with an attachment for the line tip; a bobber model.

## 3. Flow and server authority

1. **Cast**: client sends `RequestCast(spotId, power)`. Server validates: player near the spot, rod equipped, inventory has space, no active cast, cooldown. Server creates a **cast token** with `CastAt` and a **server-chosen bite time** (random 2–8 s, modified by rod and bait). Client only receives "cast OK".
2. **Wait**: client shows the bobber. At the server's bite time the server fires `BiteStarted(token)`.
3. **Reel**: client shows a timing bar and sends `RequestReel(token, inputTimeClientEstimate)`. Server accepts only if now is within the **reel window** (for example, bite time + 0.2 to + 1.5 s, widened by rod tier) and the token is unused. Early or late reels fail ("The fish got away").
4. **Mini-game (optional second stage)** for Rare+ fish: a short timing bar. Result validated by the server using elapsed time ranges; never trust a "success" boolean from the client.
5. **Loot**: server rolls rarity (weights from `Config/Fish.luau`, shifted by rod/bait/zone), then species and size. Adds to inventory or to the collection log. Tokens are single-use and expire after ~15 s.

## 4. Rules

- RNG is server-side only.
- Rate limit casts and reels; reject token reuse.
- Auto-fishing (convenience) is a game pass or tier: server simulates the cast and reel itself, with a longer cycle time. It never gives better odds than active play.
- No fishing while driving the tractor or in another activity state.
- Bait is consumed on cast. Bait types come from config.

## 5. Data

- `Inventory.Fish[fishId]` counts, `Fishing.Collection[fishId]` = best size or `true`, `Stats.FishCaught`.
- First catch of a species gives a one-time reward (Coins, XP, sometimes materials).
- Rare "event fish" (golden hour) are time-limited config entries with `StartsAt/EndsAt` (UTC).

## 6. UI

- Context button "Cast" near a spot (touch friendly).
- Timing bar with a large target zone for mobile.
- Collection log: grid of species with silhouettes until caught, rarity colors, best size.
- Backpack-full message with a quick "Go sell" pointer.

## 7. Acceptance

- Cheating attempts (reeling before bite, reusing tokens, casting too fast) are rejected and logged.
- Loot distribution over 10,000 simulated casts matches config weights within tolerance (script via MCP).
- Works on touch and mouse; collection log persists.
