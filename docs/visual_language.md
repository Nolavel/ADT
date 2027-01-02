# Visual language

How the game **looks and states things**, as opposed to how it works. This
document is for whoever draws, animates or art-directs Blackrock; the
implementation of everything described here lives in `CLAUDE.md` and in the
file headers, and is deliberately not repeated.

> Как игра выглядит и как она проговаривает события. Документ для художника
> и аниматора, а не для программиста.

---

## 1. The frame: comic, and noir, at once

Blackrock is presented as an **80s–90s comic book**. That is a frame around
the noir, not a replacement for it. The two agree more than they differ, and
where they touch, the comic sharpens what noir already wanted:

| | Noir asks for | The comic frame gives it |
|---|---|---|
| Light | High contrast, few sources | Flat blacks, hard edges, no soft midtones |
| Shadow | Hard, directional, dramatic | Shadow as shape, readable as silhouette |
| Explanation | None — the city does not explain itself | One large detail instead of a paragraph |
| Emphasis | Withheld, then sudden | The panel gets loud exactly once, then quiet |

The shared method is the important one: **a big detail instead of an
explanation.** A comic panel does not tell you a man is frightened; it draws
his hands. Blackrock does the same, and the onomatopoeia below is the one
place where the panel is allowed to make a sound about it.

This is not a pastiche of superhero comics. The register is closer to crime
and European album work of the period: heavy ink, restrained palette, and a
page that is legible at a glance.

---

## 2. Onomatopoeia is the voice of the panel, not the voice of the author

A floating word — `THUD`, `RUN`, `CALL` — is the frame registering that
something happened. It is not narration, not a hint, and not a feeling
handed to the player.

**It names the event. It never advises.**

| Allowed | Not allowed |
|---|---|
| `THUD` — a body hit the ground | `HE'S DOWN` — narrating for the player |
| `CALL` — someone is reporting | `RUN NOW` — instructing the player |
| `?` — an NPC did not understand | `SUSPICIOUS` — labelling a state |
| `…` — nothing was said | `TENSE` — assigning an emotion |

This is what keeps the device consistent with `core_loop.md`'s standing
rule that **the city does not explain itself**. A word that registers an
event adds no information the player could not have seen; a word that
interprets one is a HUD in disguise.

Tone: short, capitalised, no exclamation marks. English, like everything
else written in this repository.

---

## 3. The rule: a word marks an EVENT, never a STATE

This is a rule, not a preference.

**Events** — the word is allowed:
a punch lands, a body falls, someone dies, a witness starts reporting, a
report goes out, the player is hurt, the player runs out of breath, the
player raises his fists.

**States** — the word is forbidden:
walking, standing, watching, patrolling, being alert, being wounded, being
in COMBAT.

The reason is arithmetic, not taste. States are true for seconds or minutes
and would re-fire for as long as they hold; a screen that always has words
on it has no emphasis left to spend, and the device dies. The comic frame
gets loud once and then shuts up — that is exactly what makes the loud
moment mean something.

The practical consequence for anyone adding an effect: hook the **edge**,
the frame the thing changed, never a per-frame reading. A state that has
just been entered is an event; the same state, still holding, is not.

---

## 4. The gates are part of the language, not just optimisation

Two limits look like performance work and are actually art direction:

- **Distance gate** — an event further than its own radius from the player
  produces no word at all. A brawl fifty metres down the street is not this
  panel's subject. It happened; the frame simply is not about it.
- **Ceiling on simultaneous words** — a fixed maximum of words alive at
  once. A page with eight sound effects on it is a page with none.

Both exist so the frame keeps a subject. Raising them "because the system
can handle it" is a change to the visual language and needs the same
argument any other art-direction change would.

---

## 5. Sound is a separate layer

The comic word is **visual**. A future audio pass may key off the same event
identifiers — that is a convenience, not a coupling — but the effect
definition stays visual and **must never grow a sound field**. That rule is
about the DATA and does not soften below: `ComicEffectDef` gains no
`AudioStream`, no bus name, no volume. The two layers meet on an event id and
nowhere else.

