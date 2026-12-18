# v0.8.5b Card list (for upgrade-card icon art)

Every card the player picks, with its id, EN / TH name, effect in one line, and where its icon shows today. Values are the defaults in `config/tuning.csv` (key in brackets); the owner can change them there.

Icon paths today:
- Passive icons: `assets/ui/icons/passive_<id>.png` (UiIcons). The critical-chance file is `passive_critical.png`.
- Weapon icons: `assets/pixel/items/icon_sword.png`, `icon_bow.png`, `icon_staff.png`, `assets/pixel/whip/icon_whip.png`.
- Generic icons: `reward_upgrade_card.png`, `reward_gold.png`, `reward_heal.png`, `meta_unlock_card.png` (all in `assets/ui/icons/`).

## 1. Level-up cards (passives, pick 1 of 3 at each level-up)

| id | EN | TH | Effect per pick | Icon today |
|---|---|---|---|---|
| `damage` | Damage | พลังโจมตี | All weapons +12% damage (`passive.damage.value`) | `passive_damage.png`: level-up card (88 px), shop offer (38 px), Shrine blessing (72 px) |
| `attack_speed` | Attack speed | ความเร็วโจมตี | All weapons attack 10% faster (`passive.attack_speed.value`) | `passive_attack_speed.png`: level-up card, shop offer, Shrine blessing |
| `max_hp` | Max HP | HP สูงสุด | +20 max HP (`passive.max_hp.value`) | `passive_max_hp.png`: level-up card, shop offer |
| `move_speed` | Move speed | ความเร็วเดิน | Walk 8% faster (`passive.move_speed.value`) | `passive_move_speed.png`: level-up card, shop offer, Shrine blessing |
| `critical_chance` | Critical chance | โอกาสคริติคอล | +5 points crit chance (`passive.critical_chance.value`) | `passive_critical.png`: level-up card, shop offer |
| `regen` | Regen | ฟื้นฟู HP | Heal 1% max HP every 3 s (`passive.regen.value`); unlocked in the Training Hall | `passive_regen.png`: level-up card, shop offer |
| `gold_rush` | Gold rush | ทองเพิ่ม | +15% gold (`passive.gold_rush.value`); unlocked in the Training Hall | `passive_gold_rush.png`: level-up card, shop offer |
| `armor` | Armor | เกราะ | Damage taken −6% (`passive.armor.value`); unlocked in the Training Hall | `passive_armor.png`: level-up card, shop offer |

The three Training Hall unlocks (`card_regen`, `card_gold_rush`, `card_armor`) use `meta_unlock_card.png` in the Upgrades tab.

## 2. Weapon upgrade cards (pick 1 of 3 after a room, at a Rest, in the shop; one card levels every weapon of that type)

| id | EN (card) | TH (card) | Effect | Icon today |
|---|---|---|---|---|
| `sword_2` | Sword Lv2 | การ์ดดาบ Lv2 | Damage +20% (`card.sword.2.value`) | Sword icon (88 px) on the upgrade card; `reward_upgrade_card.png` on path cards and Rest |
| `sword_3` | Sword Lv3 | การ์ดดาบ Lv3 | Swing area +25% (`card.sword.3.value`) | same |
| `sword_4` | Sword Lv4 | การ์ดดาบ Lv4 | Damage +20% (`card.sword.4.value`) | same |
| `sword_5` | Sword Lv5 | การ์ดดาบ Lv5 | Each attack swings twice (`card.sword.5.value`) | same |
| `bow_2` | Bow Lv2 | การ์ดธนู Lv2 | Damage +20% (`card.bow.2.value`) | Bow icon on the card |
| `bow_3` | Bow Lv3 | การ์ดธนู Lv3 | +1 arrow, spread (`card.bow.3.value`) | same |
| `bow_4` | Bow Lv4 | การ์ดธนู Lv4 | Attack speed +20% (`card.bow.4.value`) | same |
| `bow_5` | Bow Lv5 | การ์ดธนู Lv5 | Arrows pierce 2 enemies (`card.bow.5.value`) | same |
| `staff_2` | Staff Lv2 | การ์ดไม้เท้า Lv2 | Damage +20% (`card.staff.2.value`) | Staff icon on the card |
| `staff_3` | Staff Lv3 | การ์ดไม้เท้า Lv3 | Blast radius +30% (`card.staff.3.value`) | same |
| `staff_4` | Staff Lv4 | การ์ดไม้เท้า Lv4 | Attack speed +25% (`card.staff.4.value`) | same |
| `staff_5` | Staff Lv5 | การ์ดไม้เท้า Lv5 | Burn: 25% of hit damage per second for 2 s (`card.staff.5.value`) | same |
| `whip_2` | Vine Whip Lv2 | การ์ดแส้เถาวัลย์ Lv2 | Damage +20% (`card.whip.2.value`) | Whip icon on the card |
| `whip_3` | Vine Whip Lv3 | การ์ดแส้เถาวัลย์ Lv3 | Reach +25% (`card.whip.3.value`) | same |
| `whip_4` | Vine Whip Lv4 | การ์ดแส้เถาวัลย์ Lv4 | Lifesteal 3% of damage dealt (`card.whip.4.value`) | same |
| `whip_5` | Vine Whip Lv5 | การ์ดแส้เถาวัลย์ Lv5 | Strikes front and back at once (`card.whip.5.value`) | same |

