# PHASE 1 — Foundation

**Goal:** A clean, working project skeleton where a player joins, gets saved data, has Coins and Diamonds that are managed safely by the server, and sees them on screen. Nothing else.

**Out of scope (do NOT build):** farming, tractor, jobs, NPCs, mining, fishing, castle, world map, shop, monetization, real art. Later phases handle these.

**Human-only steps already done before the agent starts** (see the human guide): tools installed, repo created, Rojo syncing, Studio MCP connected, place published with API access enabled, `ProfileStore.luau` placed in `src/shared/Packages/`.

---

## Project file: `default.project.json`

Make sure the Rojo project maps the folders below (adjust the `rojo init` output if needed):

```json
{
  "name": "KingdomGame",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "$className": "ReplicatedStorage",
      "Shared": { "$path": "src/shared" }
    },
    "ServerScriptService": {
      "$className": "ServerScriptService",
      "Server": { "$path": "src/server" }
    },
    "StarterPlayer": {
      "$className": "StarterPlayer",
      "StarterPlayerScripts": {
        "$className": "StarterPlayerScripts",
        "Client": { "$path": "src/client" }
      }
    }
  }
}
```

---

## Tasks

### P1-01 — Project structure and bootstraps
**Build**
- Create the folders from `AGENTS.md` section 4 (empty folders get a `.gitkeep`).
- `src/server/init.server.luau`: requires every module in `Services/` (alphabetical is fine, but allow an explicit order list), calls `Init()` on all, then `Start()` on all. Wrap each call in `pcall` and print a clear error with the module name. One failing service must not hide the error of another.
- `src/client/init.client.luau`: same pattern for `Controllers/`.

**Acceptance**
- Playtest prints a clear startup line from server and client listing loaded modules.
- A deliberately broken test service shows its name in the error (remove the test service afterwards).

---

### P1-02 — Shared config and types
**Build**
- `src/shared/Config/Economy.luau` returning a table with:
  - `StartingCoins = 100`
  - `StartingDiamonds = 10`
  - `MaxCoins = 1_000_000_000_000`
  - `MaxDiamonds = 1_000_000`
- `src/shared/Types.luau` exporting the `PlayerData` type and a `DataTemplate` (see P1-03).

**Acceptance**
- Both files type-check under `--!strict`.
- No magic numbers for currency anywhere else in the code.

---

### P1-03 — DataService (saving)
**Build** `src/server/Services/DataService.luau` using the vendored `ProfileStore`. Read the header comments of `ProfileStore.luau` for the exact API. Do not guess method names.

Data template (version 1):
```lua
{
  Version = 1,
  Coins = Economy.StartingCoins,
  Diamonds = Economy.StartingDiamonds,
  CreatedAt = 0,  -- set to os.time() on first load
  LastLogin = 0,  -- updated every load
}
```

Behaviour:
- On `PlayerAdded`: start a session for key `"Player_" .. UserId`. If it fails or the session is claimed elsewhere, kick the player with a short message. Do not continue with empty data.
- On success: reconcile missing fields from the template, set `CreatedAt` if 0, set `LastLogin`, store the profile in a private table keyed by player.
- If the player left while loading, end the session immediately.
- On `PlayerRemoving`: end the session and clear the table entry.
- Public API: `DataService:GetData(player): PlayerData?`, `DataService:WaitForData(player): PlayerData?` (yields, with a timeout), `DataService:IsLoaded(player): boolean`.
- Also fire a server-side signal (BindableEvent or simple callback list) `DataLoaded(player)` so other services can react.
- If Studio API access is disabled, print a loud warning and use an in-memory fallback **only in Studio**. Never in a live server.

**Acceptance**
- Join → data loads, `LastLogin` updates.
- Leave and rejoin → values persist (see test T3).
- Two quick rejoins do not produce errors or duplicated sessions.
- No data table is exposed to clients.

---

### P1-04 — CurrencyService
**Build** `src/server/Services/CurrencyService.luau`.