A drawn `THUD` and a heard thud are two different statements about the same
event, and the game may well want one without the other.

### Which words survive audio — decided 2026-09-04 (Stan)

`work_plan_2026-09.md`'s Out-of-plan Sound entry makes this a prerequisite:
`ComicEffectSystem` currently stands in for sound, so once audio exists every
word is either duplication or reinforcement, **and that is a decision rather
than a consequence**. The decision is **reinforcement**, and it splits the
current thirteen effects three ways.

**Both — the word and the sound.** Events with a real physical noise that the
word is presently standing in for. The word survives because a comic page gets
loud on purpose; the sound arrives underneath it, not instead of it.
`npc_hit`, `npc_knockdown`, `npc_death`, `player_hurt`, `player_death`.

**Word only.** Events that make no noise at all. A drawn word is the ONLY way
these can be stated, which is exactly why they were drawn first.
`npc_swing_noticed` (someone noticed), `npc_freeze`, `npc_flee`,
`player_combat`, `player_spent`, `player_winded`. Giving any of these a sound
would be inventing a noise the world does not make.

**Word plus a sound that is already someone else's.** `npc_call` and
`npc_transmit` are the Votive speaking. The transmission has a visible layer
already (§6, the projector) and will have an audible one; the comic word marks
the MOMENT it starts, which neither of the other two do.

**The gates do not loosen because sound arrived.** §4's distance, count and
cooldown limits are what keep the page readable, and "a page with eight sound
effects on it is a page with none" is the same arithmetic whether the effects
are drawn or heard. Audio inherits those gates; it does not get its own,
looser set.

**It has arrived** (2026-12-25, `docs/architecture/sound.md`), and keeps to this: the
word and the sound of one event go out through the same gates, under the same name.

**Decided there and not here:** sounds with no word at all — footsteps,
the carbine's report, ambience per stratum. They need no comic effect and must
never be given one to "keep the systems symmetrical"; they belong to the audio
design pass `planned_scope.md` names, not to this document.

---

## 6. The words are data

Every event's word pool, emphasis and radius is a resource under
`data/comic_effects/`, one file per event, gathered by a catalog. How it is
drawn — colour, type, border, timing — is a second resource under
`data/comic_effects/profiles/`, shared by a whole class of events (§7).

This is deliberate and load-bearing for this document's purpose: **the
vocabulary is expected to grow, and growing it is not a programming task.**
Editing a word list, retuning a colour, adding an event — all of it is done
in the inspector.

Current events, and the character each pool is written to:

| Event | Character |
|---|---|
| `npc_knockdown` | Dull, heavy — weight arriving |
| `npc_hit` | Short, an exhalation |
| `npc_death` | Quiet, nearly empty. **Kept deliberately small** — the silence works by scarcity |
| `npc_freeze` | Confusion, a look that stopped |
| `npc_flee` | Panic, but brief |
| `npc_call` | A message going to the city |
| `npc_transmit` | The signal itself, leaving |
| `player_hurt` | The player's own breath, through teeth |
| `player_death` | Quiet, like the crowd's |
| `player_winded` | Out of wind, not out of fight |
| `player_spent` | Nothing left to spend |
| `player_combat` | Fists up. The statement, not the fight |
| `npc_inspects` | Somebody is asked for a ticket |
| `npc_lets_go` | And has one |
| `npc_throws_off` | And has none |
| `npc_fights` | Somebody comes at the one who struck them, or at a mark |
| `npc_robs` | And has what that one carried |
| `npc_photo` | A Votive has taken him |
| `npc_knows` | Somebody has seen that face on the air |
| `player_takes` | Brass out of somebody else's pocket |
| `player_finds_nothing` | An empty pocket |
| `player_hungry` | The stomach, once, when it has been too long |
| `player_tired` | A yawn, and a head that sinks |
| `player_eats` | Something hot out of a bowl |

---

## 7. The panel around the word

A word does not float on its own. It arrives on a small **panel**: a
near-black plate, a very faint print grid inside it, and an inked border that
is not quite straight. The panel is drawn, not textured — every one is built
from the same handful of numbers, so retuning the look is retuning data, the
same way the vocabulary is (§6).