Today these cards show the weapon's item icon, not their own art. The card name is "<weapon> Lv<n> card" (`shop.offer_card`) and the line under it is the effect (`card.<weapon>.<n>`).

## 3. Shrine blessings (Room Twist "Shrine", pick 1 of 3, lasts `twist.shrine.rooms` rooms)

| id | EN | TH | Effect | Icon today |
|---|---|---|---|---|
| `damage` | DAMAGE +15% | พลังโจมตี +15% | All weapons deal more damage (`twist.shrine.bonus`) | `passive_damage.png` (72 px) |
| `move_speed` | MOVE SPEED +15% | ความเร็วเดิน +15% | You walk faster | `passive_move_speed.png` |
| `attack_speed` | ATTACK SPEED +15% | ความเร็วโจมตี +15% | All weapons attack faster | `passive_attack_speed.png` |

## 4. Charm and other shop offers

| id | EN | TH | Effect | Icon today |
|---|---|---|---|---|
| `charm` | Fortune Charm | เครื่องรางนำโชค | +10 Gold on the next Treasure claim (`shop.charm_bonus`), 30 Gold (`shop.charm_price`) | `reward_gold.png` (38 px) in the shop |
| `heal` | Heal | ฟื้นฟู | Restore HP (`shop.heal_amount`) | `reward_heal.png` |
| `flask` | Flask | ขวดยา | One more healing flask | `reward_heal.png` |

## 5. Boss Rush pick (v0.8.5, between bosses)

| id | EN | TH | Effect | Icon today |
|---|---|---|---|---|
| `rush_heal` | HEAL 35% MAX HP | ฟื้นฟู 35% ของ HP สูงสุด | Heal (`mode.boss_rush.heal`) | `reward_heal.png` |
| `rush_upgrade` | UPGRADE CARD | การ์ดอัปเกรด | Pick 1 of 3 weapon upgrade cards | `reward_upgrade_card.png` |
| `rush_weapon` | NEW WEAPON (PICK 1 OF 3) | อาวุธใหม่ (เลือก 1 จาก 3) | Pick 1 of 3 weapons at boss rarity | `reward_weapon.png` |

## Suggested commission

- 8 passive icons (section 1) at 96×96 (shown at 38–88 px), same style as the Batch 6 icons.
- 16 weapon-card icons (section 2) at 96×96, or 4 weapon frames × 4 effect badges (damage, area/reach, speed, special) if one set per weapon is easier.
- 1 charm icon at 96×96 (it shares the gold icon today).

## Update v0.8.5c (Batch 14)

The Batch 14 icons in `assets/ui/skin/cards/` now replace the "Icon today" column: `passive_<id>.png` for section 1 and the Shrine, `card_<weapon>_<n>.png` for section 2, `charm.png` for the Fortune Charm, `flask.png` for the shop flask and the Boss Rush heal pick. The old icons stay as the fallback.
