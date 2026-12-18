# v0.8.2 balance bot report

Seeded bot runs through the real run rules; the fight is a MODEL (INFERRED): uptime 0.55, multi-hit 1.4, hit chance 0.085 (bosses 0.30), flask below 35% HP. Targets for later tuning: Normal win 50-70%, run 5-8 min. No values were changed.

| Mode | Runs | Win rate | Median run (min) | p10-p90 (min) | Median room reached | Avg grade | Flasks used / run | Median fight (s) |
|---|---|---|---|---|---|---|---|---|
| Normal on 0.8.1 rules (calibration) | 60 | 100.0% | 2.79 | 2.71-2.92 | 12 | S (3.83) | 0.02 | 1.9 |
| Normal | 120 | 0.8% | 1.21 | 0.52-1.82 | 3 | C (0.52) | 1.56 | 18.2 |
| Hardcore | 120 | 0.0% | 1.00 | 1.00-1.00 | 1 | D (0.00) | 0.31 | 46.9 |
| Endless | 60 | 0.0% | 0.99 | 0.52-1.73 | 2 | D (0.37) | 1.63 | 18.2 |

Grade share: normal {"A":0.041,"B":0.068,"C":0.02,"D":0.81,"S":0.061}, hardcore {"A":0.0,"B":0.0,"C":0.0,"D":0.0,"S":0.0}, endless {"A":0.057,"B":0.057,"C":0.029,"D":0.843,"S":0.014}

## Endless tiers (boss every 10 rooms)

| Tier | Runs reaching its boss | Boss beaten | Flag |
|---|---|---|---|
| 0 | 0 | - | **win chance 0: no run reached the first boss (room 10)** |

## What this says (INFERRED, the fight is a model)

- **No value was tuned.** The owner asked for a report only.
- The bot plays through the real run rules, but its fights are a model with assumed numbers (uptime, enemies hit per attack, chance an attack hits it). Those assumptions decide the win rate.
- **Calibration:** the same bot on the 0.8.1 rules wins 100% of runs in about 2.8 minutes with 2-second fights. So under this model 0.8.1 was far too easy.
- **v0.8.2 defaults:** the bot wins about 1% in Normal and dies around room 3. Rooms with 12-32 enemies take about 18 s, and up to 6 attackers at once wear down 100 HP faster than 2 flasks can refill it. Hardcore runs end in room 1, and no Endless run reaches the first boss (room 10), so every Endless tier is flagged as win chance 0.
- The truth for a real player is between these two. Tester data (win rate, run time, room reached, hits per room) should decide the tuning, not this bot.
- Likely first levers when tuning (all in `config/tuning.csv`): `spawn.count_mult` / `spawn.alive_mult`, `ai.attack_tokens`, `heal.flask_count`, `clock.hp_per_stage`, `grade.par.*`.
- Targets for later tuning: Normal win 50-70%, run 5-8 min.

Run it again with `--headless --path . --script res://tools/v082_balance_bot.gd` (output `builds/v082-balance/report.md`).

