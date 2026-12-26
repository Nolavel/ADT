# =============================================================================
# tube_system.gd — TubeSystem: the tubes that suck people in and carry them along a
# stratum, head first and without a cabin.
#
# Scene-scoped (WORLD_SYSTEM_SCRIPTS). Where they go is data (TubePlan), what they look
# like is TubeBuilder. Here is what a person needs in there: the pieces (TubeWay), which
# one goes on where, and what the way is called that one takes.
#
#   TubeFlight  the player in it, from under one bell to the deck under another
#   TubeFliers  everybody else
#
# Up and down between the strata it goes by lift (ShaftSystem).
# =============================================================================
extends Node3D
class_name TubeSystem

const PLAN: TubePlan = preload("res://data/ways/tubes.tres")
## As slow as whoever is just being picked up, and whoever is spat out, metres a second. And
## up to the first fork: one has to read where it goes.
const FIRST_SPEED: float = 3.0
const LAST_SPEED: float = 11.0
const SPEED_UP_THERE: float = 15.0

var ways: Array[TubeWay] = []
var bells: Array[TubeBell] = []
var flight: TubeFlight
var fliers: TubeFliers


func _ready() -> void:
	name = "TubeSystem"
	for i in PLAN.pieces.size():
		ways.append(TubeWay.new(PLAN.pieces[i], PLAN.headings[2 * i], PLAN.headings[2 * i + 1]))
	_agree_on_speeds()
	var builder := TubeBuilder.new(PLAN, ways)
	bells = builder.build(self)
	flight = TubeFlight.new(self)
	add_child(flight)
	fliers = TubeFliers.new(self)
	add_child(fliers)
	print("[TubeSystem] Ready: %d stops, %.0f s from end to end" % [
			PLAN.titles.size(), get_seconds(PLAN.rows[0])])


func on_world_ready(context: WorldContext) -> void:
	flight.serve(context.player as CharacterBody3D)
	add_to_group(Heard.GROUP)


## The air that is drawn in under a bell.
func tell(heard: Heard) -> void:
	for bell in bells:
		heard.hum(bell.get_instance_id(), &"station", bell.global_position + Vector3.UP * 2.6)


func get_seconds(pieces: PackedInt32Array) -> float:
	var sum := 0.0
	for i in pieces:
		sum += ways[i].seconds
	return sum


## Which of the pieces that go on from one is on the left, and which on the right.
func get_sides(piece: int) -> PackedInt32Array:
	const LOOKS: float = 14.0
	var next := PLAN.next[piece]
	if next.size() < 2:
		return next
	var fork := ways[piece].get_place(ways[piece].length)
	var first := fork.affine_inverse() * ways[next[0]].get_point(LOOKS)
	var second := fork.affine_inverse() * ways[next[1]].get_point(LOOKS)
	return next if first.x < second.x else PackedInt32Array([next[1], next[0]])


## The stop whose way out one comes to without choosing anything again, or -1.
func get_way_out(piece: int) -> int:
	while PLAN.next[piece].size() == 1:
		piece = PLAN.next[piece][0]
	return PLAN.ways_out.find(piece)


## All stops one passes or comes to from there, in their order.
func get_stops_ahead(piece: int) -> PackedStringArray:
	var ahead := PackedStringArray()
	while true:
		var next := PLAN.next[piece]
		if next.is_empty():
			ahead.append(PLAN.titles[PLAN.ways_out.find(piece)])
			return ahead
		for other in next.slice(1):
			ahead.append(PLAN.titles[get_way_out(other)])
		piece = next[0]
	return ahead


## What stands on the sign of a way that goes on from a fork.
func get_name_of(fork: int, piece: int) -> String:
	if not PLAN.ways_in.has(fork) and PLAN.next[fork][1] == piece:
		return "OUT  %s" % PLAN.titles[get_way_out(piece)]
	return "  ·  ".join(get_stops_ahead(piece))


## Where pieces meet everybody is as fast as the slowest of them allows.
func _agree_on_speeds() -> void:
	const TURNS: int = 8
	for i in PLAN.titles.size():
		var way_in := ways[PLAN.ways_in[i]]
		for k in way_in.speeds.size():
			way_in.speeds[k] = minf(way_in.speeds[k], SPEED_UP_THERE)
		way_in.speeds[0] = FIRST_SPEED
		ways[PLAN.ways_out[i]].speeds[-1] = LAST_SPEED
	for turn in TURNS:
		for i in ways.size():
			ways[i].keep_pace()
			for next in PLAN.next[i]:
				var both := minf(ways[i].speeds[-1], ways[next].speeds[0])
				ways[i].speeds[-1] = both
				ways[next].speeds[0] = both
	for way in ways:
		way.keep_pace()