**Why a panel at all.** Bare outlined text on a city street is competing with
whatever is behind it. A plate gives the word its own ground, which is what a
comic page does for a sound effect, and it lets the frame get loud once
(§1) without raising the type size.

**The panel has no tail.** A pointer aimed at whoever made the sound would
turn the plate into a speech bubble — the character's voice instead of the
frame's — and §2 is the whole reason that is wrong. The link to the source is
already made: the panel sits on it and rises from it. If a tail ever appears,
that rule went with it.

**Colour lives in the border and the outline, not in the fill.** A large
coloured rectangle reads as a UI tooltip, which is the one thing this device
must not look like. The plate stays near-black in every register.

**Four registers, not one per event.** A `ComicVisualProfile` is shared by a
whole class of events, so the panel says *what kind of thing this is* rather
than *which exact event fired*:

| Register | Border | Used by |
|---|---|---|
| `npc` | Hard rectangle, slight corner wander | Everything the crowd does |
| `player` | Eased corners, warmer ink | The player's own effort and stance |
| `player_hurt` | Skewed and broken, heavier ink | Damage to the player |
| `environment` | Thin, exact, no wander | The world and its machines — no consumer yet |

This is a deliberate reduction: the events used to carry thirteen separate
colours. Thirteen is a legend, and §8 is explicit that a legend the player
memorises is the thing to avoid. Four is a register — *whose noise is this* —
which is closer to how a page is inked than to how a HUD is coloured. It is
still the nearest this document comes to that line, and it is named here so
that the next person can argue with it rather than discover it.

**The panel is timed, not just faded.** It pops in fast with a small
overshoot, holds at full contrast while it is being read, then fades as it
drifts up. The old behaviour started fading on the first frame, which meant a
word was never at full contrast while anyone was actually reading it.

---

## 8. Where this sits in the rest of the look

The comic layer is one device among several, and it should read as part of
the same design rather than an effect bolted on:

- **BlackRock**, the project's custom display typeface (`docs/CREDITS.md`),
  is the poster-weight voice of the game's identity. The comic word belongs
  to that same voice — heavy, flat, legible at a glance — not to the HUD's
  functional type.
- **The Votive projection** is the other thing in the build that speaks
  without a UI: a lit plane at an NPC's head that says *this one is
  transmitting*, readable across a street, turning with the body. Same
  principle as a floating word — a visible fact, not an explanation.
- **Archetype readability** (`docs/npc_archetypes.md` §3) — silhouette,
  gait, attention, and population mix — is the primary channel by which the
  crowd is legible. Note carefully that the **flat placeholder colours are
  scaffolding, not the design** (§4 of that document is explicit about it):
  they are a legend the player memorises, which is the very thing §3 exists
  to avoid, and they are to be replaced by cut, pace and alertness. Do not
  build new visual decisions on top of them.
- **Comic words and archetype channels answer different questions.** The
  channels say *who this is*, continuously and without a word. The comic
  layer says *what just happened*, once. Neither should start doing the
  other's job.

---

## 9. This grows

The event set and the word pools are both expected to expand as the core
loop does — reactions to intent, surveillance, advertising, district-specific
behaviour all have moments that a panel might reasonably make a sound about.

What must not drift is section 3. Every new effect earns its place by
naming an event; the day the screen carries a running commentary, the device
is finished, and no amount of good words will bring it back.

---

## 10. UI & spatial affordances — accepted contract (2026-12-29)

Every menu, HUD element, and in-world prompt shares the comic-noir print
language above. **All agents implementing or modifying UI must follow these
rules:**

- **Palette (hard rule):** warm India-ink soot (`#050403` / `Color(0.018, 0.014, 0.010, 0.90–0.94)`),
  warm paper / bone (`#f0e3c7`), warm brass (`#dbb86b`, highlight `#f7de9e`),
  and dried brick-red (`#d13829`) for injury or destructive actions (`LEAVE CITY`,
  `RESET`, `QUIT`). **Never** use cold slate-blue cards (`#0b0d10`), rectangular
  `StyleBoxFlat` bordered panels/pills, or neon cyan (`#7ee3f2`).
