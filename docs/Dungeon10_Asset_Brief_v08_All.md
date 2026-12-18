# Dungeon 10 Minutes: v0.8 Asset Briefs (all remaining batches)

**For GPT Work.** Attach this file together with `Dungeon10_Asset_Brief_v07.md` (section 0 rules) and `references.zip` / `references_intro.zip`. Then send one batch at a time:

> Produce Batch <ID> from Dungeon10_Asset_Brief_v08_All.md. Self-check, reply with contact sheet + QA, then stop.

## Shared rules (on top of v07 section 0)

**Sprites and effects**
- PNG RGBA, alpha 0/255.
- `#FF00FF` background removed from the border only.
- No pink, no text, exact sizes, nothing touching the frame edge unless stated.

**Soft alpha is allowed only in files named `*_glow*`, `*_fog*` or `*_light*`.**

**Directional effects:** draw **right-facing only**; the game rotates them.

**Frame files** go in `<folder>/NN.png` (00, 01, …). Effects that loop say "loop".

**Theme palettes** (from the existing tiles and the main menu)

| Theme | Colours |
|---|---|
| Stone | warm grey stone, gold light |
| Arcane | violet stone, cyan light |
| Forged | dark iron, orange light |
| Root | moss and bark, pale green light |

**Style:** match `sword_slash_right_02.png`, `sword_impact_right_01.png` and the Batch 2 fusion effects. Bright, readable, chunky pixels.

## BOSS SKILL VFX (spec: docs/v082-boss-skills-spec.md)

### Batch B1: Stonebound bosses (`boss/stone/...`)

| Folder | Size | Frames | Content |
|---|---|---|---|
| rune_cleave | 256×256 | 6 | gold rune-edged sword arc, right-facing |
| shield_charge_trail | 128×128 | 4 loop | dust and rune streak behind a charge |
| rune_circle_erupt | 128×128 | 6 | glowing rune circle bursting upward into stone shards |
| hammer_slam | 256×256 | 6 | huge ground impact with cracks and rocks |
| pillar_fall | 64×160 | 5 | a stone pillar dropping into place (lands on frame 03) |
| pillar_dust | 128×128 | 5 | dust ring at the pillar base |
| shockwave_ring | 256×256 | 6 | expanding ground ring of stone chips |
| stone_spike | 64×96 | 5 | a spike rising from the ground, then crumbling |
| ceiling_debris | 128×128 | 6 | falling rubble landing in a tile, for the Ultimate |

### Batch B2: Arcane bosses (`boss/arcane/...`)

| Folder | Size | Frames | Content |
|---|---|---|---|
| arcane_orb | 64×64 | 4 loop | violet-cyan orb projectile |
| blink | 128×128 | 6 | teleport flash with rune fragments |
| prayer_beam | 256×32 | 4 loop | horizontal holy-arcane beam, tileable left-right; may touch the left and right edges |
| star_orb | 32×32 | 4 loop | small star bullet |
| gravity_well | 256×256 | 8 loop | swirling dark-violet vortex |
| gravity_burst | 256×256 | 6 | the vortex collapsing into a burst |
| meteor | 96×160 | 4 loop | falling star with a trail |
| meteor_impact | 256×256 | 6 | |
| clone_shimmer | 128×128 | 4 loop | ghostly overlay for mirror clones |
| laser | 128×24 | 4 loop | white-cyan laser segment, tileable left-right; may touch the left and right edges |

### Batch B3: Forged bosses (`boss/forged/...`)

| Folder | Size | Frames | Content |
|---|---|---|---|
| piston_impact | 128×128 | 5 | |
| steam_column | 96×192 | 6 | a vent bursting straight up |
| steam_cloud | 128×128 | 4 loop | `steam_cloud_glow`: soft alpha allowed |
| slag_ball | 48×48 | 4 loop | spinning molten ore |
| lava_pool | 96×64 | 4 loop | |
| chain_hook_head | 48×48 | 1 | |
| chain_link | 16×16 | 1 | tileable |
| furnace_pulse | 256×256 | 6 | fiery ring |
| fire_wave | 128×64 | 4 loop | a wall-of-fire segment, tileable left-right |

### Batch B4: Rootbound bosses (`boss/root/...`)

| Folder | Size | Frames | Content |
|---|---|---|---|
| thorn_lance | 192×48 | 5 | thrusting thorn spear, right-facing |
| root_snare | 96×96 | 6 | roots erupting and coiling |
| spore_cloud | 128×128 | 4 loop | `spore_cloud_glow`: soft alpha allowed |
| root_spike | 64×96 | 5 | |
| seed | 24×24 | 1 | |
| thorn_bush | 64×64 | 3 | growth stages + `thorn_bush_break` 4 frames |
| branch_sweep | 256×256 | 6 | huge leafy branch arc, right-facing |
| vine_ring | 256×256 | 6 | |
| heart_blossom | 64×64 | 4 loop | glowing heart flower + `heart_blossom_burst` 6 frames |

