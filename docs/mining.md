# System: Hillside Mining (Countryside Island)

## 1. Concept

Minecraft-like digging on the hillside: swing a pickaxe at blocks, collect ore and treasure, and watch holes refill at random times. Mined stone, iron, gold and gems are required for castle pieces and tool upgrades.

## 2. Approach: block grid, not terrain deformation

Use a **grid of cells** per `MineZone` instead of modifying Roblox Terrain. It is predictable, cheap and easy to validate.

- Each `MineZone` (tagged volume, attributes `Layer`, `SizeX`, `SizeY`, `SizeZ`, `CellSize`) is divided into **chunks** (for example 8×8×8 cells).
- The server stores for each zone: a **seed**, a set of **mined cells** `{cellIndex → RespawnAt}` (sparse). Unmined cells are derived from the seed and depth (ore type per cell is deterministic from `seed + cellIndex`).
- Clients render only nearby chunks (parts or a MeshPart/greedy mesh approach; start simple with Parts, optimize later).
- **Shared per server**: first to break a cell gets the loot. Cells have hardness so players need time.

## 3. Layers and ore (`Config/Ores.luau`)

Depth decides block type probabilities: Surface (dirt, clay) → Stone/Coal → Iron → Gold → Crystal (gems) → Rare (diamond vein, extremely low chance, daily cap). Each ore has `Hardness`, `Drops`, `Xp`, `SellValue`.

## 4. Hit flow (server validated)

1. Client sends `RequestMine(zoneId, cellIndex)` (tap/click target).
2. Server checks: player in zone bounds, within reach (default 12 studs), cell exists and is not mined, **pickaxe tier ≥ block hardness requirement**, swing cooldown (from tool tier), inventory capacity.
3. **Damage model:** each cell tracks hits needed = `ceil(Hardness / ToolPower)`. Server keeps short-lived hit counters per player/cell (expire after a few seconds).
4. On break: mark cell mined with `RespawnAt`, roll loot (server RNG), add to inventory, grant XP, broadcast "cell removed" to nearby clients.
5. Never accept client-sent loot, positions or counts.

## 5. Random hole refill

- On break: `RespawnAt = now + random(Min, Max)` by hardness (example: 3–10 minutes for stone, 10–30 for gold).
- A **sweep every 30 seconds** restores all cells with `RespawnAt <= now` in batches, and tells clients of affected chunks only.
- Never restore a cell onto a player: if a player stands inside the cell's volume, delay that cell by a few seconds.
- Cap total mined cells per zone to bound memory.

## 6. Treasure and events

- **Treasure chests** spawn at random cells at random intervals (server timers or timestamp-based schedule), limited count per zone. Positions are server-known; clients get a hint only when near (sparkle/compass).
- Claim: `RequestOpenChest(id)` validated by distance, existence, single claim.
- **Daily Diamond cap:** at most 3 Diamonds/day from mining and chests combined (`Mining.DailyDiamondsFound`, reset at `DailyResetAt`).
- Optional events: "Gem rush" (higher gem odds for 10 minutes).

## 7. Safety and quality

- No fall damage or death for now (cozy). Falling out of the map teleports back to the entrance.
- Prevent trapping: cave entrance always has an exit path; add a "Return to surface" button with cooldown.
- Light/atmosphere is a human task (fog, lamps).

## 8. Backpack

Ore capacity limit (`Inventory.Capacity.Ore`). When full, show a "Backpack full" UI. Upgrade with Coins/Diamonds (monetization doc).

## 9. UI and controls

- Mouse: click/hold to mine. Touch: large "Mine" button with auto-target of nearest cell in front.
- Hit crack visuals, break particles and sounds are client-only polish (humans add assets).

## 10. Acceptance

- Out-of-range, already-mined, too-hard and too-fast hits are rejected.
- Mined cells refill at random times within the configured range, including after server runs for hours.
- Diamond cap enforced across restarts.
- With several players mining, the server stays within the performance budget in `03-ARCHITECTURE.md`.