- **Typography:**
  - `BlackRock` (`A–Z` uppercase Latin only — no digits, no `&`, no `/`, no Cyrillic)
    for display titles, borderless tabs, Toss/Revolver targets, and pure-ASCII object tags.
  - `SpecialElite` for labels, single-line hints, keybind tables, and mixed-symbol tags.
  - `AveriaLibre-Bold` for numeric ratios and units (`8 / 8 · 80`, `%`, `°`, `x`).
- **Surface & backdrop:** organic domain-warped FBM India-ink blots
  (`vfx/shaders/hud_ink_blot.gdshader`, `vfx/shaders/key_hints_blot.gdshader`)
  and the comic-noir shader canvas (`vfx/shaders/main_menu_noir.gdshader`).
  Pause and Settings **never** dim the viewport with a dark curtain — the live
  3D street, `camera_follow.gd` pullback, and `grain_effect.gd` vignette stay
  unobstructed.
- **Screen contracts:**
  - **Main HUD (`ui/hud/player_hud/`):** 2.5D perspective-tilted (`3d_perspective_2d.gdshader`)
    outer-shoulder ink blot, auto-mirrored on `[Z]`, dissolving to `0%` (`SubViewport`
    `UPDATE_DISABLED`) at rest; native `KeyHintsPanel` toggles on `[H]`.
  - **Pause (`ui/ingame_menu/`):** pure live-street 4-way Toss cross shifted clear of
    the player silhouette (`0.59`), dual-input (`ThreeDotsMorph` brass reticle medallion
    with heartbeat ripple + periodic shooting tracer & hover curved path guides + AAA
    `DragTargetButton` sheen/reticle hover + direct click + `Esc`).
  - **Settings (`ui/settings/`):** double-wash ink sheet right of the player, 4 `BlackRock`
    tabs (`SOUND · VIEW · VIDEO · CONTROLS`) with brass-wash active/hover plates, shared
    `VolumeRows` hairline slider / brass-spine choice grid (`menu_tick` on hover, clipped
    scrollable `VIDEO` and `CONTROLS` bodies), instant auto-save with live 3D preview, and
    wide bottom Toss `BACK · ••• · RESET` (`TOSS OR CLICK` medallion, periodic tracer, AAA hover).
  - **Main Menu (`ui/main_menu/`):** `main_menu_noir.gdshader` backdrop with damped mouse
    depth parallax, left `BlackRock` title on soft ink wash + tactile `RUN I–III` tabs
    and one featured `SaveDossierCard` (`448×136`) showing the real 16:9 last-sleep
    screenshot (`user://saves/slot_<N>.jpg`, rotated to `slot_<N>_bak.jpg` on overwrite)
    with stratum stamp, live `IrisRecords` holder name, day/clock, credit/coupons/incidents,
    and `LAST SLEEP · VERIFIED` / `BACKUP READY` status; center impulsive `ThreeDotsMorph`
    brass reticle medallion (`PULL OR CLICK` / `RELEASE TO FIRE`) firing a periodic kinetic
    tracer comet (`2.35 s`, instant on hover/turn) with socket bloom and curved multi-path
    guides into the right 6-chamber ink-brass `RevolverMenu` with layered AAA hover plates
    (soot wash, diagonal brass sheen, left spine, tightening corner reticles, and recoil flash).
  - **Inventory & Pockets (`ui/inventory/`) — hybrid 3D diegetic (accepted 2026-12-31):**
    live street, no pause, no 2D table. `[I]` unfurls a curved translucent 3D glass `VOTIVE //
    IRIS LEDGER` out of the hero's right-temple capsule via an optical fan (digital only: `EYE`,
    pack load, free pockets, `HEALTH` / `FOOD` / `REST`, stratum), and below it a physical 3D
    array of the real items (`held_mesh` or the `VendingMachine` miniatures) with hairline brass
    ticks and only `xN` pips. The focused item lifts forward into a brass corner bracket with ONE
    3D callout (`[LMB]` `EAT`/`DRINK`/`DRAW`/`HOLSTER`, `[R]`/`[RMB]` physical `DROP`); mouse
    hover or `WASD`/arrows. Ambient HUD is quieted while open; `0.00 ms` when closed; closes on
    `[I]` / `[Esc]` via `InputSystems.register_ui_overlay()`.
  - **Strata Map Atlas (`ui/strata_map/`):** centered wide double-wash torn-ink `STRATA ATLAS`
    over the live street (`[M]`, no pause freeze), 3 borderless `BlackRock` stratum tabs
    (`DOGGERLAND · MANIFOLD · GLARE`), clickable `0–4000 m` vertical altitude rail, real
    `WayMap`, muted `TubeMap`-harmonized `TubeSystem` arteries, `HoverMetroSystem` `M1`/`M2`/`M3`
    lines + live `MetroTrain` markers, `ShaftSystem` lift shafts, wheel zoom, drag pan, and
    `[Space]` recenter.
  - **Death Ink Screen & Autosave Seal (`ui/death_screen/`, `ui/hud/autosave_seal/`):**
    on `HealthComponent.died`, `vfx/shaders/death_ink_wash.gdshader` creeps inward from
    the viewport edges with a dried-brick hem behind one `BlackRock` word (`FLATLINE`) and
    a dual-input Toss bar (`LAST SAVE · ••• · LEAVE CITY`); on `SaveSystem.saved(slot)`,
    a textless bottom-right brass `ThreeDotsMorph` seal spins on a tiny soot puff for `~1.5 s`.
