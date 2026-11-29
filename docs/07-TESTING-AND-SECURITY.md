# 07 — Testing and Security

## 1. Testing layers

| Layer | Who | How |
|---|---|---|
| Pure-function checks | AI | Scripts run with MCP `execute_luau` (growth stage, loot weights, score formula, queue formula, migrations) |
| Playtest smoke | AI | Playtest via MCP, read output, no errors/warnings |
| Manual feature tests | Humans | Checklists below, per phase |
| Multi-player tests | Humans | Studio "Local Server" with 2–4 players |
| Mobile tests | Humans | Device emulator + a real phone |
| Exploit tests | BOTH | Attempt to break rules (section 4) |

Add a `docs/TEST-LOG.md` entry per phase: date, tester, device, result, issues.

## 2. Manual test checklists

### Always (every phase)
- [ ] No red errors/warnings on join, play, leave.
- [ ] Rejoin 3 times quickly: data intact, no duplicate sessions.
- [ ] Works with mouse+keyboard and touch (emulator).
- [ ] Two players: nothing leaks between their data.

### Farming
- [ ] Each state transition works only in order.
- [ ] Wait for a short crop, leave the game, rejoin: crop progressed.
- [ ] Other player cannot touch my plots.
- [ ] Inventory full is handled with a clear message.

### Tractor
- [ ] Only owner can drive; no flinging/stuck bugs on mobile.
- [ ] Implements affect only tiles in my slot.

### Fishing
- [ ] Catch before the timer or duplicate Catch requests are rejected.
- [ ] Rarity distribution looks right after many casts.

### Mining
- [ ] Out-of-range or already-mined hits fail.
- [ ] Holes refill at random times; nobody gets trapped.
- [ ] Daily Diamond cap holds after rejoin.

### Castle
- [ ] Overlap, out-of-bounds, locked pieces, over-cap all rejected.
- [ ] Layout identical after rejoin; costs charged once.

### Map and visit
- [ ] Top 10 loads, ranks update after refresh interval.
- [ ] Visiting shows exact layout and cannot change anything.
- [ ] Like once per day per town.

### Shop
- [ ] Purchase grants once; cancel grants nothing; rejoin keeps pass.
- [ ] Diamond-only items refuse when not enough Diamonds.

## 3. Security principles

1. **Server owns state.** No client value is trusted: not amounts, positions, success flags, timestamps or item IDs.
2. **Validate every remote**: types, ranges, existence, ownership, distance, state, cooldown, rate limit.
3. **Idempotency** for anything that grants value (harvest, claim, purchase, quest, daily).
4. **No remotes that set currency, inventory or progress.** Only requests for actions.
5. **Atomic spend-and-grant**: deduct and apply in one server function; if saving fails, roll back in memory.
6. **Least data to clients**: visitors get only the compact layout and public stats.
7. **Session locking** (ProfileStore) so a player cannot be in two servers at once; handle `BindToClose` saves.
8. **Anti-AFK abuse**: automation helpers are slower than active play; no stacking offline rewards beyond defined caps.
9. **Logs** for every economy change and every rejected suspicious request (rate-limited so logs do not flood).
10. **Text filtering** for any player-typed text shown to others.
11. **Free-model hygiene**: scan models for scripts, `require` of asset IDs, `getfenv`, `loadstring`, and unknown `HttpService` use.

## 4. Exploit test list (humans try, agent patches)

| Attempt | Expected |
|---|---|
| Fire plant/harvest remotes on another player's plot | Rejected |
| Fire remotes from far away | Rejected by range check |
| Spam any remote 100×/s | Rate-limited, no error flood |
| Send negative/huge/NaN/string amounts | Rejected |
| Catch before timer / duplicate Catch request | Rejected |
| Mine an already mined cell / out-of-range cell | Rejected |
| Place overlapping or out-of-bounds pieces | Rejected |
| Fake purchase receipt / replay purchase | No grant |
| Set Player attributes locally to fake Coins | No effect on saved data or spending |
| Teleport to another island without a dock | Server snaps back (optional rule) |
| Edit the visit data client-side | No effect for anyone else |
| Leave mid-transaction | No duplication, no loss |
| Join twice from two devices | Second session blocked/handled |

## 5. Performance testing

- Watch `Microprofiler`, server `Heartbeat` time and network usage with 12 bots/players.
- Check budgets in `03-ARCHITECTURE.md`.
- Test low-end mobile: memory and frame rate in busy areas (farm full of crops, mine, full castle).
- Check DataStore budgets (leaderboard refresh, saves) with simulated load.

## 6. Data safety tests

- Load old profile versions through migrations (sample files saved in `tests/data/`).
- Corrupt data cases: missing fields, wrong types, timestamps in the future → logged and repaired.
- Backups: before any migration release, humans record the plan to roll back (disable new code, restore previous place version in the Roblox dashboard).
