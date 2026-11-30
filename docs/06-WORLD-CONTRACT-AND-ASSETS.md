# 06 — World Contract and Assets

The **contract** between humans (who build the world) and the AI agent (who writes the code). Code finds objects by **CollectionService tags and attributes**, never by name or position in the hierarchy. If a human changes a name, nothing breaks. If a tag is missing, the code logs one clear warning.

Mirror every tag in `src/shared/Tags.luau`.

## 1. Tags and attributes

| Tag | Applied to | Required attributes | Used by |
|---|---|---|---|
| `FarmPlotSlot` | Model/Folder: a farm area, identified independently in each player's save | `SlotId` (1..12; starts at the row nearest the Seed Shop, left-to-right, then continues away from the shop) | PlotService and FarmService |
| `FarmPlot` | Part (tile) inside a slot | `PlotIndex` (1..24) | FarmService |
| `Borewell` | Model inside a slot | — | FarmService (water) |
| `SeedShop` | Part/Model with a prompt | — | Seeds purchase |
| `TradingPost` | Model | — | TradingPostService |
| `SellCounter` | Part inside TradingPost | — | Sell prompt |
| `FishMarket` | Part/Model with a prompt | — | Sell fish; falls back to `SellCounter` |
| `FishingDock` | Model or BasePart | — | FishingWorldService creates seat and tub |
| `FishingSeat` | Seat on the dock | — | FishingService |
| `FishingWater` | Non-colliding BasePart at the pond surface | — | FishingWorldService ripples |
| `FishingSpot` | Part at the water surface | `WaterType = "Lake"` | FishingService |
| `FishingTub` | Model/Part near the dock seat | — | FishingService |
| `FishingProp` | Static rod, bobber, or dock decoration Model/Part | — | FishingWorldService anchors parts |
| `DairyYard` | Shared dairy-yard Model | — | DairyService |
| `DairyCowBoundaries` | Folder containing the four cow-only boundary parts | — | DairyService |
| `DairyCow` | Model in the shared Dairy Yard | Unique `CowId` string | DairyService |
| `DairyCowShop` | Part in the dairy shed | — | DairyService |
| `MineZone` | Part (volume) | `Layer`, `SizeX`, `SizeY`, `SizeZ`, `CellSize`, `Seed` | MiningService |
| `MineEntrance` | Part | `ZoneId` | Return-to-surface |
| `IslandSlot` | Model: one player's island | `SlotId` | IslandService |
| `CastleFoundation` | Model inside island | `Stage` | CastleService |
| `GridOrigin` | Part inside island | `GridCellSize`, `GridWidth`, `GridDepth` | CastleService |
| `Dock` | Part with prompt | `Destination` (`Countryside` / `PlayerIsland` / `Town`) | TravelService |
| `TravelAnchor` | Part | `Island` (name) | TravelService |
| `VisitArea` | Part/Model | — | Visit builder |
| `QuestPoint` | Part (optional) | `QuestId` | Quest arrows |

Attribute types: numbers and strings only. Slot IDs start at 1 and are contiguous.

The shared Dairy Yard is placed beside the Seed Shop near `(-95, 16, 241)`, spans 90 by 76 studs (approximately X `[-140, -50]`, Z `[203, 279]`), and preserves its east-side player entrance. `Cow_Daisy`, `Cow_Bessie`, and `Cow_Clover` use the user's rigged Cow model moved from Farm Plot 10; its Behavior, Animate, and Sound scripts are preserved. Each cow has a stable `CowId`, the `DairyCow` tag, a `HumanoidRootPart` primary part, and a `DairyMilkingPrompt`. Roaming is bounded around each home point and pauses while milking. Four transparent parts in `DairyCowBoundaries` close the perimeter to cows, including across the player-accessible gate; DairyService assigns the cow-only collision group while leaving player collision unaffected.

The shed contains a tagged `DairyCowShop` counter and a visible market sign. The prompt opens the coin/diamond purchase UI. The yard has a shared limit of 20 cows total, including the three public cows, so at most 17 purchased cows can occupy it. The server rejects purchases before charging when the yard is full, and the UI reports that the maximum yard limit has been reached. Saved purchased cows wait for open capacity before spawning. They are saved through `Dairy.OwnedCowCount` and can only be milked by their owner; public yard cows remain available to everyone. Prices, limits, and the purchased-cow roaming radius are defined in `Config/Dairy.luau`.

## 2. Model standards

- **Pivot:** pieces and props have a sensible pivot (castle pieces: at footprint corner, on the ground).
- **Scale:** 1 stud grid; castle `GridCellSize` default 4 studs; characters ~5 studs tall.
- **No scripts** inside models. Remove all scripts from marketplace models.
- **Anchored** unless physical (boat).
- **CollisionFidelity:** Box or Hull for decoration; Default only when needed.
- **Naming:** `PascalCase_Description` (for example `Crop_Wheat_Stage2`), but code never relies on names.
- Crop models: 3 stages per crop (`Seedling`, `Growing`, `Ready`) stored in `ReplicatedStorage.Assets.Crops.<CropId>`.
- Castle pieces stored in `ReplicatedStorage.Assets.CastlePieces`, each with attribute `PieceId` matching the config.
- `StreamingEnabled` on. Mark very important models `ModelStreamingMode = Persistent` only when necessary.

## 3. Art direction

- Low-poly cozy, saturated but soft colors, simple shapes, readable at phone size.
- Chosen Countryside prototype palette: Meadow Green `#7FCB78`, Pine `#3E7B5B`, Lagoon `#48B9CE`, Soil `#80543A`, Warm Stone `#9B9A82`, Cedar `#A66F46`, Cream `#F5E9CE`, and Sunflower `#E7B64A`.
- Lighting: warm daylight, soft shadows. Mine: darker with lamps for readability.
- UI: rounded panels, large touch targets (minimum ~44 px on a 1080p-equivalent layout), clear icons, high-contrast numbers.

## 4. Where to get assets safely

| Source | Notes |
|---|---|
| Roblox Creator Store (formerly Toolbox) | Free models: check scripts, check mesh complexity, check license/ownership, remove all scripts |
| Self-made in Blender/Studio | Best control and uniqueness |
| Roblox AI/Studio generation tools | Quick placeholders; check current availability and quality |
| Sounds/music | Creator Store audio; check the audio is allowed in your experience |

Rules: never use copyrighted game assets from other games. Never upload content that is not yours. Keep a `assets/CREDITS.md` listing sources.

## 5. Human work lists

### Phase 2–5 world
Countryside Island terrain, farm slots (one per max player), borewells, seed shop, Trading Post, dairy yard with three cows, lake + docks, fishing props, hillside + cave entrances + mine zones, lighting, ambient sounds, crop/fish/ore icons.

### Phase 6–7
Player island slots with foundations, kit pieces (start with 10, grow to 40+ before launch), docks, boats, World Map UI art, visit area.

### Phase 8
Shop UI art, icons, daily reward UI art, quest arrow, sounds, thumbnails/trailer later.

### Phase 9
Town Island and buildings, NPC models, job props, animations.

## 6. Handoff checklist for each world piece

- [ ] Tagged and attributed per section 1
- [ ] Anchored, no scripts, reasonable part count
- [ ] Tested alone in a fresh place
- [ ] Added to repo `assets/` as `.rbxm` (if a reusable model)
- [ ] Credits noted
