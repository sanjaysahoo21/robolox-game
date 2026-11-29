# 02 — Economy

All numbers here are **starter values** for `src/shared/Config/`. Humans tune them after playtests. The agent must not change them on its own.

## 1. Currencies

| Currency | Earned by | Spent on | Notes |
|---|---|---|---|
| **Coins** | Selling crops, fish, ore at the Trading Post; quests; daily rewards | Seeds, plots, tools, castle pieces, upgrades, dairy cows | Soft currency. Cap `MaxCoins = 1e12` |
| **Diamonds** | Bought with Robux; rare mining finds; achievements; daily streak | Speed-ups, extra plots, cosmetics, convenience, dairy cows | Premium. Cap `MaxDiamonds = 1e6`. Free income capped at about 3 per day |
| **Materials** | Mining (stone, iron, gold, gems), fishing (shells), farming (straw) | Castle pieces, tool upgrades | Stored in inventory, not sold at full value |
| **XP** | All activities | Player level | Not spendable |

New profiles start with **100 Coins and 10 Diamonds**. Existing saved balances are not changed.

**Never** allow Diamonds to be converted into real money. Developers get real money only through Roblox's own payout program.

## 2. Targets (design goals the numbers must hit)

| Moment | Target |
|---|---|
| First coins earned | < 3 minutes |
| First castle piece | < 15 minutes of play |
| One full session (10–15 min) | Clearly noticeable progress |
| First castle stage restored (free player) | 5–7 days |
| Paying player vs free player | Same final castle possible; paying player is faster and has more cosmetics |

### Phase 2 starter XP

One harvest awards 100 XP, and the next-level threshold is `100 * currentLevel`. These configurable prototype values are approved for the first farm-loop test and should be tuned after playtests.

## 3. Crops (`Config/Crops.luau`)

| Crop | Unlock level | Coin seed cost | Diamond seed cost | Grow time | Sell price | Notes |
|---|---|---|---|---|---|---|
| Radish | 1 | 5 | 1 | 2 min | 9 | Tutorial crop |
| Wheat | 2 | 12 | 2 | 5 min | 25 | Straw drops |
| Carrot | 3 | 30 | 3 | 8 min | 75 | |
| Potato | 5 | 80 | 8 | 12 min | 220 | |
| Tomato | 7 | 200 | 20 | 16 min | 560 | Pizza ingredient later |
| Pumpkin | 10 | 500 | 50 | 22 min | 1,450 | |
| Golden Melon | 14 | 1,500 | 150 | **30 min** | 4,800 | |

Rules: growth starts only when the plot is planted **and** watered. All crop times are 2–30 minutes. Diamond seed prices use `max(1, ceil(CoinSeedCost / 10))`. Yield per plot = 1 to 3 (random weighted by tool tier). Sell price changes ±10% on a slow daily rotation (optional, Phase 8).

## 4. Fish (`Config/Fish.luau`)

| Rarity | Weight | Value | Examples |
|---|---|---|---|
| Common | 60 | 8–20 | Sardine, Carp |
| Uncommon | 25 | 30–70 | Trout, Perch |
| Rare | 10 | 120–300 | Salmon, Koi |
| Epic | 4 | 500–1,200 | Golden Koi |
| Legendary | 1 | 3,000+ | Moon Fish |

Rod tier adjusts weights toward higher rarity. Bait adds a small bonus. The **collection log** tracks each discovered species and grants **25 XP** once for each new species.

## 5. Ores and materials (`Config/Ores.luau`)

| Layer (depth) | Blocks | Drops | Sell value |
|---|---|---|---|
| Surface | Dirt, Clay | Clay, Pebbles | 2–4 |
| Stone | Stone, Coal | Stone, Coal | 5–12 |
| Deep | Iron | Iron Ore | 25 |
| Gold | Gold | Gold Ore | 90 |
| Crystal | Ruby, Sapphire | Gems | 300+ |
| Rare | Diamond vein | **1 Diamond** (very low chance, daily cap) | n/a |

Stone, iron, gold and gems are **required** for castle pieces and tool upgrades, so players keep some instead of selling everything.

## 6. Tools (`Config/Tools.luau`)

| Tool | Tier 1 | Tier 2 | Tier 3 | Tier 4 |
|---|---|---|---|---|
| Pickaxe | Wood (free) | Iron | Steel | Gold |
| Rod | Twig (free) | Bamboo | Carbon | Golden |
| Tractor | Rental (starter) | Own tractor | Auto-seeder | Auto-harvester |

Upgrade costs combine Coins + Materials (for example, Iron Pickaxe = 400 Coins + 20 Iron Ore).

## 7. Plots

- Start with **4 farm plots**. Maximum 24.
- Next plot cost: `cost = 100 * 1.6^(plotsOwned - 4)` rounded. Can also be bought with Diamonds (price per `Config/Products`).

## 8. Castle pieces (`Config/CastlePieces.luau`)

| Category | Examples | Typical cost | Beauty points |
|---|---|---|---|
| Paths and fences | Stone path, wooden fence | 20–80 Coins | 1 |
| Walls | Wall segment, corner | 100 Coins + 5 Stone | 2 |
| Towers | Small tower | 600 Coins + 25 Stone | 8 |
| Gates | Main gate | 1,500 Coins + 40 Stone + 10 Iron | 15 |
| Keep | Castle stages 1–4 | Stage-based (large) | 30–150 |
| Gardens | Flower bed, fountain | 200–800 Coins | 3–10 |
| Banners and flags | Color choice | Coins or Diamonds | 2 |

Cosmetic variants (premium) have the **same beauty points** as the free version.

## 9. Diamond sinks and prices (starter)

| Use | Cost |
|---|---|
| Finish crop growth now | `ceil(minutes_left / 30)` Diamonds, minimum 1 |
| Extra plot | 20 Diamonds (alternative to Coins) |
| Castle style pack | 150 Diamonds |
| Cosmetic piece | 20–100 Diamonds |
| Bigger backpack tier | 60 Diamonds |
| Auto-harvester helper | Game pass (see `monetization.md`) |

Robux-to-Diamond packs are defined by humans in `Config/Products.luau` (placeholders only in code).

Starter packs grant 50, 250, 600, and 1,500 Diamonds. Set each Developer Product ID in `src/shared/Config/Products.luau`; the Robux price is managed in Creator Dashboard and displayed by Roblox's purchase prompt.

### Dairy cows

A purchased cow costs 300 Coins or 5 Diamonds. The shared Dairy Yard has a 20-cow total limit, including its three public cows, leaving up to 17 purchased-cow spaces. The server rejects purchases before charging when the yard is full, regardless of the player's balance. Saved cows spawn when yard capacity is available.

## 10. Anti-inflation rules

- Every Coin faucet has a sink at a comparable level (plots, tools, castle).
- Offline progress is capped (crops simply finish; NPC queue caps later).
- Sell prices can drop for a short time if a player sells very large amounts of the same item (optional, tune later).
- Log total Coins created and removed per day (Phase 10) to watch inflation.
