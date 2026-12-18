# v0.8 Spec: Feel, Hardcore, Endless, Stash, Hall Tabs, Records

Owner approved the direction on 2026-11-23, from friend feedback on 0.7.0-alpha.9. **Online features (leaderboard, player market) are v0.9, not this version.** Values marked *tuning* go in data. All earlier defaults were confirmed by the owner on 2026-11-23.

Real tester data: a Normal run takes **1:50–2:20**. Owner decision: **do not tune Normal mode**. Longer play comes from Hardcore and Endless.

## A. Combat feel (Batch 6 art: `vfx/dash_dust`, `vfx/player_hit`)

**Dash**
- Play `dash_dust` at the start point.
- Leave 3 fading after-images of the hero along the dash path (code, a tinted sprite copy, ~0.15 s each).

**Player hit**
- Play `player_hit` on the hero.
- 0.08 s white flash on the hero sprite.
- Small screen shake (*tuning* 3 px, 0.12 s).
- Brief red edge vignette.

**"Combat effects" setting:** when off, hide the dust, after-images, shake and vignette. **Keep** the hit flash, because it is essential feedback.

## B. Mode select

- After hero select (and before stash pick, section E), choose a mode: **Normal / Hardcore / Endless**, with the Batch 6 mode icons.
- All three are available from the start. (owner confirmed 2026-11-23)
- The HUD shows the current mode icon.

## C. Hardcore

All multipliers are *tuning* values in a `data/modes/hardcore.tres`.

| Value | Multiplier |
|---|---|
| Player damage (all weapons, before other bonuses) | ×0.7 |
| Enemy HP | ×1.8 |
| Enemy damage | ×1.6 |
| Boss HP | ×2.2 |
| Boss damage | ×1.8 |

- **Rarity weights** (drops, treasure, elite, shop) shift down. Weights for Epic and above are ×0.4, Rare ×0.7, and the rest are renormalized.
- Coins are the same as Normal.
- **Extraction:** after a Hardcore **victory**, the player picks **1 of their held weapons** (up to 6) to keep. It goes to the stash with its weapon type and rarity. Fused weapons keep their fused id. Level does not carry over.
  - On death: no extraction. (owner confirmed 2026-11-23)

## D. Endless

- No time limit.
- The run continues room after room with the normal path-card flow.
- **Every 10th room is a boss.** The boss in rooms 10, 30, 50… is a Mini Boss; in rooms 20, 40… it is a Final Boss. Themes keep rotating per room.
- **Step difficulty:** each boss beaten raises the **tier** by 1.

| Per tier (*tuning*) | Change |
|---|---|
| Enemy HP | ×1.5 |
| Enemy damage | ×1.3 |
| Enemy count | +1 (cap 12) |
| Spawn speed | +10% |

- Inside a tier, rooms ramp up gently, like Normal mode.
- Coins per room are the same as Normal.
- Death ends the run. Results show the floor reached, the time and the tier.
- No extraction in Endless. (owner confirmed 2026-11-23)

## E. Stash (stored locally in v0.8; moves to the server in v0.9)

- Stored in `user://progress.cfg`. Bump the save version and migrate old saves.
- Capacity: 20 items (*tuning*).
- **Before a run** (after mode select), the player may pick **0 or 1** stash item to bring.
  - It enters the run at **Lv1** in a slot next to the hero's starting weapon.
  - A brought item **leaves the stash** (it is used up). It can only come back by Hardcore extraction. (owner confirmed 2026-11-23)
- **Sell** a stash item for coins (*tuning*):

| Rarity | Coins |
|---|---|
| Common | 5 |
| Uncommon | 10 |
| Rare | 25 |
| Epic | 60 |
| Legendary | 150 |
| Mythic | 350 |
| Divine | 800 |

  Fused weapons are worth ×1.5. Ask for confirmation before selling.
- Record `used_stash_item` in each run's stats. It is needed for fair leaderboards in v0.9.

## F. Aldric's training hall: tabs

Split the UPGRADES screen into 4 tabs, using the Batch 6 tab icons:

| Tab | Contents |
|---|---|
| **Upgrades** | Meta passives and card unlocks |
| **Heroes** | Hero unlocks; a "Skins: coming later" placeholder row |
| **Items** | The stash: list, item details, Sell, and "Bring on next run" |
| **Market** | Locked, with the text "Player market — coming in v0.9" |

- The coin total stays visible on every tab.
- The text minimum stays 15 px.

## G. Local records (online in v0.9)

- Per mode:
  - Normal: best victory time
  - Hardcore: best victory time
  - Endless: best floor (time breaks ties)
- Also store total runs and wins per mode.
- The results screen shows "NEW RECORD!" when a record is beaten.
- A **Records** panel opens from the main menu (trophy icon) and shows the top 5 local results per mode, with medal icons.
- Store each result with: id, mode, hero, time, floor, tier, `used_stash_item`, game version and date. v0.9 uploads these.

## H. Art (Batch 6, from GPT Work)

- `vfx/dash_dust` (128×128, 6 frames) and `vfx/player_hit` (128×128, 4 frames).
- 16 icons, 64×64:
  - modes: mode_normal, mode_hardcore, mode_endless
  - records: trophy, medal_gold, medal_silver, medal_bronze, timer, floor_counter
  - hall tabs: tab_upgrades, tab_heroes, tab_items, tab_market
  - items: stash, extract, sell
- Until the art arrives, use placeholders at fixed paths.

## I. Localization

- Every new string goes in `localization/strings.csv`, in both EN and TH, using the existing glossary.
- New terms:

| English | Thai |
|---|---|
| Normal | ปกติ |
| Hardcore | ฮาร์ดคอร์ |
| Endless | ไม่สิ้นสุด |
| Stash | คลังของ |
| Extract | นำออก |
| Sell | ขาย |
| Records | สถิติ |
| Floor | ชั้น |
| Tier | ระดับความยาก |
| Market | ตลาด |
| NEW RECORD! | สถิติใหม่! |

## J. Tests and build

- New suites cover:
  - Hardcore multipliers and rarity shift
  - Extraction on victory only
  - Endless boss every 10 rooms and tier steps
  - Stash capacity, sell prices and confirmation
  - Bring-in item at Lv1 and removed from the stash
  - Save migration
  - Records per mode and the NEW RECORD flag
  - Tab layout in EN and TH (content inside panels at 960×540)
  - Dash and hit effects respecting the setting
- All existing suites must pass.
- Version `0.8.0-alpha.1`, versionCode 24, the same release key.
- Render review images of: mode select, stash pick, all 4 hall tabs, the records panel, the extraction screen, an Endless boss floor and the HUD, in EN and TH.
