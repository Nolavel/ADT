# =============================================================================
# person_manner.gd — PersonManner: how somebody carries themselves.
#
# The gait channel of docs/npc_archetypes.md: a vagrant shuffles and squats, a clerk
# stands straight, somebody in a hurry is told by the walk. For every posture there is
# a list of movements, and each person has one of it for good, picked by a number of
# their own. So a crowd is not in step, and whoever is met again walks as they did.
#
# Names are those of PersonFrame.moves: the same for a man and for a woman.
# =============================================================================
extends Resource
class_name PersonManner

## What a body is doing, as far as one sees it. NPCArchetypeData.postures and
## Citizen.wait() speak in these. Written down as numbers: new ones go to the end.
enum Posture { WALK, RUN, STAND, WAIT, ON_THE_LINE, SIT, READY, SQUAT, EAT, WORK, TALK, LISTEN, LOOK_ROUND }

@export var walks: Array[StringName] = [&"walk_neutral", &"walk_easy"]
@export var runs: Array[StringName] = [&"run_neutral"]
## With nothing to do for a moment.
@export var stands: Array[StringName] = [&"idle_1", &"idle_2", &"idle_3"]
## With nothing to do for a while.
@export var waits: Array[StringName] = [&"idle_waiting_1", &"idle_waiting_2"]
@export var sits: Array[StringName] = [&"sit_1", &"sit_2", &"sit_easy"]
@export var squats: Array[StringName] = [&"squat"]
## Not at ease: looking for trouble or expecting it.
@export var ready: Array[StringName] = [&"idle_nervous_1"]
## A hand at the ear means one thing in this city: somebody is being reported.
@export var on_the_line: Array[StringName] = [&"phone_talk", &"phone_talk_2"]
@export var eats: Array[StringName] = [&"drink"]
@export var works: Array[StringName] = [&"work_table"]
@export var talks: Array[StringName] = [&"talk_1", &"talk_2", &"talk_3"]
@export var listens: Array[StringName] = [&"listen_1", &"listen_2"]
@export var looks_round: Array[StringName] = [&"idle_look_1", &"idle_look_2"]


func get_moves(posture: Posture) -> Array[StringName]:
	match posture:
		Posture.WALK: return walks
		Posture.RUN: return runs
		Posture.WAIT: return waits
		Posture.ON_THE_LINE: return on_the_line
		Posture.SIT: return sits
		Posture.READY: return ready
		Posture.SQUAT: return squats
		Posture.EAT: return eats
		Posture.WORK: return works
		Posture.TALK: return talks
		Posture.LISTEN: return listens
		Posture.LOOK_ROUND: return looks_round
	return stands


## Theirs, `who` being any number that stays the same.
func get_move(posture: Posture, who: int) -> StringName:
	var moves := get_moves(posture)
	return moves[posmod(hash(who + posture * 7919), moves.size())]