API (server only):
- `GetCoins(player)`, `GetDiamonds(player)`
- `AddCoins(player, amount, reason)`, `AddDiamonds(player, amount, reason)`
- `TrySpendCoins(player, amount, reason): boolean`, `TrySpendDiamonds(player, amount, reason): boolean`

Rules:
- Amounts must be integers, `> 0`. Reject anything else with a warning (never throw into gameplay code).
- Clamp to `MaxCoins` / `MaxDiamonds`.
- Spending fails (returns `false`) if the player lacks funds or data is not loaded. Never go negative.
- `reason` is a short string used in a debug log line. Format: `[Currency] <UserId> +100 Coins (reason)`.
- After any change, set Player **attributes** `Coins` and `Diamonds` so they replicate to the client automatically. Set both once when data loads.
- Fire a server signal `CurrencyChanged(player, currencyName, newValue)` for later systems.

**Acceptance**
- Adding, spending, overspending and invalid amounts all behave as described (test T4).
- Client can read the attributes but cannot change real values by editing them locally (server remains the source of truth, the saved data is only changed by the server).

---

### P1-05 — Net module (remote helper)
**Build** `src/shared/Net.luau` plus a small server-side helper in `src/server/`:
- Creates and finds `RemoteEvent` / `RemoteFunction` objects in a folder `ReplicatedStorage.Remotes`.
- Server helper `Net.OnServerEvent(name, handler, options)` with:
  - per-player rate limit (default 10 calls per second)
  - argument validator function support
  - `pcall` around handlers, with a warning that includes the remote name and the player
- No gameplay remotes are required in this phase. Add one harmless test remote `Ping` that the client calls once at startup, to prove the pipe works end to end. Remove or keep it hidden behind a Studio-only check afterwards.

**Acceptance**
- Spamming `Ping` faster than the limit logs a warning and ignores extra calls.
- A handler that errors does not crash the server script.

---

### P1-06 — HUD (Coins and Diamonds)
**Build** `src/client/Controllers/HudController.luau`.
- Creates a `ScreenGui` in code with two labels (Coins, Diamonds), top corner, readable on a phone and a desktop (use scale and size constraints, not fixed pixels only).
- Reads the Player attributes and updates on `GetAttributeChangedSignal`.
- Formats numbers: `1,250` or `1.2K` / `3.4M` style (put the formatter in `src/shared/` so other UI can reuse it).
- Simple placeholder style. Real art comes later.
- Does not break if attributes are not set yet (shows `0`).

**Acceptance**
- Values appear after join and update live when the server changes them.
- Looks usable in Studio's device emulator (phone and tablet).

---

### P1-07 — DevTools (Studio only)
**Build** `src/server/Services/DevService.luau`.
- Active only when `RunService:IsStudio()` is true. In a live server it does nothing at all.
- Chat commands for the testing player: `/coins <n>`, `/diamonds <n>`, `/spend <n>`, `/reset` (resets own data to the template).
- Use `TextChatService` commands, or if the experience uses legacy chat, handle it appropriately. Check which chat system the place uses.
- All commands go through `CurrencyService` / `DataService`, never write data directly.

**Acceptance**
- Commands work in Studio playtest and are completely inactive in a published server.

---

## Phase 1 test checklist (human runs this)

| # | Test | Expected |
|---|---|---|
| T1 | Press Play in Studio | Server and client startup lines print, no red errors |
| T2 | Look at the screen | Coins `100`, Diamonds `0` visible |
| T3 | `/coins 500`, stop the playtest, start again | Coins show `600` after rejoining |
| T4 | `/spend 100000` | Rejected, coins unchanged, warning in output |
| T5 | `/diamonds 5` | Diamonds show `5` |
| T6 | `/reset` | Back to starting values |
| T7 | Use Studio's emulator for a phone | HUD readable, not off-screen |
| T8 | Leave and rejoin quickly three times | No errors, no lost data |
| T9 | Friend clones the repo, runs Rojo, presses Play | Same result on their machine |

## Definition of done for Phase 1

- All tasks P1-01 to P1-07 ticked in `docs/PROGRESS.md`.
- All tests T1–T9 pass.
- Work committed and tagged `phase-1-complete`.
