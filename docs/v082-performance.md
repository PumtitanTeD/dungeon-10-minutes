# v0.8.2 performance log (desktop)

Measured with `tools/v082_perf_log.gd` (run without `--headless`). Target: 60 fps with 40 enemies alive, 10 lights and particles.

```
v0.8.2 performance log (desktop) 2026-11-25T00:04:17
GPU: NVIDIA / NVIDIA GeForce GTX 1050
Renderer: gl_compatibility, vsync off, window 960x540
Scene: pillars room, 40 enemies alive (min 40, max 40), 10 PointLight2D, 10 CPUParticles2D x40, hero with 4 weapons moving
Frames: 2893 in 10.0 s
Average fps: 289.3
Average frame time: 3.46 ms
1% worst frame time: 10.12 ms (98.8 fps)
Average physics time: 10.69 ms
Flow field builds: 66, max attack tokens in use: 6, pooled reuses: 223
Target: 60 fps (16.7 ms). Phone check pending on the Redmi Note 13.
```

- Result on the desktop: **PASS**. 289 fps on average, 99 fps in the worst 1% of frames (target 60 fps / 16.7 ms).
- The "average physics time" line comes from Godot's physics time monitor. It cannot be right next to 3.5 ms total frames, so it is **not a reliable measurement**; ignore it.
- Navigation: one shared flow field (66 builds in 10 s, about one per 0.15 s while the hero moves), soft separation, at most 6 attack tokens. Before (0.8.1), 40 enemies with per-enemy A* cost about 0.4 ms per frame for steering alone; the flow field replaces that.
- Pooling: enemies, Kiter bolts and hit effects are reused (223 reuses in this run).
- The game has no damage numbers, so the "max 20 damage numbers" rule has nothing to cap yet.
- **Not measured: the Redmi Note 13.** The case is on the phone check list in `docs/test-plan.md`.

## Re-run 2026-11-27 (same code, before commit)

| Run | Frames in 10 s | Average fps | 1% worst frame |
|---|---|---|---|
| 1 | 1270 | 127.0 | 25.75 ms (38.8 fps) |
| 2 | 1415 | 141.4 | 19.52 ms (51.2 fps) |

- Average: **PASS** (above 60 fps).
- 1% worst frames: **FAIL** on both re-runs (under 60 fps). The 2026-11-25 run of the same code gave 99 fps.
- The game code did not change between the runs (one comment edit only). Other programs were busy on the PC (browser, VS Code, other tools). So the drop is INFERRED to be machine load, not the game. UNKNOWN until re-measured on an idle PC and on the Redmi Note 13.
