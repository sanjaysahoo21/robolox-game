# Phase 3 — Trading Post and Crop Storage

## Scope decision

This implementation includes crop selling and a persisted crop-capacity upgrade at the Trading Post.

The Studio place already contains a tagged Trading Post sell counter. The server also creates the counter prompt at runtime if one is missing.

## Deliverables

| ID | Task | Acceptance |
|---|---|---|
| P3-01 | Add server-validated crop sales at the Trading Post | Server checks proximity, calculates prices from `Config/Crops.luau`, removes sold items once, and awards Coins without exceeding the currency cap |
| P3-02 | Add a persisted crop-storage upgrade at the Trading Post | Three upgrade tiers add 30 crop slots each; costs are 250, 500, and 1,000 Coins; inventory capacity syncs and survives rejoin |
| P3-03 | Add a simple, icon-first Trading Post UI | Crop icons show the harvest; one primary action sells all crops, with storage upgrade kept secondary |

Upgrade values are starter economy settings in `Config/TradingPost.luau`; the base crop capacity remains configured in `Config/Inventory.luau`.

## Human playtest checklist

- [ ] Open the Trading Post prompt and verify the icon-led crop display and single sell action are clear.
- [ ] Tap sell once; verify all harvested crops are removed and Coins update once.
- [ ] Attempt sales away from the counter; verify the server rejects them without changing inventory or currency.
- [ ] Buy each storage tier; verify capacity increases by 30 slots, costs scale as configured, and the tier/capacity persist after rejoining.
- [ ] Fill crop storage and harvest again; verify the harvest warning directs the player to the Trading Post.
- [ ] Check the Trading Post UI and prompt on a phone-sized screen.

Passing these checks completes the Phase 3 slice.
