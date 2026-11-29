# 00 — Human Guide (setup, roles, workflow, saving agent limit)

For the two human developers. The AI agent does not need to read this file.

## 1. Responsibility matrix

| Area | AI agent | Humans |
|---|---|---|
| Luau code, services, data, validation | ✅ writes | Reviews, runs manual tests |
| Config tables (prices, times, rates) | ✅ creates structure with starter values from `02-ECONOMY.md` | ✅ tunes after playtests |
| UI logic (buttons, updates, formatting) | ✅ | |
| UI look (art, icons, layout polish) | Basic functional UI only | ✅ designs and polishes in Studio |
| World: islands, terrain, water, paths, mountain, lake | ❌ | ✅ builds |
| 3D models (tractor, crops, castle pieces, boats, docks) | ❌ (placeholders only) | ✅ sources/makes, removes scripts |
| Tagging world objects per the contract | ❌ | ✅ (`06-WORLD-CONTRACT-AND-ASSETS.md`) |
| Animations, sounds, music, VFX | Hooks only | ✅ sources and adds |
| Game feel and fun | ❌ | ✅ playtests and decides |
| Security tests (exploit attempts) | ✅ writes checks and test scripts | ✅ tries to break it |
| Roblox dashboard (publish, passes, products, thumbnails, age rating) | ❌ | ✅ |
| Product IDs and Robux prices | ❌ | ✅ creates Developer Products, fills `src/shared/Config/Products.luau`, and sets Robux prices in Creator Dashboard |
| Balance and economy decisions | Proposes in reports | ✅ decides |
| Documentation updates | ✅ `PROGRESS.md`, doc fixes | Reviews |

**Suggested split of the two humans** (adjust to skills):
- **Human A (backend mindset):** repo owner, Rojo, runs agent sessions, reviews code, data and security.
- **Human B:** world builder and UI/art owner, collects assets, playtests feel.
Both can run agent sessions with their own Copilot limit; coordinate in Git so you don't both do the same task.

## 2. One-time setup checklist

1. Install **Roblox Studio**, **VS Code**, **Git**. Sign in to GitHub Copilot with the student account.
2. Create a GitHub repo `KingdomGame` (private). Add both people.
3. Install **Rojo** (follow the current official docs at rojo.space) and the Rojo plugin in Studio.
4. Create a new Baseplate place in Studio. **Publish to Roblox** (needed for DataStore). In Game Settings → Security, enable **Studio Access to API Services**.
5. Enable the Studio MCP server: Studio → Assistant → "…" menu → Manage MCP Servers → enable Studio as MCP server. Connect VS Code/Copilot using the command or JSON that Studio shows. Check the official page *create.roblox.com/docs/studio/mcp* if steps differ.
6. Put these files into the repo: `AGENTS.md`, `README.md`, `docs/`. Also copy `AGENTS.md` to `.github/copilot-instructions.md`.
7. Download **ProfileStore** (single module, check the author's repository for the current version) and save it as `src/shared/Packages/ProfileStore.luau`. Do not edit it.
8. Run `rojo serve`, click Connect in Studio, confirm scripts appear.
9. Commit. Friend clones, runs Rojo, presses Play. Both must see the same result.

## 3. Working on the world with two people

Terrain and the map live in the Studio place, not in code. Recommended for a first project:
- Use **Team Create** for the shared place so both can build the world.
- **Only one person (Human A) runs Rojo into that place.** Scripts are edited only as files in Git, never directly in Studio.
- Human B never edits scripts inside Studio; if something in code needs to change, describe it to Human A or the agent.
- Save reusable models as `.rbxm` files in `assets/` and commit them, so models are not lost if the place breaks.
- Verify this workflow against the Rojo docs for your installed versions.

## 4. Saving agent limit (very important)

1. **One task per session.** Never "build the game".
2. Always start a **new chat** per task. Prompt: `Read AGENTS.md and docs/PROGRESS.md. Do task P2-03 from docs/05-ROADMAP.md. Stop after reporting.`
3. Batch tiny related tasks into one session (example: config file + types).
4. Do not ask the agent to fix things you can see are wrong in 10 seconds (a label position, a color). Fix them yourself in Studio.
5. When something fails, give the agent the **exact output text** and what you did. Not "it doesn't work".
6. Use a lighter model for small edits and a stronger one for architecture tasks (check Copilot's current model costs).
7. **Commit after every green task.** If a task goes bad, `git restore` instead of paying for repairs.
8. Don't paste whole docs into prompts. The agent reads files itself.
9. Check your Copilot usage page weekly. If you are low, switch to human tasks (world building, assets, tuning) until the limit resets.

## 5. Task loop

1. Pick next task in `docs/05-ROADMAP.md` (owner tag `[AI]`).
2. Check that its **human prerequisites** are done (listed per phase).
3. New agent chat with the standard prompt.
4. Read the agent's report. Run its manual test steps in Studio.
5. Pass → commit with message `P2-03 plot state machine`. Fail → send exact output.
6. Update `docs/PROGRESS.md` if the agent didn't.

## 6. Prompt templates

**Standard task**
```
Read AGENTS.md and docs/PROGRESS.md. Do task <ID> from docs/05-ROADMAP.md and the system doc it links.
Stop after your report.
```
**Bug fix**
```
Read AGENTS.md. Bug in <system>: <what I did> → <what happened> → <what I expected>.
Output/error text: <paste>. Fix it with the smallest change. Do not refactor. Report the cause.
```
**Balance tweak (human decides numbers)**
```
Read AGENTS.md. In src/shared/Config/Crops.luau change <value> to <value>. Check nothing else hardcodes it. Report.
```
**Review before merge**
```
Read AGENTS.md rules 1-14. Review the changes in the last commit for violations: server authority, validation,
timestamps, hardcoded numbers, missing migrations. List problems only. Do not edit code.
```

## 7. Human prerequisites rule

Each phase in the roadmap has a **Human prerequisites** list. Do not start the AI tasks of a phase until those are ready. Otherwise the agent builds against nothing and wastes limit.

## 8. Decisions only humans can make (fill in as you go)

| Decision | Current default |
|---|---|
| Final game name | Kingdom (working) |
| Art style | Low-poly cozy, bright palette (see `06`) |
| Server size | 12 players per server (tune after tests) |
| Diamond pack prices | Placeholder in `Config/Products.luau` |
| Castle styles | 3 at launch (Stone, Timber, Sunrise) |
| Season length | 4 weeks |

## 9. Current development controls

- Hold **W + Left Shift** together to sprint forward on desktop; hold the on-screen Sprint button on touch devices.
- Open **Inventory** from the top-right button or press **I**. Seeds, harvested crops, fish, ore, materials, the fishing log, and tools appear as icon tiles in a scrollable grid.
- Use the **Ride/Walk** action on the Bicycle tile to mount or dismount. Use **W/S** to accelerate or reverse and **A/D** to steer (or the vehicle controls on touch); nearby farm prompts remain available while riding. Press **Space** to get off.
- All 24 plots and all configured crops are available, but each player still owns only their assigned farm slot.
