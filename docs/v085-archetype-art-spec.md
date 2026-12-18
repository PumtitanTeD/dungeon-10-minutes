# v0.8.5 Art spec: the 4 enemy archetypes

For the artist. Owner approved 2026-11-28 (0.8.5 plan, item 5).

The game already has the 4 archetypes (v0.8.2). Until this art arrives they show as a placeholder: the theme's normal enemy with an archetype tint and a drawn marker. That placeholder stays in the game until the ZIPs are delivered.

## Owner decision: theme-neutral

- **4 actors in total**, one per archetype: kiter, flanker, shield bearer, trapper.
- Each actor is drawn **once**, theme-neutral (no stone, arcane, forge or root details).
- The game tints the actor per theme (stone, arcane, forged, rootbound). So keep the main colours light and fairly neutral (greys, off-whites, soft browns), and keep strong colours for small accents only (eyes, gems, the bolt).

## Frames

| Item | Value |
|---|---|
| Canvas | **448 × 288** PNG per frame, transparent background (same as the current enemies) |
| Placement | Character centred horizontally. **Feet on y = 256** in every frame (death frames may go lower) |
| Body height | About **190–210 px** in the source |
| On screen | About 48–52 px tall (art_scale ≈ 0.25). At build time the game downscales the frames to 0.5 (about 2× the on-screen size) |
| Animations | idle, walk, attack, hurt, death |
| Directions | 4: down, left, right, up |
| Frames | **8 per animation** → 5 × 4 × 8 = **160 frames** per actor |
| Folders | `frames/<anim>_<dir>/00.png … 07.png` |
| Playback (for reference) | idle 5 fps, walk 9, attack 16, hurt 18, death 8 |

## Attack frames

Mark one frame per attack in the self-check JSON:

- **Kiter**: the frame where the bolt is released.
- **Flanker**: the lunge frame.
- **Shield bearer**: the shield faces forward in **all** frames. The attack is a shield bash.
- **Trapper**: the frame where the trap is placed.

## Extras

- Kiter bolt: 32 × 32, 4-frame loop.
- Trapper trap: 64 × 64, 2 arming frames + 1 armed frame.

## Delivery

- **One ZIP per archetype** (production files only), plus a self-check JSON like Batch M2 (sizes, alpha, feet line per frame, attack frame).
- Suggested names: `Dungeon10_Archetype_Kiter_FINAL.zip`, `..._Flanker_FINAL.zip`, `..._Shield_FINAL.zip`, `..._Trapper_FINAL.zip`.

## In the game (when the art arrives)

- Sources go to `assets/pixel/m57/archetype_<kind>/frames/` (excluded from the APK like the other sources).
- Runtime atlases are built with the 0.8.3b tools (`tools/v083b_dump_frames.gd`, then `tools/v083b_build_runtime_frames.py`) into `assets/pixel/runtime/archetype_<kind>/`.
- The tint per theme goes into `config/tuning.csv`.
