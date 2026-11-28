# Kingdom (working title)

A cozy farming-and-building tycoon for Roblox, written in Luau. Farm, fish and mine on the countryside island, earn Coins, then restore and build your own castle on your player island and compete on the world map.

**Status of scope:** the *Town island* (jobs and NPC customers) is designed but built later, after the countryside, hillside, fishing, player island and world map are working.

## World (islands, all connected by dock/boat travel)

| Island | Contents | Built in |
|---|---|---|
| **Countryside Island** | Private farm plots, tractor, borewell, **Hillside** (mining + treasure), **Fishing Yard**, Trading Post | Phases 2–5 |
| **Player Island** | Empty land, ruined castle foundation, building kit, your town | Phase 6 |
| **World Map** (UI) | Castle list, leagues, Top 10, visit a town | Phase 7 |
| **Town Island** | 5 jobs, NPC customers with cap | Phase 9 (later) |

## Core loop

Farm / fish / mine → Coins + materials → restore and decorate castle → town score → leagues and seasons → come back daily.

Currencies: **Coins** (earned) and **Diamonds** (premium, bought with Robux, slowly earned in game).

## How to read these docs (agent and humans)

| Order | File | Purpose |
|---|---|---|
| 1 | `AGENTS.md` | Standing rules for the AI agent. Copy to `.github/copilot-instructions.md` too |
| 2 | `docs/00-HUMAN-GUIDE.md` | Setup, who does what, prompting, saving agent limit |
| 3 | `docs/01-GAME-DESIGN.md` | The full game design |
| 4 | `docs/02-ECONOMY.md` | Currencies, prices, starter numbers |
| 5 | `docs/03-ARCHITECTURE.md` | Code architecture and networking |
| 6 | `docs/04-DATA-MODEL.md` | What is saved and how it migrates |
| 7 | `docs/05-ROADMAP.md` | All phases, tasks, owners and acceptance |
| 8 | `docs/systems/*.md` | Detailed specs per system |
| 9 | `docs/06-WORLD-CONTRACT-AND-ASSETS.md` | How humans build the world so code can use it |
| 10 | `docs/07-TESTING-AND-SECURITY.md` | Tests and anti-exploit rules |
| 11 | `docs/08-RETENTION-AND-SOCIAL.md` | Daily rewards, quests, seasons, co-op |
| 12 | `docs/09-LAUNCH.md` | Publishing, monetization setup, metrics |
| — | `docs/PHASE-1.md` | Detailed agent-ready spec for Phase 1 |
| — | `docs/PROGRESS.md` | Living progress tracker |

## Who does what (summary)

- **AI agent:** all Luau code, data, systems, server validation, UI logic, test scripts, documentation updates.
- **Humans:** world building (islands, terrain, models), UI look, asset sourcing, balance tuning, playtesting feel, Roblox dashboard work (publishing, products, passes), decisions.
- Full matrix in `docs/00-HUMAN-GUIDE.md`.
