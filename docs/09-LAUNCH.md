# 09 — Launch

Roblox requirements and tools change. Before launching, humans verify each item against the current Roblox Creator documentation.

## 1. Pre-launch checklist (humans)

**Game page**
- [ ] Name, short description with the hook ("Farm, fish and mine, then restore your own castle kingdom")
- [ ] Icon, thumbnails (3–5), optional trailer
- [ ] Genre set (Simulation; also choose any closer genre Roblox offers)
- [ ] Max players per server (start 12), device support (PC, mobile, tablet; consider console later)
- [ ] Experience questionnaire / maturity labels completed honestly
- [ ] Privacy/terms requirements satisfied per Roblox's current rules

**Monetization**
- [ ] Developer Products and Game Passes created, named clearly, priced, icons added
- [ ] IDs copied to `Config/Products.luau`
- [ ] Purchase flow tested with real test purchases or Roblox's testing options
- [ ] No random paid items (or odds shown and policy checked)
- [ ] Payout program eligibility reviewed in the Roblox dashboard (requirements change; check current rules). Never promise players any real-money cash-out.

**Technical**
- [ ] `Phase 10` security and performance tasks complete
- [ ] StreamingEnabled and budgets verified on a low-end phone
- [ ] DataStore usage within limits at 12+ players
- [ ] Studio-only `DevService` confirmed inactive in a published server
- [ ] A rollback plan (previous published version available)

**Community and safety**
- [ ] Reporting and moderation basics understood; no custom chat
- [ ] Discord or community group created (optional)
- [ ] Credits file complete (`assets/CREDITS.md`)

## 2. Soft launch plan

1. Publish as **private/friends only**. Playtest 1 week with friends, fix top issues.
2. Make public with low promotion. Watch metrics for 1–2 weeks.
3. Fix retention leaks (where players quit), then promote.
4. Release Town Island (Phase 9) as the first major update.

## 3. Metrics (Roblox Analytics + custom events)

| Metric | Why |
|---|---|
| Tutorial completion rate | Is onboarding clear? |
| Session length and day-1/day-7 return | Retention health |
| Funnel: first harvest → first sale → first castle piece | Where do players drop? |
| Time to first purchase, conversion rate | Monetization fairness |
| Average Coins earned/spent per day | Inflation |
| Diamonds earned vs bought | Free vs paid balance |
| Crash/error rate, server memory | Stability |

## 4. Update cadence

- Small update every 1–2 weeks (new crop, fish, pieces, event).
- Big update every 4–8 weeks (new feature or island).
- Season rollover every 4 weeks with a short announcement banner.
- Keep a `CHANGELOG.md` and test every update on a copy of the place first.

## 5. Ongoing human work

Community feedback, bug triage, balance changes, new art/sounds, event design, thumbnail refreshes, policy re-checks, and keeping `docs/` accurate when decisions change.
