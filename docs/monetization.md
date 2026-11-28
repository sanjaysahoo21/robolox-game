# System: Monetization (Diamonds, Passes, Products)

## 1. Principles

- Players pay with **Robux**. The game sells **Diamonds** (Developer Products) and permanent perks (Game Passes).
- **Diamonds buy time, convenience and style, never competitive power.** The town score cannot be bought (see `world-map.md`).
- Free players can reach everything. Paying only speeds up or beautifies.
- No paywall or purchase pop-up during the first 10 minutes. No fake countdowns, guilt text or pressure tactics.
- **No real-money cash-out** of Diamonds or any in-game item. Developers receive money only through Roblox's own payout program (humans handle eligibility and settings in the Roblox dashboard; check the current rules there).
- If any paid item is randomized, odds must be shown to players, and Roblox's current policies must be checked before shipping. Default: **no random paid items**.

## 2. Products (placeholders; humans decide IDs and prices)

`src/shared/Config/Products.luau` contains placeholders only:

```lua
return {
  DiamondPacks = {
    { Id = 0, Diamonds = 50 },   -- fill Id and amounts after creating in the dashboard
    { Id = 0, Diamonds = 150 },
    { Id = 0, Diamonds = 400 },
    { Id = 0, Diamonds = 1000 },
  },
  Passes = {
    AutoHarvest = { Id = 0 },    -- convenience: auto-harvest helper
    BigBackpack = { Id = 0 },    -- permanent capacity boost
    StylePack   = { Id = 0 },    -- cosmetic castle styles
    VIP         = { Id = 0 },    -- cosmetics, chat tag, small daily Diamonds
  },
}
```

## 3. Diamond sinks (in game)

| Sink | Notes |
|---|---|
| Finish crop growth | Cost `ceil(minutesLeft/30)`, min 1 |
| Extra plots | Alternative to Coins |
| Backpack tiers | Capacity |
| Castle styles and cosmetic pieces | Same beauty points as free variants |
| Banners, boat skins, tractor skins | Cosmetic |
| Skip refill wait on mine cells (optional) | Convenience |

Avoid: selling extra Coins at bad value as the main product, items that raise town score directly, anything that blocks progress unless paid.

## 4. Passes: what they must not do

- No pass doubles score or likes.
- Auto-harvest, auto-fish and similar helpers are **slower** than active play and never give better odds or yields.
- Passes persist: check ownership with `MarketplaceService:UserOwnsGamePassAsync` on join and cache; also handle `PromptGamePassPurchaseFinished` to grant immediately.

## 5. Purchase processing (critical, server)

`ShopService` sets `MarketplaceService.ProcessReceipt`:
1. Find the player. If not present, return `NotProcessedYet`.
2. Check `profile.Purchases.Receipts[receiptId]`. If already granted, return `PurchaseGranted` (idempotent).
3. Grant (Diamonds, items), write the receipt ID, **save the profile**, then return `PurchaseGranted`. If saving fails, return `NotProcessedYet`.
4. Log: `[Purchase] userId productId receiptId result`.
5. Prune old receipt IDs after a long period (keep recent, for example 1,000).

No remote may ever grant Diamonds or products. Clients only call `PromptProductPurchase` through a validated request for a known product ID.

## 6. UI

- Shop tabs: Diamonds, Boosts/Convenience, Cosmetics, Passes.
- Clear Robux price and exactly what the player gets. "Not enough Diamonds" opens the Diamond packs.
- Show the Diamond price in context (for example "Finish now: 3 Diamonds") with a confirm step.
- Parent-friendly: spending is always an explicit tap with confirmation.

## 7. Analytics

Log (without personal data): shop opened, item viewed, purchase started/completed/cancelled, Diamond balance at purchase, first purchase time. Use to tune, never to pressure.

## 8. Acceptance

- Duplicate receipts grant once; crash during processing never loses or duplicates a grant.
- Passes apply on join and immediately after purchase.
- Diamonds can only change through `CurrencyService` with a logged reason.
- Nothing in the first 10 minutes shows a purchase prompt.
