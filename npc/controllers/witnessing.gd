# =============================================================================
# witnessing.gd — Witnessing: what somebody does between seeing it and having him in a picture
# (docs/NPC_REACTIONS.md, 5). IdleNPCController asks it every tick and does what it says.
#
# It shows before it does (docs/NPC_REACTIONS.md, 3), and each step has a sound of its own, so that one hears it
# behind one's back: they stop and catch their breath, look at the one on the ground, look up at him, step back if they
# are afraid, raise a hand to the temple. Only then does the Votive click. In that time he can go for them, turn his
# back, or be behind a corner.
# =============================================================================
extends RefCounted
class_name Witnessing

## TURNS: they have only heard it. SAW_NOTHING: and when they looked nobody stood there any more.
## MISSED: he was not to be seen any more when they were ready.
enum Beat { TURNS, STOPS, LOOKS_UP, BACKS_OFF, AIMS, TAKES, MISSED, SAW_NOTHING }

## Seconds until one who has heard it has turned round. Whoever still stands so near to the one on the ground then, metres,
## is the one who did it. That is the time there is to walk away.
const TURNS_IN: Vector2 = Vector2(1.0, 1.8)
const STANDS_OVER_HIM: float = 3.5

## What part of the time goes into which step. The rest is for raising the hand.
const STOPS_FOR: float = 0.3
const LOOKS_UP_FOR: float = 0.3
## One who is afraid first gets away from him, seconds. Nearer than that everybody is, metres.
const BACKS_OFF_FOR: Vector2 = Vector2(0.9, 1.4)
const AFRAID_WITHIN: float = 3.5
## With the hand up and nobody in the picture they wait for him so long, seconds.
const WAITS_FOR: float = 1.4

var beat: Beat = Beat.STOPS

var _all: float
var _is_afraid: bool
var _left: float
var _waited: float = 0.0


## `all`: seconds until the picture, without being afraid and without turning round.
func _init(all: float, is_afraid: bool, has_only_heard: bool) -> void:
	_all = all
	_is_afraid = is_afraid
	_left = all * STOPS_FOR
	if has_only_heard:
		_begin(Beat.TURNS, randf_range(TURNS_IN.x, TURNS_IN.y))


## True when another step has begun. `sees`: whether he can be seen from there now. `stands_over`: and how far he is
## from the one on the ground.
func step(delta: float, sees: bool, stands_over: float) -> bool:
	_left -= delta
	if _left > 0.0:
		return false
	match beat:
		Beat.TURNS:
			if sees and stands_over < STANDS_OVER_HIM:
				_begin(Beat.STOPS, _all * STOPS_FOR)
			else:
				_begin(Beat.SAW_NOTHING, INF)
		Beat.STOPS:
			_begin(Beat.LOOKS_UP, _all * LOOKS_UP_FOR)
		Beat.LOOKS_UP:
			if _is_afraid:
				_begin(Beat.BACKS_OFF, randf_range(BACKS_OFF_FOR.x, BACKS_OFF_FOR.y))
			else:
				_begin(Beat.AIMS, get_aiming_time())
		Beat.BACKS_OFF:
			_begin(Beat.AIMS, get_aiming_time())
		Beat.AIMS:
			if sees:
				_begin(Beat.TAKES, INF)
			else:
				_waited += delta
				if _waited < WAITS_FOR:
					return false
				_begin(Beat.MISSED, INF)
		_:
			return false
	return true


func get_aiming_time() -> float:
	return _all * (1.0 - STOPS_FOR - LOOKS_UP_FOR)


func _begin(next: Beat, lasts: float) -> void:
	beat = next
	_left = lasts
