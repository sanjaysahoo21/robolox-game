# System: Town Island — Jobs and NPC Customers (LATER, Phase 9)

Do not build until the task says so. Designed now so earlier systems do not block it.

## 1. Concept

Players work as employees in five businesses, serving NPC customers one by one, earning Coins and tips. Customers keep arriving over time up to a cap, so players come back to clear the queue.

## 2. Businesses

| Business | Mini-game | Farm connection |
|---|---|---|
| Pizza Restaurant | Choose dough, sauce, toppings, bake timing | Tomatoes, wheat, cheese from farm goods |
| Barber | Pick style and tool, follow a guide | — (cosmetic items) |
| Café | Order matching: drink + pastry | Wheat, fruit |
| Supermarket | Scan/bag items quickly | Sells farm goods to NPCs |
| Mechanic | Pick tool for each fault | Uses iron/ore |

Farm Mill and Fish Market replace the Trading Post (same sell interface, better prices for matching stock).

## 3. Lazy NPC queue (no simulation while away)

Each business per player stores `LastServedAt`, `Waiting` and `Cap`. Customers are **computed**, not simulated:

```
elapsed = now - QueueUpdatedAt
spawned = floor(elapsed / SpawnInterval)
Waiting = min(Cap, Waiting + spawned)
QueueUpdatedAt = now (adjusted for the remainder)
```

- Starter: `SpawnInterval = 60 s`, `Cap = 50`.
- When the player is inside a business, the server spawns visible NPCs from the `Waiting` count up to a **visible limit** (for example 6 at once) for performance; the rest are shown as a queue number.
- Cap and interval are upgradable (Coins/Diamonds, convenience only).

## 4. Serving

- `RequestServe(businessId, npcId)` validated: player is employee on shift in that building, NPC is next in queue, mini-game token valid, minimum duration elapsed.
- Pay = base × quality × ingredient bonus (own farm goods) + tip. All numbers in config.
- Job XP and ranks unlock better payouts and decorations.

## 5. Rules

- Never run per-NPC server loops. Use a few Humanoid-lite NPC models, pooled and reused.
- NPCs belong to the player instance (spawn visibly for that player; others can see them but cannot serve).
- Players can walk between businesses freely; leaving does not punish them.

## 6. Acceptance

- Queue size after being away equals formula, capped.
- Mini-game results cannot be faked by the client.
- Visible NPC count stays within the budget.
