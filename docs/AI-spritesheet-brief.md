# AI Warrior Walk Sprite-Sheet Proof

## Status

**FAILED exact-grid validation / DEFERRED TO M4.** A one-pass alpha PNG was generated, but its actual dimensions are 1263×1246. They are not square and neither dimension is divisible by four, so it is not a validated 4×4 grid of exact 32×32 frames. Sampled pixels confirmed transparent background regions, but the two bottom corner pixels retained near-transparent alpha values 1 and 2 instead of exact zero, which is another cleanup concern. Godot 4.7.2 is available, but importing this invalid grid would not prove the required animation quality. The image remains provenance evidence only and is not connected to the gameplay placeholder.

## Generation provenance

- Tool: built-in ImageGen available to this Codex session; no API key or paid external service was introduced into the project.
- Date: 2026-10-25.
- Original file: `assets/sprites/ai_proof/warrior_walk_4x4_original.png`.
- File evidence: 1,267,363 bytes; SHA-256 `41EA931A98B5092110FA381B96883067D307751B0E83486FF04BBDD375D653E7`.
- Intended layout: four rows (`down`, `left`, `right`, `up`) × four walk frames.
- Output must receive owner art approval before any runtime substitution.

## Reusable generation brief

```text
Use case: stylized-concept
Asset type: Godot 4 pixel-art feasibility sprite sheet for a mobile top-down action roguelike
Primary request: Generate ONE cohesive transparent-background warrior walking sprite sheet in a single image.
Subject: one original medieval-fantasy warrior with subtle sci-fi accents, short sword held consistently, compact readable silhouette.
Style/medium: crisp production-quality pixel art, exact hard pixel edges, no antialiasing, limited coherent palette, readable at native scale.
Composition/framing: EXACTLY 4 rows by 4 columns, 16 equal square cells. Each cell represents exactly 32x32 pixels in the intended grid. Row order from top to bottom: DOWN, LEFT, RIGHT, UP. Four walk-cycle frames per row from left to right. Character centered consistently in every cell, feet aligned, no overlap across cell boundaries, generous transparent padding inside each cell.
Constraints: transparent background; no grid lines; no labels; no text; no shadows outside cell bounds; no extra characters; same armor, face, sword, proportions, palette, lighting, and silhouette across all 16 frames; clear directional legibility; seamless four-frame loops; original character only; sprite sheet only.
Avoid: gradients, painterly rendering, blur, anti-aliasing, perspective scene, UI, watermark, logos, copyrighted character likenesses, inconsistent equipment, cropped limbs or sword.
```

## Correction required in M4

Provide or approve a corrected **128×128 transparent PNG** with an exact 4×4 grid and 32×32 cells, or authorize another targeted generation/edit pass during M4. Do not accept a merely resized image without visually checking every native 32×32 cell for silhouette, transparency, alignment, continuity, and directional legibility.

## Import procedure after correction

1. Preserve the original generated source next to the corrected derivative; never overwrite provenance evidence.
2. Confirm PNG dimensions are exactly 128×128 and alpha transparency exists.
3. In Godot import settings, disable filtering/antialiasing behavior and use nearest sampling; do not enable lossy compression.
4. Create a `SpriteFrames` resource with four animations: `walk_down`, `walk_left`, `walk_right`, `walk_up`.
5. Add four frames per animation from the corresponding 32×32 row, set a conservative preview speed (for example 8 FPS), and enable looping.
6. Inspect every animation at native scale and enlarged nearest-neighbor scale. Check frame bounds, feet alignment, silhouette, palette, armor/sword continuity, transparent padding, and loop cadence.
7. Record editor screenshots/video and the owner's approve/reject decision before replacing the M0 placeholder.