- **In-world interactivity & reticle (`ui/widgets/hold_prompt/`, `world/interactables/`, `ui/widgets/dynamic_cursor/`):**
  GTA-style spatial callout — a brass/paper pin dot locked directly onto the 3D object
  anchor (`Sprite3D.offset`, shared seamlessly with far `InteractiveVisualIndicator` via
  zero-frame `on_handoff_to_prompt()`), an angled brass leader stem extending clear of the
  object/hero, the tapered `[F]` shield on a torn-ink blot with perimeter brass hold-progress
  trace + `F → circle → dot` morph, and a **1–2 word factual caption** (`CARBINE`, `TAXI`,
  `COUPON > EYE`, `BROTH` — strictly naming the thing, never advising, per §2). `MouseCursorUI`
  reticle uses warm paper/brass with subtle dark ink under-stroke (zero cyan); `PlayerHUD`
  fires a dry-brush bristle splatter (`impact_pulse`) + damped recoil on injury; Toss and
  Revolver triggers fire a directional kick + brass burst.
- **Overlay & input ownership:** live-street overlays (`InventorySheet`, `QuickWheel`,
  `StrataMapAtlas`, `DeathScreen`) **never** touch `Input.mouse_mode` directly — they
  register via `InputSystems.register_ui_overlay()` so `InputSystems` stays the sole
  owner of cursor capture and `[Esc]` routing.
- **Elastic two-tier quick wheel (`ui/quick_wheel/quick_wheel.gd`):** quick tap `[Tab]`
  (`< 0.17 s`) keeps instant draw/holster; holding `[Tab]` opens a torn-ink watchmaker
  radial wheel over `0.25×` slow-mo (real-clock unscaled springs, `1.0` restored on
  commit/`[Esc]`/death/menu) with a `48`-tick compass dial, elastic fisheye Tier-1
  expansion (warm aged paper inversion + brass rim + procedural vector icons + live
  center-hub readout), and Tier-2 outer curved sub-action pills with warm amber-brass
  halo glow (`DRAW/RELOAD/HOLSTER`, packed `RATIONS`/`DRINKS` eaten directly on release,
  `HANDS`, `STANCE/SHOULDER`, `IRIS ID`).
- **Action event feed (`ui/hud/event_feed/event_feed.gd`):** up to `3` quiet bottom-left
  torn-ink strips (`hud_ink_blot.gdshader`, `3 px` brass/brick accent bar, `2.65 s` hold)
  driven purely by `InventoryComponent`, `IrisRecords`, and `NeedsComponent` signals
  (`+1 PACK`, `EYE -4`, `+12H FOOD`, `OVERWEIGHT`).
