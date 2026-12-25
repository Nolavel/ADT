# Tower shells, 2026-12-25

The same square windows ran across every scale. A clearer wall needs a foot with
doors, a readable equipment storey and a roof. More triangles alone made the
city costlier. We kept the baked openings, shared one surface across streaming
states, dropped small details with distance and let opaque cores hide geometry.
Removing the middle ring and buried caps from the straight piles also helps
where little is hidden.

Godot 4.8 Forward+, Vulkan llvmpipe, 1152 × 648, vertical FOV 64°, far 11000.
Compare main at `50af2a4` and the fitted skin. Visible viewport counters after
84 physics steps per position and five forced draws. The player is hidden at
the camera. Traffic and crowd timing can vary between runs. Counts include the
rest of the scene. The captures precede the
roof collision and the Manifold clearance fix. The first layout cleared all
74 flight openings but WayChecker flagged 56 intersections on the Manifold,
including duplicates across streaming states. Main-wall trim now projects
at most 18 cm. That alone still left 48 findings. Each mesh reports only its
first collision, and both the narrower upper wall and technical floors have
walks. Break the trim at both local elevations in every LOD. Re-run `godot --headless --script res://tools/way_planner/check_ways_cli.gd`
after any change in relief, even if the wall colliders stayed put.

| Camera → target in metres | Hour | Draw calls before → after | Primitives before → after |
| --- | ---: | ---: | ---: |
| (1636,84.4,150) → (1560,135,300) | 13 | 513 → 517 | 506314 → 483594 |
| (1845,172,265) → (1548,190,103) | 16.2 | 726 → 500 | 658974 → 566710 |
| (925,1290,1550) → (-50,1200,50) | 15.4 | 860 → 681 | 637018 → 535252 |
| (1845,172,265) → (1548,190,103) | 21 | 726 → 490 | 658974 → 562924 |

An intermediate test froze each view and switched occlusion on and off. The
open deck submitted 526 calls either way. Between towers it submitted 500
with culling and 754 without. The two image pairs matched pixel for pixel.
This measures submission, not hardware frame time. Culling uses CPU time.
Check CPU and GPU timing on hardware with `tools/render_probe/frame_cost_cli.gd`
before drawing conclusions about FPS. Also fly through a tower and skim its
edge to check for disappearing traffic.
