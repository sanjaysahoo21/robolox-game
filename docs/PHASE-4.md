# PHASE 4 — Fishing Yard

**Goal:** Sit at the dock, automatically catch fish into a tub, collect them into inventory, and sell them at the market.
**Specs:** `docs/fishing.md`, `docs/02-ECONOMY.md` (fish, tools).

## Human prerequisites
- A dock tagged `FishingDock`; nearby water tagged `FishingWater` is optional because the service generates a pond if none exists. A `FishingSpot` is also optional; the server creates one near the water when absent, as well as the seat and tub. The rod, bobber, and ripples are runtime visuals.

## Tasks

### P4-01 — Fish configuration
- `Config/Fish.luau` defines species, catch interval, tub capacity, weights, colors, and sale prices.
- **Accept:** stable IDs and server-side rolls.

### P4-02 — FishingService
- Validate dock seat, rod, nearby water spot, catch timing, tub capacity, and collection range on the server.
- Catches go into a persistent five-fish tub while the player remains seated. A full tub pauses catches until collection.
- **Accept:** no client-controlled catches; a full Fish inventory leaves fish in the tub.

### P4-03 — FishingController
- Show the tub count and next-catch status in a compact panel; provide a touch-friendly **Collect** action.
- **Accept:** tub and inventory counts remain in sync.

### P4-04 — Collection log and rewards
- The Inventory shows a persistent fishing log with discovered and undiscovered species.
- Each newly discovered species grants 25 XP once.
- **Accept:** repeated catches do not grant the discovery reward again.

### P4-05 — Selling fish
- Sell all fish at a tagged `FishMarket`, with the existing Trading Post counter as fallback.
- **Accept:** server validates market range, removes fish once, and pays configured value.

### P4-H1 — Human playtest
- Full loop, persistence, catch pace, and phone UI playtesting is deferred until all planned phases are implemented.
