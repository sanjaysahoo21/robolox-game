# 04 — Data Model

## 1. Keys

| Key | Store | Contents |
|---|---|---|
| `Player_<UserId>` | ProfileStore | Main profile (below) |
| `Town_<UserId>` | DataStore (versioned) | Castle layout, saved separately to keep the profile small |
| Season score board | OrderedDataStore `Score_<SeasonId>_<League>` | Town score per user |
| Likes | Inside `Town_<UserId>` or small separate key | Daily like counters |
| Purchases | Inside profile `Purchases` | Receipt IDs for idempotency |

## 2. Profile v7 (`Player_<UserId>`)

```lua
{
  Version = 5,
  CreatedAt = 0, LastLogin = 0,

  Coins = 100, Diamonds = 0,
  XP = 0, Level = 1,

  Inventory = {
    Seeds = {},        -- separate seed pouch; does not use crop capacity
    Crops = {},        -- [cropId] = count
    Fish = {},         -- [fishId] = count
    Ore = {},          -- [oreId] = count
    Materials = {},    -- [materialId] = count
    Capacity = { Crops = 30, Fish = 20, Ore = 40 },
  },

  Tools = { Pickaxe = 1, Rod = 1, Bicycle = 1 },

  Farm = {
    PlotsOwned = 24,
    Plots = {},        -- sparse: ["slotId:plotIndex"] = { State, CropId, PlantedAt, WateredAt, ReadyAt }
    WaterTank = { Units = 0, UpdatedAt = 0 },
  },

  Fishing = { Collection = {}, Bait = {}, Tub = {} }, -- Tub holds catches until collected

  Dairy = {
    LastMilkedDay = {}, -- [cowId] = in-game day id
  },

  Mining = { DailyDiamondsFound = 0, DailyResetAt = 0 },

  Island = { Slot = nil, CastleStyle = "Stone", CastleStage = 0, LayoutVersion = 0 },

  Retention = {
    DailyStreak = 0, LastDailyClaim = 0,
    Quests = {}, TutorialStep = 0,
  },

  Season = { Id = 0, League = "Bronze", Score = 0 },

  Purchases = { Passes = {}, Receipts = {} },  -- Receipts[receiptId] = true (prune old ones)

  Settings = { Music = true, Sfx = true },
  Stats = { CropsHarvested = 0, FishCaught = 0, BlocksMined = 0, PiecesPlaced = 0 },
}
```

Sparse tables only store non-empty entries (an empty plot is simply missing).

Profile migrations run sequentially from the saved version. The v4-to-v5 migration initializes `Dairy.LastMilkedDay` while preserving existing profile data. The v6-to-v7 migration removes retired equipment keys while preserving all other profile data.

## 2b. Castle layout (`Town_<UserId>`)

```lua
{
  Version = 1,
  Style = "Stone", Stage = 1,
  Pieces = {             -- compact array of arrays to save space
    -- {pieceIdNumber, gridX, gridZ, rotation(0-3), variant}
    {12, 4, 7, 0, 1},
  },
  Likes = { Total = 0, Daily = { Day = 0, Count = 0 } },
  Score = 0, UpdatedAt = 0,
}
```

Piece IDs are small numbers mapped from `Config/CastlePieces.luau` (never rename an ID once shipped).

## 3. Rules

1. **Reconcile** new fields from the template on every load.
2. **Never rename or delete** a shipped field without bumping `Version` and adding a migration function `Migrations[n]`.
3. Migrations are pure functions, run in order, and are tested with sample old data.
4. Check data size occasionally (DataStore value limit is about 4 MB; keep the profile far below it).
5. Do not store: instances, functions, mixed-key tables, NaN, or very large strings.
6. Do not save per-frame state; only meaningful state changes (autosave every ~60 s and on leave, handled by ProfileStore).
7. Timestamps are integers from `os.time()`.
8. Ownership checks always compare against loaded profile data, never client claims.

## 4. Migration pattern

```lua
-- Migrations.luau
return {
  [2] = function(data)  -- v1 -> v2
    data.NewField = data.NewField or 0
    data.Version = 2
    return data
  end,
}
```

On load: while `data.Version < CURRENT`, apply `Migrations[data.Version + 1]`.

## 5. Privacy and safety

- Store only gameplay data. No chat logs, no personal information beyond UserId.
- Visitors never receive another player's profile; only the compact layout and public stats (name, level, score, style).
- Provide a Studio-only `/reset` for testing. Never ship a reset remote.
