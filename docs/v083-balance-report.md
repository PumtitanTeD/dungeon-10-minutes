# v0.8.3 balance report (0.8.3-alpha.1, model, report only)

Generated 2026-11-27 with `--script res://tools/v082_balance_bot.gd` (output `builds/v083-balance/report.md`). Boss rooms now use the per-skill boss model in `tools/boss_fight_model.gd` (INFERRED).

**Boss HP retune (owner 0.8.3: Mini about 25 s, Final about 45 s in Normal, from the bot DPS model, pooled over all four themes):**

| Boss | Old HP | New boss.<id>.hp | Median Normal fight now |
|---|---|---|---|
| Mini Bosses (stone_guardian, arcane_bishop, steam_juggernaut, grove_warden) | 145 | 1250 | 25.0 s (pooled, 59 fights) |
| Final Bosses (temple_colossus, astral_nexus, forge_lord, elder_treant) | 240 | 6930 | 45.8 s (pooled, 45 fights) |

Before 0.8.3 (docs/v082b-balance-report.md): Normal win 43.3%, Hardcore 0.8%, Endless tier 1 boss beaten 100%. With the longer boss fights: Normal win 20.0%, Hardcore 0%, Endless tier 1 boss beaten 17% (6 runs). No other value was tuned.


Seeded bot runs through the real run rules; the fight is a MODEL (INFERRED): uptime 0.55, multi-hit 1.4, hit chance 0.085, flask below 35% HP. Boss rooms use the v0.8.3 per-skill model (tools/boss_fight_model.gd). Targets for later tuning: Normal win 50-70%, run 5-8 min.

| Mode | Runs | Win rate | Median run (min) | p10-p90 (min) | Median room reached | Avg grade | Flasks used / run | Median fight (s) |
|---|---|---|---|---|---|---|---|---|
| Normal on 0.8.1 rules (calibration) | 60 | 75.0% | 3.65 | 3.40-4.09 | 12 | S (3.58) | 0.45 | 2.1 |
| Normal | 120 | 20.0% | 2.12 | 1.22-5.02 | 5 | B (1.67) | 3.80 | 9.3 |
| Hardcore | 120 | 0.0% | 0.98 | 0.50-1.94 | 2 | D (0.21) | 1.73 | 16.9 |
| Endless | 60 | 0.0% | 2.18 | 1.25-6.05 | 6 | B (1.66) | 4.23 | 9.1 |

Grade share: normal {"A":0.092,"B":0.146,"C":0.149,"D":0.375,"S":0.239}, hardcore {"A":0.0,"B":0.02,"C":0.065,"D":0.889,"S":0.026}, endless {"A":0.105,"B":0.166,"C":0.142,"D":0.37,"S":0.217}

## Endless tiers (boss every 10 rooms)

| Tier | Runs reaching its boss | Boss beaten | Flag |
|---|---|---|---|
| 0 | 18 | 100% |  |
| 1 | 6 | 17% |  |

## Bosses (v0.8.3 skill model)

HP for target = the boss.<id>.hp that makes this fight last the owner's target (Mini 25 s, Final 45 s) at the bot's DPS when it arrives (median). Full-HP survival = 20 trials per Mini Boss fight reached, starting at full HP with no flasks.

- Pooled Normal mini: 59 fights, median fight 25.0 s, HP for the 25 s target: **1250**
- Pooled Normal final: 45 fights, median fight 45.8 s, HP for the 45 s target: **6934**

| Boss | Mode | Fights | Median fight (s) | boss.<id>.hp now | HP for target | Full-HP survival |
|---|---|---|---|---|---|---|
| stone_guardian | normal_081 | 12 | 14.7 | 1250 | 2298 | 100% |
| stone_guardian | normal | 11 | 28.4 | 1250 | 1101 | 100% |
| stone_guardian | hardcore | 1 | 100.8 | 1250 | 310 | 30% |
| stone_guardian | endless | 2 | 18.7 | 1250 | 3204 | 100% |
| arcane_bishop | normal_081 | 17 | 12.4 | 1250 | 2527 | 100% |
| arcane_bishop | normal | 13 | 20.3 | 1250 | 1536 | 100% |
| arcane_bishop | hardcore | 1 | 59.9 | 1250 | 522 | 50% |
| arcane_bishop | endless | 7 | 9.5 | 1250 | 3290 | 100% |
| steam_juggernaut | normal_081 | 20 | 12.7 | 1250 | 2501 | 100% |
| steam_juggernaut | normal | 22 | 26.4 | 1250 | 1321 | 100% |
| steam_juggernaut | hardcore | 1 | 43.7 | 1250 | 715 | 75% |
| steam_juggernaut | endless | 3 | 6.0 | 1250 | 5185 | 100% |
| grove_warden | normal_081 | 11 | 12.2 | 1250 | 2557 | 100% |
| grove_warden | normal | 13 | 27.5 | 1250 | 1134 | 100% |
| grove_warden | endless | 6 | 17.8 | 1250 | 2052 | 100% |
| temple_colossus | normal_081 | 19 | 38.5 | 6930 | 8109 | - |
| temple_colossus | normal | 15 | 45.8 | 6930 | 6804 | - |
| temple_colossus | endless | 1 | 45.8 | 6930 | 6809 | - |
| astral_nexus | normal_081 | 11 | 34.6 | 6930 | 9002 | - |
| astral_nexus | normal | 12 | 55.3 | 6930 | 6038 | - |
| astral_nexus | endless | 2 | 67.9 | 6930 | 6656 | - |
| forge_lord | normal_081 | 12 | 42.5 | 6930 | 7551 | - |
| forge_lord | normal | 9 | 45.8 | 6930 | 6813 | - |
| forge_lord | endless | 1 | 47.7 | 6930 | 6539 | - |
| elder_treant | normal_081 | 17 | 37.8 | 6930 | 8253 | - |
| elder_treant | normal | 9 | 43.7 | 6930 | 7319 | - |
| elder_treant | endless | 2 | 56.0 | 6930 | 6838 | - |

