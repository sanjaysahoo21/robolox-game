# 01 — Game Design

## 1. Pitch

Farm, fish and mine on the countryside island. Spend what you earn to restore a ruined castle on your own island, then compete with other players' castles on the world map. Short sessions, daily return, cozy tone.

**Genre:** Simulation / tycoon hybrid (farming sim + gathering sim + city builder) with competitive progression.

**Differentiators (keep these in every decision):**
1. **Connected economy.** Crops/fish feed (later) town jobs; mined stone, ore and gems are castle building materials, so gold alone cannot build a castle.
2. **A story goal.** A ruined castle foundation waits on your island; restoring it is the main goal.
3. **Kit-based castle building** (modular grid pieces), not freeform.
4. **Fair competition:** leagues, monthly seasons, weekly themed showcases, a town score that money alone cannot buy.
5. **Cooperative, not stealing:** friends can help each other.
6. **Real farming automation:** manual tractor → automatic harvesters and sprinklers.
7. **Fair monetization:** Diamonds sell time, convenience and style, not competitive power.
8. **Staged onboarding:** one loop at a time.

## 2. World

All islands are connected by **docks and boats** (short fade/transition between island anchors in the same place; see `03-ARCHITECTURE.md`).

| Island | Purpose |
|---|---|
| Countryside Island | Farm plots, tractor, borewell, **Hillside** (mining/treasure), **Fishing Yard**, Trading Post (buys crops, fish, ore) |
| Player Island | Each player's own castle and town |
| Town Island (later) | 5 jobs, NPC customers; turns the Trading Post into Farm Mill and Fish Market |

## 3. Player journey

| Stage | Goal | Unlocks |
|---|---|---|
| **First 10 minutes** | Tutorial: till, plant, water, short-timer crop, harvest, sell, first coins | Farm loop only |
| **First hour** | Buy more plots and seeds, try fishing, buy a better tool | Fishing Yard |
| **Day 1** | First castle piece placed | Player Island, travel by boat |
| **Day 2–3** | Tractor, hillside mining, collect stone | Tractor, Hillside |
| **Week 1** | First castle stage restored, first league placement | World Map |
| **Week 2+** | Automation tiers, castle styles, seasons, showcases | Automation, events |
| **Later update** | Jobs, NPC customers, supply chain | Town Island |

Zones unlock one at a time so new players are never overwhelmed.

## 4. Core systems (details in `docs/systems/`)

| System | Summary | Spec |
|---|---|---|
| Farming | Private plots, tractor + implements, borewell water, 24h max growth | `systems/farming.md` |
| Fishing | Cast, bite, reel mini-game, collection log | `systems/fishing.md` |
| Mining | Block grid on the hillside, random regrowth, treasure | `systems/mining.md` |
| Player Island | Castle ruin, modular kit, placement, saving | `systems/player-island.md` |
| World Map | Top 10, leagues, visit towns, likes | `systems/world-map.md` |
| Travel | Docks and boats between islands | `03-ARCHITECTURE.md` |
| Monetization | Diamonds, passes, products | `systems/monetization.md` |
| Town Island (later) | Jobs, NPC queues | `systems/town-jobs.md` |
| Retention and social | Daily rewards, quests, seasons, co-op | `08-RETENTION-AND-SOCIAL.md` |

## 5. Progression and levels

- **Player level** from XP (earned by farming, fishing, mining, placing castle pieces). Level gates plots, tools and castle pieces.
- **Tool tiers** (tractor, rod, pickaxe): Wood → Iron → Steel → Gold (names can change). Higher tiers need materials from other activities, so players cross activities.
- **Backpack capacity** per activity; Trading Post trips are part of the loop.

## 6. Town score (castle ranking)

`TownScore = Σ beauty points of placed pieces (fixed per piece) + set bonuses + castle stage bonus + capped likes + capped activity`

- Beauty points are **fixed per piece**, not tied to price. Premium cosmetic variants have the same points as their free counterpart.
- Likes: 1 per visitor per day per town, capped.
- Money spent never converts directly into score.
- Detailed formula and caps: `systems/world-map.md`.

## 7. UX principles

- Mobile first. One thumb should reach every main action.
- Maximum 2 taps to reach any frequent action.
- Show timers as "ready in 2h 10m" and always show what to do next (soft quest arrow).
- Never block a new player with a paywall or a pop-up in the first 10 minutes.
- Short sessions are rewarded: something useful is always ready when the player returns.

## 8. Tone and style

Cozy, bright, friendly, low-poly. No violence. Suitable for all ages. Text is short and simple (many players are young and non-native English speakers).

## 9. Out of scope (for now)

Player-to-player trading, stealing from others, combat, guilds (maybe later), freeform building, real-money cash-out of any in-game currency (not allowed).
