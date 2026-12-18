# v0.7 Intro Story Spec

Owner approved 2026-11-22. Adds a short story intro and a few lines of story text. **In-game text is English.**

## Story summary (for context; do not show as-is)

- Four kingdoms (stone, arcane, iron, root) stood above the Deep. The Heart woke under them and swallowed them into one endless dungeon.
- The last Warden, Aldric (the hero's grandfather), sealed it behind a golden gate in the village of Hollowmere. The seal held for fifty years and is now failing.
- Every ten minutes the Heart beats: the gate opens and the dungeon rearranges. That is why rooms change every run.
- Aldric vanished and left a letter, an unfinished map (it only shows the next three doors) and a golden key.
- Only Warden coins can be carried out. They restore Aldric's training hall (UPGRADES).
- Dying means the gate spits you back out.

## A. Intro slideshow

- New scene `scenes/menu/intro.tscn`. Panels come from `assets/story/intro_01.png` … `intro_05.png` (1920×1080, opaque, from the owner's art pack).
  - Until the art arrives, use plain dark placeholder panels.
- Fit each panel to cover 960×540 (keep aspect, crop the overflow, centre-anchored). Use a slow 3–4% pan or zoom per panel (*tuning*).
- A text box over the bottom of the screen shows the panel's text with a typewriter effect (about 40 characters/s).
  - Tap once: finish the current line.
  - Tap again: next panel.
  - Crossfade between panels.
- A **SKIP** button in the top-right goes straight to the main menu.
- After panel 5, fade to the main menu.
- **Plays automatically only on first launch.** Store `intro_seen = true` in `user://progress.cfg`, using the existing MetaProgress save with its version handling.
- Add a **STORY** button to the main menu to replay it.

| Panel | Text |
|---|---|
| 1 | Long ago, four kingdoms of stone, magic, iron and root stood above the Deep. |
| 2 | Then the Heart awoke beneath them, and swallowed them all into one endless dungeon. |
| 3 | Aldric, the last Warden, sealed it behind a golden gate. For fifty years, it held. |
| 4 | *Hollowmere, fifty years later.* — "If you're reading this, the seal is failing. Every ten minutes the Heart beats and the Gate opens. Go in. Bring back what you can. Don't stay too long. — Grandpa" |
| 5 | The Gate is opening. You have ten minutes. |

Panel 4: show the place line in small italic, then the letter in a warmer, handwritten-looking style if the font allows (no new font files without asking).

## B. Story text in the game (text only, no new art)

**1. Hero select descriptions:** a one-line story under each hero.

| Hero | Line |
|---|---|
| Warrior | Aldric's grandchild. Wears the red scarf he left behind. |
| Archer | Hollowmere's hunter. Owes Aldric a life. |
| Vine Warden | The last guardian of the Rootbound grove, lost in the Deep for years. |

When Vine Warden is locked, add: "Restore the grove shrine to call him home."

**2. Boss intro:** when a Mini Boss or Final Boss appears, show its name and one line for about 2.5 s at the top of the screen. It must not pause the game or block touch. Use the same style as the HUD.

| Boss id | Name shown | Line |
|---|---|---|
| stone_guardian | Ancient Guardian | "Stone remembers its oath." |
| arcane_bishop | Aether Bishop | "The prayers here were never answered." |
| steam_juggernaut | Steam Juggernaut | "The forges never stopped burning." |
| grove_warden | Grove Warden | "Roots grip what the Heart has taken." |
| temple_colossus | Temple Colossus | "The Heart wears the face of the Stone King." |
| astral_nexus | Astral Nexus | "The Heart wears the face of the Starseer." |
| forge_lord | Molten Forge Lord | "The Heart wears the face of the Iron King." |
| elder_treant | Elder Treant | "The Heart wears the face of the First Tree." |

**3. Results screen**
- **Victory:** "The Heart skipped a beat… but it will beat again."
- **Defeat:** "The Gate spat you back out. The Heart beats on."

**4. UPGRADES title subtitle:** "Aldric's training hall".

## C. Data

- Put all story strings in one data file (for example `data/story/story_text.tres`) so they can be edited without code.
- Boss names and lines are keyed by boss id.

## D. Tests: `tests/v07_intro_test.gd`

Cover:
- Intro plays on first launch, then not again (`intro_seen` saved and loaded).
- SKIP goes to the menu.
- Tap advances text, then the panel.
- STORY button replays it.
- Placeholder panels work without art.
- All 8 boss lines exist.
- Hero lines are shown.
- Victory and defeat lines.
- The old save without `intro_seen` loads fine and shows the intro once.

## E. Build

- Bump to the next alpha version and export.
- Real-phone checks to list: text readability, tap feel, SKIP reachability.
