# 08 — Retention and Social

Goal: a reason to return every day, without pressure. Rewards are generous and never punish absence.

## 1. Tutorial and staged unlock (`TutorialController`)

| Step | Player does | Unlocks |
|---|---|---|
| 1 | Till a plot | Planting |
| 2 | Plant Radish (2 min) | Watering |
| 3 | Water and wait; meanwhile get a hint to explore | |
| 4 | Harvest, sell at Trading Post | Coins, seed shop |
| 5 | Buy a second plot | Plots |
| 6 | Try fishing (guided) | Fishing Yard |
| 7 | First castle piece (guided, free) | Player Island and travel |
| Later | Tractor at level 5, mining at level 6 | Hillside |

Store `Retention.TutorialStep`. Allow skipping for returning players. Never show purchase prompts during the tutorial.

## 2. Daily reward and streak (`DailyService`)

- One claim per UTC day. Streak 1–7 increases rewards (Coins, seeds, materials, small Diamonds at day 7).
- Missing a day **reduces the streak gently** (for example back by 1–2 days, not to zero).
- Server validates time with `os.time()`. Never use client time.

## 3. Quests (`QuestService`)

- 3 daily quests (for example "Harvest 10 crops", "Catch 5 fish", "Mine 30 blocks") and 1–2 weekly quests.
- Quests are chosen from a config pool, scaled to player level.
- Rewards: Coins, materials, XP, rarely small Diamonds (daily cap with mining).
- Soft **quest arrow** points to the next objective location (`QuestPoint` tags).

## 4. Seasons and showcases

- 4-week seasons (`systems/world-map.md`), cosmetic rewards by league and rank.
- Weekly themed showcases: best-liked town with the theme wins cosmetics.
- Limited-time cosmetic pieces appear in events (free path available through quests and tokens).

## 5. Events (config-driven)

Server-time windows in `Config/Events.luau`: Gem Rush (mining), Golden Hour (fishing), Harvest Festival (crop sell bonus). No code changes needed to add events; the client shows a banner.

## 6. Social features

- **Visit** other towns, **like** them (once per day each).
- **Co-op help:** friends in the same server can water each other's plots or help a harvest; both receive a small bonus (cap per day). No stealing, no negative interactions.
- **Gifts (optional later):** send a free seed pack to a friend once per day.
- **Server-wide goals (optional):** all players in a server contribute crops to a festival bar for a shared reward.
- Chat uses Roblox's filtered chat only. No custom chat.

## 7. Notifications (optional, later)

Check Roblox's current features and rules for experience notifications. Only reminders the player opted into, never spammy.

## 8. Metrics to watch (see `09-LAUNCH.md`)

Tutorial completion, day-1/day-7 return, session length, first purchase timing, quest completion, daily streak distribution, leaderboard participation.
