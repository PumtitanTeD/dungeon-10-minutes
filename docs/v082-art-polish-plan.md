# v0.8.2 Art Polish Plan

Owner approved 2026-11-24.

## Goal

Replace the code-drawn UI (flat slate panels and plain borders) with a hand-made UI skin. Iterate with GPT Work, batch by batch, until the owner is satisfied.

## Direction (locked)

- **Dark fantasy with gold trim:** dark carved stone, aged gold edges and corner ornaments, deep blue shadows, warm gold light.
- Same world as `approved_main_menu.png` and the golden gate.
- Pixel-art finish that matches the existing icons.
- No new font: the game draws all text with Noto Sans Thai Looped. **UI art never contains text**, except the game logo.

## Owner's screen priority

1. Level-up and upgrade cards
2. Path cards
3. In-run HUD
4. Hero select (with new hero portraits)
5. Results
6. Main menu
7. Training hall

## Process

1. **Step 0, Style guide (approve before anything is produced):**
   - GPT Work makes one full-screen mockup of the level-up card screen and a UI kit sheet.
   - Owner approves, or asks for changes.
2. **Batches 8–13** in priority order. For each batch:
   1. GPT Work produces it and self-checks.
   2. Claude (chat) runs QA and reviews it in context.
   3. The owner approves.
   4. Claude Code integrates it.
   5. Phone check.
   6. Revise until satisfied.
3. **Code first (Claude Code, can start right after v0.8.1):** a central **UI skin system** (Godot Theme with 9-slice `StyleBoxTexture`s, one file mapping UI roles to art) with placeholders.
   - Each batch then only drops files in place.
   - Every role has a fallback to today's code-drawn style, so a missing file never breaks a screen.

## Technical rules for all UI art

- PNG RGBA, pixel art, nearest filtering.
- Draw at **2× the on-screen size** (UI is shown at 960×540, and phones scale it up).
- **9-slice frames:** corner ornaments stay inside the stated corner margin. Edges between corners are plain and repeatable, so frames stretch to any size. State the margins in the file name table below and in the delivery notes.
- Alpha: hard edges (0/255) on frames and icons. Soft alpha is allowed **only** for glow overlays (`*_glow.png`).
- **The text area is plain and dark enough for white and gold text.** Check a sample with real Thai text on it.

## Batches

| Batch | Screen | Contents (2× size) |
|---|---|---|
| 8 | Cards + modals | 9-slice card frames:<br>• `card_levelup` (gold)<br>• `card_upgrade` (blue-steel + gold)<br>• `card_path` (bronze + map motifs)<br>• `card_neutral` (stone)<br>All 360×520, margins 48.<br>Plus:<br>• `card_selected_glow` (soft)<br>• header ribbons ×4 (gold, blue, green, stone), 600×96, 9-slice horizontal, margins 64<br>• `modal_panel` 9-slice 640×480, margins 64<br>• `button` normal / pressed / disabled, 9-slice 320×88, margins 32<br>• `button_primary` (gold) normal / pressed<br>• rarity gem badges ×7, 48×48 |
| 9 | HUD | • HP bar frame + red fill + trailing fill<br>• EXP bar frame + gold fill<br>• gold and coin counter plates<br>• room/mode plate<br>• WEAPONS button<br>• DASH button<br>• pause button<br>• joystick base + knob<br>• level badge<br>• boss HP bar frame |
| 10 | Hero select | • **Hero portraits** for Warrior, Archer, Vine Warden: 512×512 bust, painterly pixel art matching their sprites, transparent background<br>• hero card frame (9-slice)<br>• selected-hero glow<br>• lock overlay<br>• stat icons HP / ATK / SPD (32×32) |
| 11 | Results | • victory backdrop + defeat backdrop: 1920×1080 illustrations at the golden gate (dawn light / dark storm), bottom-centre kept calm for the panel<br>• stat row frame<br>• weapon tile frame<br>• "NEW RECORD" stamp plate (no text) |
| 12 | Main menu | • **game logo "DUNGEON 10 MINUTES"** (the one image allowed to contain text), 1200×400<br>• menu button set (normal / pressed)<br>• side panel frame |
| 13 | Training hall | • hall background illustration: Aldric's training hall, 1920×1080<br>• tab frames active / inactive<br>• shop row frame<br>• buy button (coin)<br>• market "locked" plate |

## Acceptance (each batch)

- Exact sizes and margins.
- Clean alpha, no pink.
- 9-slice tested by stretching to 2× and 0.5× size without broken corners.
- Readable with sample EN and TH text in the game font.
- Consistent with the approved style guide.
