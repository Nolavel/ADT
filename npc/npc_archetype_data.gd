# =============================================================================
# npc_archetype_data.gd — NPCArchetypeData, one row of docs/npc_archetypes.md
# as data. Assigned to NPCBase.archetype; applied once in NPCBase._ready()
# via _apply_archetype().
#
# Carries three of the document's four readability channels (§3):
# silhouette & clothing, gait, attention. The fourth, density & mix, is not a
# field here — §5's per-stratum composition table is about how many of each
# archetype a scene places, not a property of one NPC, so it lives in scene
# data (which .tres each hand-placed NPC gets, and how many of each) rather
# than on this resource.
#
# What one wears, how one moves and what one notices are three independent things here
# and three independent steps in NPCBase: a new coat changes no gait.
#
# Witness (§2) still has no visual-identity field here — that remains a flag
# layered onto an instance of one of these five archetypes, later (H4,
# docs/scope_horizon.md). is_witness_caller (below) is a narrower thing: not
# identity, just whether this archetype ever reports what it witnesses —
# replacing the population-wide witness_density/call_probability pair that
# used to live on IdleNPCController with a deterministic per-archetype trait.
# =============================================================================
extends Resource
class_name NPCArchetypeData

## Matches npc_archetypes.md §1/§2 naming, for debug/reporting only — never
## branched on in code. The fields below are what behaviour actually reads.
@export var archetype_name: String = ""

@export_group("Somebody the city pays for (NPC_REACTIONS.md §5)")
## From that price on this one goes for him, 0: never.
@export var takes_at: int = 0
## From that price on they keep away from him, and those who call things in say that he is here. 0: it is all one to them.
@export var shies_at: int = 0

@export_group("Two axes (§1)")
## "Worth taking?" — does this archetype carry anything worth robbing: whether
## `pocket` is worth the risk, SearchComponent finds out.
@export var worth_taking: bool = false
## Coupons in their pocket, the least and the most, in Doggerland. Higher up nobody has any.
@export var pocket: Vector2i = Vector2i.ZERO
## The city has an account for this one and they pay by looking. Without it they pay in
## coupons, at the slot.
@export var pays_by_eye: bool = true
## "Watching me?" — alert vs absorbed. Drives the Attention channel exports
## below; kept as its own bool so the archetype's declared intent stays
## legible even though vision_range/vision_angle_deg are the actual
## mechanism a player will feel.
@export var alert: bool = false

@export_group("Silhouette & clothing (§3)")
## The bodies this role comes in: told apart from behind and from afar by what they wear
## and not by its colour alone (§4).
@export var looks: Array[PersonLook] = []
## Who of them is no human: nobody mistakes one for the other half of the pair.
@export var looks_of_machines: Array[PersonLook] = []
## The colours of the role, a few sets of them. The same in all of them is the hue one
## knows the role by.
@export var dyes: Array[PersonDye] = []

@export_group("Gait (§3)")
## How they walk, stand, sit: which movements.
@export var manner: PersonManner
## Multiplier on NPCBase.walk_speed, for whoever is placed by hand.
@export var walk_speed_multiplier: float = 1.0

## How they stand about, PersonManner.Posture: part of being told apart from behind and
## from afar. Whoever waits for something takes any of these, whoever only stops for a
## moment the last. ON_THE_LINE is not for this: it means somebody reports something.
@export var postures: Array[int] = [PersonManner.Posture.READY]

## Carries the net of BRPD on the shoulder (BrpdRadio). In a pair that is the human: the
## other half has it inside and keeps it there.
@export var has_radio: bool = false

@export_group("Attention (§3)")
## Fed into this NPC's sibling PerceptionComponent.vision_range/
## vision_angle_deg when applied — configuration, not a change to
## PerceptionComponent itself. An alert archetype notices the player from
## further away and across a wider cone; an absorbed one barely notices at
## all.
@export var vision_range: float = 8.0
@export var vision_angle_deg: float = 45.0

@export_group("Incident response (NPC_REACTIONS.md §4)")
## Probability this archetype flees rather than freezes-and-stares when it
## reacts to a nearby incident. A BIAS, not a rule: §4 is explicit that the
## crowd reacts by chance, and a deterministic "this archetype always flees"
## would turn the crowd into a lookup table — precisely what NPC_REACTIONS.md
## §2's "street literacy, learned by observation" argues against. Loosely
## tuned from the `alert` axis above (absorbed leans Flee, alert leans
## Freeze) but kept as its own number rather than derived from `alert` in
## code, so it can be retuned without changing what `alert` means.
@export_range(0.0, 1.0) var flee_probability: float = 0.5
## Patrolman-only — npc_archetypes.md §1 places it outside the two-axis
## grid entirely. True here means this archetype ignores flee_probability
## and the witness/Call check and instead walks toward the incident; that
## is its own behaviour, not a third crowd reaction. A patrolman already
## responds institutionally by going there, so it never also calls it in.
@export var responds_by_approaching: bool = false
## Whether this archetype ever calls in an incident it witnesses
## (docs/attribution.md §7) — deterministic, not a roll: replaces the old
## population-wide witness_density/call_probability pair that used to live
## on IdleNPCController. Clerk is the only archetype with this set true
## today; everyone else never becomes a caller, however clearly they saw
## the incident. `responds_by_approaching` above takes priority over this
## for Patrolman (see that field's own comment) — the two are mutually
## exclusive in practice, not because either checks the other.
@export var is_witness_caller: bool = false
## Seconds from seeing it to the picture (Witnessing): whoever is paid to see to such things is quick, a passer-by is not.
@export var tells_in: Vector2 = Vector2(1.5, 3.0)


@export_group("Fists (NPC_REACTIONS.md §4b)")
## How likely one of them is to come at whoever has knocked them down, and not to run.
@export_range(0.0, 1.0) var fights_back: float = 0.0
## Health a blow of theirs costs the player. Somebody of the crowd it costs twice that.
@export var blow: float = 8.0
## With somebody beaten they go through the pockets.
@export var robs: bool = false


## The body of one of them, `who` being any number that stays the same.
func get_look(who: int, nature: ActorBase.Nature) -> PersonLook:
	var from := looks if nature == ActorBase.Nature.HUMAN or looks_of_machines.is_empty() else looks_of_machines
	return from[posmod(hash(who), from.size())]


func get_dye(who: int) -> PersonDye:
	return dyes[posmod(hash(who * 31 + 5), dyes.size())]
