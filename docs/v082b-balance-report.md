# v0.8.2b balance bot report (0.8.2-alpha.2, model, not tuned)

Generated 2026-11-27 with `--script res://tools/v082_balance_bot.gd` on the v0.8.2b rules (combat rooms x2.5 with the room's own reward divider, elite x4, Hardcore x1.5 / x1.4 / player x0.8 with the first-rooms ramp, no Shop rooms; the bot buys a flask at the path-screen shop when it holds fewer than 2). Room Twists, the dash slide, the stick dead zone and spawn markers are NOT modelled. REPORT ONLY: no value was tuned from it. The 0.8.2-alpha.1 numbers for comparison are in `docs/v082-balance-report.md` (Normal win 0.8%, Hardcore 0%, Endless median room 2).

Seeded bot runs through the real run rules; the fight is a MODEL (INFERRED): uptime 0.55, multi-hit 1.4, hit chance 0.085 (bosses 0.30), flask below 35% HP. Targets for later tuning: Normal win 50-70%, run 5-8 min. No values were changed.

| Mode | Runs | Win rate | Median run (min) | p10-p90 (min) | Median room reached | Avg grade | Flasks used / run | Median fight (s) |
|---|---|---|---|---|---|---|---|---|
| Normal on 0.8.1 rules (calibration) | 60 | 100.0% | 2.81 | 2.70-2.99 | 12 | S (3.89) | 0.00 | 1.7 |
| Normal | 120 | 43.3% | 2.07 | 1.22-3.54 | 5 | B (1.99) | 3.13 | 5.8 |
| Hardcore | 120 | 0.8% | 0.98 | 0.50-1.94 | 2 | D (0.31) | 1.76 | 16.9 |
| Endless | 60 | 0.0% | 2.18 | 1.25-6.98 | 6 | B (1.98) | 4.18 | 6.4 |

Grade share: normal {"A":0.124,"B":0.124,"C":0.137,"D":0.306,"S":0.309}, hardcore {"A":0.0,"B":0.019,"C":0.075,"D":0.856,"S":0.05}, endless {"A":0.123,"B":0.146,"C":0.115,"D":0.316,"S":0.3}

## Endless tiers (boss every 10 rooms)

| Tier | Runs reaching its boss | Boss beaten | Flag |
|---|---|---|---|
| 0 | 18 | 100% |  |
| 1 | 8 | 100% |  |
| 2 | 2 | 100% |  |