- **Unified `[X]` identity dossier (`ui/hud/identity_dossier/identity_dossier.gd`):** calm
  identity checks (`[X]`, world entry, `NewEyes`, `EyeLog` refusal, loans/pledges, and `Tips`)
  expand directly inside `PlayerHUD`'s torn India-ink blot — holder name (`BlackRock`), city
  standing line, optional notes + live green `Tips` directional needle, 1 px hairline rule,
  body gauges, needs, and `PurseReadout` (showing a slashed coral eye `FROZEN` when
  `knows_it_is_shut()`). During normal combat the dossier stays hidden so the blot stays compact.
- **Whom the city looks for** (`vfx/shaders/air_notice.gdshaderinc`, `AirScreens`): vermilion, on the left the photograph a witness took, on the right what was done, a price in `TOKENS`, and what he is known by. Never a drawing of him.
  Boards, Votives and the screens over stalls draw it from global shader parameters (`air_photo`, `air_price`, `air_is_on`), so nothing is handed round and all change at once. When a notice goes on the air, his own copy unfolds out of the
  temple capsule (`VotiveNews`) where the inventory does, with `StandingCard` beneath it; calm `[X]` checks no longer open a duplicate rectangular card. Whoever takes a picture flashes white-blue: nothing else in the city does.
- **Votive projection (`core/components/votive_projector/`):** physical right-temple
  titanium/brass capsule (`(-0.079, 0.103, 0.068)`) + translucent optical fan
  (`vfx/shaders/votive_beam.gdshader`) + curved `16:10` (`~12.5 × 7.8 cm`) translucent
  GPU hologram (`vfx/shaders/votive_screen.gdshader` + 16-channel `votive_atlas.png`)
  using shared materials + `instance uniform`s (`0` `SubViewport`s); ~54% crowd living
  rhythm, player screen collapsed at rest and deployed when `[I]`/`[M]`/`[Tab]` wheel opens, instant
  crimson Slot 15 3-flash countdown on `TRANSMITTING`.
- **Diegetic vending & world shelves (`world/ways/vending_machine.gd`):** never open a
  duplicate menu listing items already visible inside a physical showcase. Turning the
  camera/head switches focus directly across the `2×3` physical bays behind the glass
  (camera-ray + hysteresis + warm-brass bay frame + hero `set_head_look_point()`),
  gliding the pinned `HoldPrompt` (optional 2nd-line `sub_caption` + `pulse_tap()`)
  straight onto that item with dual `[F]` gestures: **Tap `[F]`** = Pack into `[I]`,
  **Hold `[F]` (`0.55 s`)** = Consume now (`EYE`-only `IrisAccess`).
- **Iris-scanner optical ray (`vfx/iris_scan/`, `core/people/person_rig.tscn`):** every
  `IrisAccess` machine fires a non-blocking `1.0 s` gossamer translucent tapered optical
  ray (`iris_scan_beam.gdshader`, `1.1 cm` radius at `%EyeAnchor` -> `~2.5 mm` at lens,
  `ALPHA <= 0.50`) + micro reticle (`iris_scan_glint.gdshader`) + shadowless diffused
  `FaceLight` (`OmniLight3D`, `MAX_FACE_LIGHTS = 2`, `light_specular = 0.08`) washing
  the face in pale cyan `EYE` during the biometric read before snapping to emerald `PASS`
  or vermilion `BAD` on verdict; pooled (`12` slots, `0.00 ms` idle), live-tracked on
  both the player and nearby crowd NPCs (`<= 26 m`).
- **GTA-style interaction alignment (`core/characters/interact_align.gd`, `core/components/interact_anchor/`):**
  every world prop, machine, loose pickup, or static bench uses `InteractAlign.of(player)`
  (via `InteractAnchor` or `HoldSpot.align_stand_offset`) to walk cleanly to the prop's
  standing spot and rotate into `+Z` facing before playing its animation; zero delay when
  already aligned (`<= 0.14 m`, `<= 14°`), and instant cancel on any `WASD` or jump input.




