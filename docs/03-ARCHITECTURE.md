# 03 — Architecture

## 1. Principles

1. **Server-authoritative.** Clients send intentions; the server decides.
2. **One place, multiple islands.** A single Roblox place contains Countryside, Player Island slots and (later) Town Island. Travel is an in-place transition, not a Teleport.
3. **Data-driven.** Crops, fish, ores, pieces, tools, products are config tables. Adding content should not need new code.
4. **Timestamps over timers.**
5. **Fail soft.** Missing world objects or failed DataStore calls log a clear message and degrade safely.

## 2. Services (server) and controllers (client)

| Server service | Responsibility | Phase |
|---|---|---|
| `DataService` | Load/save profiles, migrations | 1 |
| `CurrencyService` | Coins, Diamonds, attributes, signals | 1 |
| `InventoryService` | Crops, fish, ore, materials, capacity | 2 |
| `LevelService` | XP and levels | 2 |
| `PlotService` | Assigns farm plot slots to players | 2 |
| `FarmService` | Plot state machine, crops, watering | 2 |
| `TractorService` | Tractor spawn, implements, range checks | 3 |
| `TradingPostService` | Sell items, price rules | 3 |
| `FishingService` | Timed Catch validation, catch animation, loot | 4 |
| `MiningService` | Cells, hits, loot, regrowth sweep | 5 |
| `IslandService` | Assigns Player Island slots | 6 |
| `CastleService` | Placement validation, save/load layout | 6 |
| `TravelService` | Dock and boat transitions | 6 |
| `ScoreService` | Town score, leaderboards, leagues | 7 |
| `VisitService` | Sends layout data for visiting | 7 |
| `QuestService`, `DailyService`, `SeasonService` | Retention | 8 |
| `ShopService` | Products, passes, receipts | 8 |
| `JobService`, `NpcQueueService` | Town Island | 9 |
| `AnalyticsService`, `LogService` | Events and logs | 8–10 |
| `DevService` | Studio-only test commands | 1 |

| Client controller | Responsibility |
|---|---|
| `HudController` | Coins, Diamonds, level, quest arrow |
| `FarmController`, `TractorController` | Input, plot prompts, visuals per stage |
| `FishingController`, `MiningController` | Input, mini-game UI, effects |
| `CastleController` | Placement ghost preview, edit mode |
| `MapController` | World Map UI |
| `ShopController` | Store UI |
| `TravelController` | Fade and boat UI |
| `TutorialController` | Staged onboarding |

## 3. Networking (`Net.luau`)

- All remotes created in `ReplicatedStorage.Remotes`, names listed once in `Net.luau`.
- Server wrapper per remote: **rate limit** (default 10/s, tunable), **argument validator**, `pcall` around handler, warning with remote and player name on failure.
- Prefer **RemoteEvents** for actions and **Player attributes** for simple replicated values (Coins, Diamonds, Level). Use RemoteFunctions sparingly and never invoke the client from the server expecting a reply.
- Large payloads (castle layouts, leaderboards) are sent once, compact, and cached on the client.

## 4. Tags and the World Contract

Code finds world objects via `CollectionService` tags and attributes, listed in `06-WORLD-CONTRACT-AND-ASSETS.md` and mirrored in `Tags.luau`. Example tags: `FarmPlotSlot`, `Borewell`, `TradingPost`, `FishingSpot`, `MineZone`, `Dock`, `IslandSlot`, `CastleFoundation`. No code may depend on object names.

## 5. Islands, slots and travel

- **Countryside** is shared in each server. Each player gets a **private farm plot area** (slot) that other players cannot affect and cannot interact with.
- **Player Island slots:** the world has N identical slot anchors (`IslandSlot` tag). `IslandService` assigns a free slot when a player joins and loads their saved layout into it. Others can see it (read-only).
- **Travel:** `TravelService` handles `RequestTravel(destination)` from a `Dock`. Server validates distance and cooldown, then moves the character to the destination anchor. Client shows a short fade and a boat animation (optional).
- **Server size:** start with 12 players. Slot count equals max players.
- **StreamingEnabled** on. Keep each island's part count within the budget in section 8.

## 6. Visiting other players

Visiting a player who is offline or on another server uses **saved data**:
1. Client asks `RequestVisit(userId)`.
2. Server checks cooldown, loads compact layout from DataStore (cached), sends layout data to that client.
3. Client builds the read-only town locally in a visit area (no gameplay, camera only). Server never trusts anything from the visit.
Full spec in `systems/world-map.md`.

## 7. Data and saving

- ProfileStore with session locking. Details in `04-DATA-MODEL.md`.
- Castle layout is stored under a **separate key** to keep the profile small.
- Leaderboards use `OrderedDataStore`, written at most every few minutes per player and read through a server-side cache (refresh every 2–5 minutes). Respect DataStore request budgets.
- Purchases are logged with receipt IDs for idempotency.

## 8. Performance budgets (starting limits, adjust after profiling)

| Item | Budget |
|---|---|
| Parts per player farm plot area | ≤ 400 |
| Total castle pieces per player | ≤ 300 (and ≤ 1,500 parts equivalent) |
| Active mining cells loaded per server | Use chunks; ≤ 6,000 visible at once |
| Server tick work | No loops over all players every frame; use events or 1–5 s sweeps |
| Remote calls per player | ≤ 10/s average |
| Memory on mobile | Test on a low-end phone |

## 9. Time

- Server time is `os.time()` (UTC). Never use client time for rewards or growth.
- Day boundary for dailies = UTC midnight (or configured offset in `Config/Time.luau`).
- Clamp impossible values (a timestamp in the future beyond a small tolerance means data corruption: log and reset safely).

## 10. Error handling and logging

- `LogService` wrapper with levels (info/warn/error) and tags. All economy changes log `[Currency] userId +/-amount type reason`.
- Wrap service `Init` and `Start` in `pcall`. Print module name on failure.
- Never `error()` inside gameplay handlers; return a result table `{ok=false, reason="..."}`.

## 11. Testing hooks

- `DevService` (Studio only) provides commands to set coins, advance crop time, spawn items, trigger events. Used by humans and agent playtests.
- Services expose pure functions where possible (for example, growth stage from timestamps) so they can be tested with `execute_luau`.
