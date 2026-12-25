# =============================================================================
# heard.gd — Heard: what hums within earshot, as the things that hum report it.
#
# A system whose things hum is in the group GROUP and has `tell(heard)`. In there it calls
# `hum()` for whatever may be near. It gets no node, no player and no voice: who is heard
# in the end is for SoundscapeSystem to say, and a thing that is only a line in an array
# (a hover of the arteries) hums as well as one with a body.
# =============================================================================
extends RefCounted
class_name Heard

const GROUP: StringName = &"sounding"


class Sounding:
	extends RefCounted
	## The same thing gives the same key every time. Its voice stays with it.
	var key: int
	var def: SoundDef
	var at: Vector3
	var velocity: Vector3
	var loudness: float
	var pitch: float
	## At the ear. The loudest are heard.
	var level: float


## Who has a voice stays in front of somebody about as loud, or the two would take turns.
const KNOWN: float = 1.4

## Where the player's ears are.
var ear: Vector3
var ear_velocity: Vector3
## Keys of those that have a voice already.
var known: Dictionary = {}
var _found: Dictionary[StringName, Array] = {}


## `loudness` 0 to 1 and `pitch` say how hard it works.
func hum(key: int, id: StringName, at: Vector3, velocity: Vector3 = Vector3.ZERO,
		loudness: float = 1.0, pitch: float = 1.0) -> void:
	var def := SoundSystems.get_def(id)
	var away := ear.distance_to(at)
	if def == null or away > def.reach or loudness < 0.01:
		return
	var sounding := Sounding.new()
	sounding.key = key
	sounding.def = def
	sounding.at = at
	sounding.velocity = velocity
	sounding.loudness = loudness
	sounding.pitch = pitch
	sounding.level = loudness * def.near / maxf(away, def.near) * (1.0 - away / def.reach)
	if known.has(key):
		sounding.level *= KNOWN
	if not _found.has(id):
		_found[id] = []
	_found[id].append(sounding)


## The loudest of each kind, no more than its def allows.
func take() -> Array[Sounding]:
	var loudest: Array[Sounding] = []
	for id: StringName in _found:
		var some: Array = _found[id]
		some.sort_custom(func(a: Sounding, b: Sounding) -> bool: return a.level > b.level)
		loudest.append_array(some.slice(0, some[0].def.most))
	_found.clear()
	return loudest
