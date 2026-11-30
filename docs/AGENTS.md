# AGENTS.md — Rules for the AI agent

Read this file at the start of EVERY session. Then read `docs/PROGRESS.md` and the task you were given in `docs/05-ROADMAP.md` (and the system file it links to). Read other docs only when the task needs them, to save tokens.

## 1. Project in short

**Kingdom** (working title): Roblox game in **Luau**.
- **Countryside Island:** per-player farm progress across the farm slots, borewells, hillside mining, fishing yard, Trading Post.
- **Player Island:** each player restores a castle ruin and builds a town from a modular kit.
- **World Map:** castles, leagues, Top 10, visit towns.
- **Town Island** (jobs, NPC customers): designed, built LATER. Do not build it unless the task says so.
- Currencies: **Coins** (earned) and **Diamonds** (premium, bought with Robux, slowly earned). Diamonds buy time, convenience and cosmetics, never competitive power.

Only the task you are given is in scope.

## 2. Stack

Roblox Studio + built-in Studio MCP (inspect the game, run Luau, playtest) · **Rojo** (files in `src/` sync into Studio) · **ProfileStore** (vendored, saving) · Git/GitHub · two human developers.

## 3. Golden rules (never break)

1. **Server is authoritative.** Coins, Diamonds, inventory, crops, fish, ore, ownership, placement and rewards change only on the server. Clients request and display.
2. **Never trust the client.** Every remote validates: player and data loaded, argument types and ranges, relevant ownership or profile scope, distance/range, cooldown or rate limit, and that the action is currently allowed by the state machine.
3. **Timestamps, not timers**, for crops, regrowth, spawns and refills. Use `os.time()` (UTC seconds). Progress continues offline.
4. **No invented APIs.** If unsure of a Roblox or ProfileStore API, read the docs or module header. Do not guess names.
5. **No free Toolbox scripts.** Remove scripts from any imported model.
6. **Small modules, one job each.** No god scripts, no globals.
7. `--!strict` at the top of every Luau file; annotate public functions.
8. **Do not touch what the task doesn't need.** No unrelated renames or reformatting.
9. **Balance numbers live in `src/shared/Config/`.** Never hardcode prices, times or rates elsewhere. Do not change numbers on your own; propose changes in your report.
10. **Do not add dependencies** without asking.
11. **World objects are found by CollectionService tags and attributes** defined in `docs/06-WORLD-CONTRACT-AND-ASSETS.md`. Never rely on object names or hierarchy positions. If a required tagged object is missing, log one clear warning naming the tag and carry on.
12. **Data changes need a migration.** Never rename or remove a saved field without a version bump and migration (`docs/04-DATA-MODEL.md`).
13. **Purchases:** only through `MarketplaceService` with an idempotent receipt handler. Never add a remote that grants Diamonds or products.
14. **Performance:** no per-frame work that can be event-driven; batch DataStore calls; respect the budgets in `docs/03-ARCHITECTURE.md`.

## 4. Folder layout

```
KingdomGame/
├─ AGENTS.md  README.md  default.project.json
├─ docs/ ...
└─ src/
   ├─ server/
   │  ├─ init.server.luau            bootstrap
   │  └─ Services/                   DataService, CurrencyService, FarmService, ...
   ├─ client/
   │  ├─ init.client.luau            bootstrap
   │  └─ Controllers/                HudController, FarmController, ...
   └─ shared/
      ├─ Config/                     Economy.luau, Crops.luau, Fish.luau, Ores.luau, CastlePieces.luau ...
      ├─ Packages/                   ProfileStore.luau (vendored, never edit)
      ├─ Types.luau  Net.luau  Tags.luau  Format.luau
```

Rojo maps: `src/shared` → `ReplicatedStorage.Shared`, `src/server` → `ServerScriptService.Server`, `src/client` → `StarterPlayer.StarterPlayerScripts.Client`.

## 5. Conventions

- Modules `PascalCase.luau`. Server modules end in `Service`; client modules in `Controller`.
- Shape: table with `Init()` (setup only) and optional `Start()` (may call other services). Bootstrap runs all `Init`, then all `Start`, each in `pcall` with the module name in errors.
- Remotes are verbs: `RequestPlant`, `RequestCast`. Names live in one list in `Net.luau`.
- Use `task.wait/spawn/delay`, never `wait/spawn/delay`.
- Comments explain *why*. Keep them short.
- Tag names and attribute names come from `Tags.luau`, never string literals scattered in code.

## 6. Session procedure

1. Read this file, `docs/PROGRESS.md`, the task and its linked system doc.
2. Do **only the named task(s)**. If unclear, ask ONE short question instead of guessing.
3. Implement, then verify with the Studio MCP (playtest, read output, fix errors) when possible.
4. If something the task needs is a **HUMAN** item that is not ready (a model, tagged object, product ID), do not fake it silently: build against the contract, add a clearly marked temporary placeholder, and list it in your report under "Needs human".
5. Final report (short): files changed · what you verified · manual test steps for the human · "Needs human" items · doubts.
6. Update `docs/PROGRESS.md`.
7. **Stop.** Do not start the next task.

## 7. Definition of done (every task)

- Playtest runs with no errors or new warnings.
- Acceptance criteria in the roadmap are met.
- Rules 1–3 are satisfied (server authority, validation, timestamps).
- Config values are in `Config/`, data changes are migrated.
- Progress file updated.

## 8. Things the agent must NOT do

- Build, import or "generate" art, maps or 3D models by script as a substitute for human work (small placeholder parts are fine).
- Invent monetization products, prices or Robux amounts. Use placeholders from `Config/Products.luau` which humans fill.
- Auto-publish the game, change place settings, or touch Roblox dashboard data.
- Store secrets, API keys or user data in the repo.
