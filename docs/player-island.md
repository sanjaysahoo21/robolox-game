# System: Player Island and Castle Building

## 1. Concept

Each player owns an island with a **ruined castle foundation**. They restore it in stages and build a town around it using a **modular kit** on a grid. Their castle is what other players see on the World Map.

## 2. World requirements (human)

- N identical `IslandSlot` islands, each with a `CastleFoundation` model and a flat build area.
- Attributes on the slot: `GridCellSize` (default 4 studs), `GridWidth`, `GridDepth`, `Origin` (a `GridOrigin` part).
- Castle kit models, each with attributes `PieceId`, `Footprint` (like "2x2"), pivot at the footprint corner.
- A `TravelAnchor` and `Dock` on the island.

## 3. Placement rules (server)

`RequestPlace(pieceId, gridX, gridZ, rotation, variant)`:
1. Profile loaded, player owns this island slot.
2. Piece exists in config, player level ≥ unlock level, variant owned (if premium).
3. Footprint (rotated) lies inside the grid bounds and does not overlap occupied cells (server keeps an occupancy grid).
4. Piece count caps: total ≤ 300 initially; per-type caps for large pieces (for example 1 main gate).
5. Costs available (Coins + Materials). Deduct atomically with placing.
6. Rate limit (for example 5/s) and layout-size check.
`RequestRemove(index)` refunds a fraction (default 50% of Coins, 0% of Materials, tunable). `RequestMove` is remove + place with no refund loss.

Layout is saved in `Town_<UserId>` as the compact array in `04-DATA-MODEL.md`, saved on change (debounced 10 s) and on leave.

## 4. Castle stages

| Stage | Requirement (starter) |
|---|---|
| 0 Ruin | Start |
| 1 Outpost | 20 stone + 500 Coins + level 6 |
| 2 Keep | 100 stone + 20 iron + 3,000 Coins + level 10 |
| 3 Fortress | 300 stone + 80 iron + 20 gold + 15,000 Coins + level 15 |
| 4 Royal Castle | Gems + gold + large Coins + level 20 |

Each stage swaps the central castle model and unlocks piece categories. Styles (Stone, Timber, Sunrise) change visuals only; free style available, others via Diamonds.

## 5. Client placement UX

- **Edit mode**: top-down-ish camera, grid overlay, ghost piece (green = valid, red = invalid), rotate button, confirm/cancel.
- Valid/invalid preview is computed on the client for feedback, but the **server revalidates everything**.
- Mobile: drag the ghost with one finger, buttons for rotate/confirm; pinch to zoom.
- Inventory drawer with categories and costs; show missing materials clearly.

## 6. Town score

See `world-map.md`. Computed server-side from the layout and caps; recomputed on layout change (throttled).

## 7. Visibility to others

- On the same server, other players see your island as it is (read-only; no interaction).
- Offline or other-server visitors get a client-built copy from compact data (see `world-map.md`).

## 8. Performance

- Pieces are single models with low part counts; prefer MeshParts and no scripts inside pieces.
- Cap decoration density; large repeated items (fence segments) use few parts.
- Spawn pieces in batches at load to avoid hitches.

## 9. Acceptance

- Illegal placements (out of bounds, overlap, not owned, locked, not enough resources, exceeding caps) are rejected.
- Layout persists exactly after rejoin.
- Costs deducted exactly once; removing refunds per rule.
- Works with touch.
