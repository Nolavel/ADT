# Startup and frame cost on the low-end target: what was measured on a real laptop

**Invariant this belongs to:** `CLAUDE.md` — Hard constraints, "Renderer:
Forward+" (performance target: low-end integrated graphics at ~55 FPS).

## The machine

The first measurement on hardware at the bottom of the target, 2026-12-30, Godot
4.8 stable, `main` at `1d34e9e`:

- **CPU Intel Core i3-7020U** — 2 cores / 4 threads, 2.3 GHz, **no turbo**.
  `WorkerThreadPool: 4 threads, 1 max low-priority`.
- **GPU Intel HD Graphics 620**, integrated, Vulkan 1.3.215.
- Windows 10, mains power, "High performance" plan.

**On this machine the project is CPU-bound, not GPU-bound.** Everything below is
the cost of building and loading the world on two slow cores.

## What a launch costs

`--verbose --quit-after N`, each output line stamped with wall time. This was the
first run, with the pipeline cache cold after the 4.8 upgrade
(`Invalid Vulkan pipelines cache header`):

| Wall time | Phase | Cost |
|---|---|---|
| 0–4 s | Engine, Vulkan, audio | ~4 s |
| 4–17 s | Synchronous load of `world.tscn`: ~1 150 resources, mostly `assets/people`, `data/ways`, `vfx/shaders` | **~13 s** |
| 20–38 s | **Runtime LOD generation: 1 657 meshes** (`Copies.get_coarser()` → `ImporterMesh.generate_lods()`) | **~18 s** |
| 40–45 s | `CrowdSystem` (538 venues), `StreamingSystems` (321 blocks) | ~5 s |
| 46–59 s | Initial streaming: queue `SATURATED queue_size=16`, a block takes 7.6 s on average and 13.5 s at worst to activate | ~13 s |

**About a minute before the world can be played. After that, 1 200 frames took
~380 s: roughly 3 FPS in game**, against the ~55 FPS target.

## What turned out false: "the runtime LODs are the main cost"

They were the most visible phase, so the first hypothesis was that they were the
whole problem. Tested by making `Copies.get_coarser()` return an empty dictionary
(temporary, reverted). There were two runs of 200 frames each with a warm pipeline
cache and the editor open:

| Milestone | With LOD | Without LOD | Δ |
|---|---|---|---|
| Engine up | 5.2 s | 6.1 s | noise |
| `player.gd` loaded | 86 s | 74 s | **−12 s** |
| `StreamingSystems` cells ready | 96 s | 90 s | −6 s |
| Last initial block activated | 126 s | 115 s | **−11 s** |
| Mean streaming latency per block | 23.8 s | 18.2 s | −5.6 s |
| `LOD Generation` lines | 1 657 | 0 | — |

**Runtime LOD generation costs ~10–12 s, under 10 % of the launch.** It is real
and worth removing. LODs could be baked to disk once instead of regenerated on
every boot. But **it is not the main cost**, and turning LODs off is not a fix:
the far city is then drawn at full detail.

## Why the numbers are noisy

The two comparison runs were **2–3× slower than the first** (engine up in 5–6 s
against 3.5 s) with no visible background CPU consumer. The likely causes are
thermal throttling of the laptop and the editor running alongside. **A single run
on this class of machine is not a measurement.** Compare milestones across
repeated runs with the editor closed. Never compare one total wall time.

## Where the time actually goes, in order

1. **Main-thread load of `world.tscn`**: people (`assets/people`) and ways
   (`data/ways`) are loaded synchronously before the first frame.
2. **Initial streaming**: the load queue saturates at 16 and blocks arrive
   18–24 s late on two cores.
3. **Runtime LOD generation** — ~10 s, removable by baking.
4. **In-game frame cost** (~3 FPS): not yet broken down.
   `godot --path . -s res://tools/render_probe/frame_cost_cli.gd` is the tool for
   it, and it has not yet been run on this machine.

## How to reproduce

```powershell
$sw = [Diagnostics.Stopwatch]::StartNew()
& Godot_v4.8-stable_win64_console.exe --path . --verbose --quit-after 200 2>&1 |
  ForEach-Object { "{0,7:N0}ms  {1}" -f $sw.ElapsedMilliseconds, $_ } | Out-File run.log
```

The milestone lines to grep for: `CORE API HASH`, `[StreamingSystems] … Ready`,
`LOD Generation`, `Completed load for: 'res://player/player.gd'`,
`[CrowdSystem] Ready`, `[StreamingSystems] Cells`, the last
`[StreamingSystems][DEBUG] activated … latency=`.

Also seen in the same logs: `ERROR: Cannot get path of node as it is not in a
scene tree` repeats on quit. Its source has not been found yet.
