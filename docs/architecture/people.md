# People: bodies, clothes, movements

What a person is made of, the player included. Which role looks like whom:
`docs/npc_archetypes.md`. Where the crowd is and what it does: `crowd.md`. Whose work this is
built from: `docs/CREDITS.md`.

## The pieces

| Resource | What it says | How many |
|---|---|---|
| `PersonFrame` (`assets/people/man.res`, `woman.res`) | how long the bones are, the skin all meshes share, the movements | 2 |
| `PersonLook` (`data/people/`) | a mesh in its clothes, its picture, which part of that is cloth, two coarser meshes for the crowd | 24 |
| `PersonDye` (inside an archetype) | three colours: upper garment, lower one, accent | as many as one likes |
| `PersonManner` (`data/people/manners/`) | for every `Posture` a list of movements | 7 |
| `PersonClothes`, `PersonOutfit` (`core/people/`) | clothes as a thing that goes from one to another, and the look of one in the clothes of another (`clothes.md`) | made while the game runs |
| `CrowdMoves` (`assets/people/*_crowd.res`) | the movements the manners name, as textures, for people without bones | 2 |

- **There are two skeletons and no third.** Whoever is a man hangs on one, whoever is a woman on
  the other. So a movement is made twice, not once a person, and any look can be put on any body
  while the game runs. A model with other bones is a new `PersonFrame` or it is not used.
- **Bones are Godot's humanoid profile**, in its order, called `GeneralSkeleton`. There is no
  second skeleton behind it and nothing is retargeted at runtime.
- **Cloth is grey in the picture and dyed by the shader** (`vfx/shaders/person.gdshader`,
  instance uniforms). One material a look. A new colour is three swatches in an archetype.
- **Movements are called the same for both frames**: `own/walk_easy` is a man's walk on a man.
  `all/…` is what is the same for both: fights, weapons, ladders.
- **Each person has their movements for good**: `PersonManner.get_move(posture, who)` picks by a
  number of their own. Two of a role walk differently; met again, one is known by the walk.

## `PersonRig` (`core/people/person_rig.tscn`)

The body in `player.tscn` and `npc.tscn`, an instance of one scene. `wear(look, dye)` makes
somebody else of it, nothing is created or freed. Scripts ask it for `skeleton`, `animations`,
`body`, `head`, `votive`, `right_grip`, `left_grip`, `look_at_modifier`, `get_pace(clip)` and
never by a path into it.

## Moving

- **Feet do not slide because a clip knows its pace.** `make_moves.gd` measures how fast the
  standing foot goes and leaves it in the metadata (`PersonMoves.get_pace`, in hips a second).
  Whoever plays a walk plays it as fast as the ground passes. A citizen walks at the pace of
  their own walk in the first place.
- Where a clip goes as a whole is on the bone `Root`, and nobody uses it: the body moves, the clip
  follows (`root_motion_track` swallows it).
- **NPCs**: one movement at a time and a soft change to the next, `NPCAnimationComponent`. It goes
  by what the body really does. It turns on the spot in steps, sits down and gets up, stands
  differently every half a minute.
- **The player**: an `AnimationTree` built in code, `PlayerAnimationComponent`, its header says how.
  Five gaits in step with each other; `cadence` plays them. No clip runs sideways or backwards
  with a gun: `StridePose` turns the legs under the chest, and the arms are a layer on top.
- **What a movement holds is put into the hand** (`PersonProps`: a pouch, a cup, a slate), or it is a mime.
  A clip that needs something else gets it there first or is not used.
- Gestures say from which part of a clip to which and how many seconds it takes. The seconds are
  the game's: `player.gd` gives movement back by them.

Modifiers on the skeleton, in this order:

1. `StridePose` (player): legs where one goes, chest where one looks, the lean of Q and E, and
   with a gun the slope of the line to the target.
2. `LookAt`: the head.
3. `SitPose` (whoever has sat): hips to the height of the seat, feet to the floor, palms onto
   `Seats.hands` if there is something to hold. Where the arms are too short for that the back comes
   forward by what they lack, so a wheel may stand anywhere within a lean.

## Adding

- **A colour**: a `PersonDye` in the archetype's `dyes`. No tools.
- **A person**: a line under `looks` in `tools/people_kit/people.json`, then
  `fetch.py`, `make_looks.gd`, `paint_looks.py`, `bake_crowd_moves.gd`, an import; then their name
  in an archetype's `looks` or `looks_of_machines`.
- **A movement**: a line under `moves` (a man's, a woman's) or `common`, then `make_moves.gd`; then
  its name in a manner, then `bake_crowd_moves.gd`.
- The sources are 1.5 GB and not in the repository. `fetch.py` takes them from two repositories at
  one commit each. Built again from them the files come out the same to the byte.

## Traps

- **After a manner changes, bake the crowd again**, or people stand still from afar and move near.
- `make_looks.gd` writes the frames anew, without `crowd`. The baker puts it back, so it goes last.
- A new `class_name` has to be imported before a tool that saves such a resource runs.
- Fingers hold what the clip holds. A long gun sits by `HeldFit`, and both hands are on it only in
  clips made for one.

## Numbers (4-core build machine, 2026-12-25, against the body before)

The busiest platform, 24 bodies and about 280 pictures: one step of the headless loop 6.0 to 6.6 ms
(6.4 to 7.6), 548 draw calls (510), 0.72 M triangles (0.59). A person is 7,000 to 9,000 triangles (26,000), a picture 1,300 near the
player and 330 far from them. Texture memory 117 MB (84). In the repository 19 MB, 24 people and
277 movements. The time of a frame on a real GPU is Stan's to measure.