## MAPS (spec: docs/v083-map-spec.md)

### Batch M1: Tilesets (`tiles/<theme>_atlas.png`, one per theme, 512×256 = 16×8 tiles of 32×32, fully opaque except row 5)

| Row | Contents |
|---|---|
| 0 | 8 floor variants (seamless with each other) + 8 floor decals (cracks, moss, runes, scorch, bones…) drawn on the plain floor |
| 1 | 8 wall front faces (the vertical side you see below a wall top) + 8 variants with details (banners, chains, crystals, roots per theme) |
| 2–3 | **16-tile wall-top edge set**: index = bitmask of open neighbours (up 1, right 2, down 4, left 8), tiles 0–15 in order |
| 4 | pit edge (top) + pit interior, matching the approved pits; doorway/threshold tiles; 4 spare |
| 5 | **transparent background**: 8 small 1-tile props (rubble, bones, books, gears, mushrooms…) |
| 6–7 | animated tiles, 4 frames each, left to right: liquid (gold-water / mana / lava / swamp) ×2 animations, glowing floor rune ×2 animations |

Deliver all 4 themes in one ZIP, plus a 3×3 room mock-up per theme built from the atlas.

### Batch M2: Interactables (`props/<theme>/...`)

**Destructibles**
| File | Size | Frames |
|---|---|---|
| `stone/urn` | 32×48 | idle 1 + break 4 |
| `arcane/crystal_cluster` | 32×48 | idle 1 + break 4 |
| `forged/crate` | 32×32 | idle 1 + break 4 |
| `root/hollow_log` | 48×32 | idle 1 + break 4 |

**Stone**
| File | Size | Frames |
|---|---|---|
| `crumbling_floor` | 32×32 | 5 (intact → cracks → falling) |
| `dart_plate` | 32×32 | up/down, 2 |
| `stone_dart` | 32×8 | 1 |
| `rune_statue` | 64×96 | idle 1 + damaged 2 + break 5 |
| `power_aura` | 128×128 | 4 loop |

**Arcane**
| File | Size | Frames |
|---|---|---|
| `teleport_pad` | 64×64 | 6 loop + activate 4 |
| `mana_pool` | 96×64 | 4 loop |
| `crystal_turret` | 48×80 | idle 4 loop + fire 3 + break 5 |
| `turret_orb` | 32×32 | 4 loop |

**Forged**
| File | Size | Frames |
|---|---|---|
| `conveyor` | 32×32 | 4 loop, right-moving (code rotates) |
| `steam_vent` | 32×32 | off 1 + warning 2 + on 4 |
| `explosive_barrel` | 32×48 | idle 1 + lit 2 |
| `barrel_explosion` | 128×128 | 6 |
| `gear` | 64×64 | 8 loop |

**Root**
| File | Size | Frames |
|---|---|---|
| `tall_grass` | 32×32 | 3 variants × 4 sway frames |
| `healing_mushroom` | 32×32 | idle 2 + eaten 1 |
| `thorn_vine` | 32×32 | 3 variants |
| `spore_pod` | 32×32 | 4 loop + burst 128×128 6 |

### Batch M3: Ambient (`ambient/...`)

| Item | Size | Frames | Notes |
|---|---|---|---|
| Torch / brazier per theme | 32×64 | 6 loop | gold, cyan, orange, green flame |
| Particles (dust, ember, firefly, sparkle) | 16×16 | 4 each | |
| `light_glow` | 256×256 | 1 | white radial gradient, **soft alpha** (the game tints it) |
| `fog_tile` | 512×512 | 1 | seamless, soft alpha, subtle |
| Exit gate glow per theme | 96×96 | 6 loop | |

### Batch M4: Boss arenas (`arena/<theme>/...`)

| Theme | Centrepiece (256×256, 4 loop, transparent) | Arena floor decal (512×512) |
|---|---|---|
| Stone | ruined colossus throne | gold rune circle |
| Arcane | floating star altar | star-map circle |
| Forged | giant furnace mouth | iron grate seal with molten seams |
| Root | the Heart tree's root knot with a glowing heart | living root mandala |

- The centrepiece's bottom 64 px is its base; the game uses it as the collision footprint.
- The floor decals are opaque at the centre and fade to transparent at the edges (soft alpha allowed: name them `*_decal_light.png`).

## UI ART POLISH (plan: docs/v082-art-polish-plan.md)

Start with Step 0 (style guide prompt sent earlier). After approval, Batches 8–13 per the plan's table.
