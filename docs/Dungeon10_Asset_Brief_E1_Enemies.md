# Dungeon 10 Minutes: Batch E1, New Enemy Archetypes

**For GPT Work.**

**Attach:**
- this file
- `Dungeon10_Asset_Brief_v07.md` (section 0 rules)
- 2 existing enemy frame sets from the repo as the size and style reference (owner picks them after the audit)

**Rules**
- Match the attached enemy frames exactly: frame size, feet line, scale and outline.
- PNG RGBA, alpha 0/255 only.
- Render on `#FF00FF` and remove the background from the border only.
- No text, no pink fringe.
- **Neutral palette** (grey and bone), because the game tints each enemy per theme. The only exception is the glowing parts, which stay white-cyan, so the tint changes them too.
- 4 directions.
- Animation set and frame counts **identical to the reference enemy** (send the counts with the reference).

| Folder | Enemy | Silhouette (must read at small size) | Telegraph frames |
|---|---|---|---|
| `enemies/kiter` | Hollow Slinger | thin hooded figure, sling or crossbow, backpack of bolts | attack wind-up shows the weapon raised and glowing |
| `enemies/flanker` | Shade Hound | low four-legged beast, long body, glowing eyes | crouch before the lunge |
| `enemies/shield` | Bulwark | wide, short, huge tower shield in front, tiny legs | shield raise when blocking (extra 2-frame `block` anim) |
| `enemies/trapper` | Snare Imp | small hunched imp carrying a bag of traps | throw anim |

**Extra effects**

| Folder | Size | Frames |
|---|---|---|
| `fx/kiter_bolt` | 32×16 | 4 loop, right-facing |
| `fx/snare_trap` | 64×64 | arming 4 + armed 4 loop + trigger 4 |
| `fx/shield_block` | 64×64 | 4 (spark on the shield) |

**Reply with**
- a contact sheet per enemy
- the trap's three states side by side
- a self-check against the rules

Then stop.
