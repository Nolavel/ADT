# =============================================================================
# tube_system.gd — TubeSystem: the tubes that suck people in and carry them along a
# stratum, head first and without a cabin.
#
# Scene-scoped (WORLD_SYSTEM_SCRIPTS). Where they go is data (TubePlan), one network in every
# stratum, what they look like is TubeBuilder. Here is what a person needs in there: the
# pieces (TubeWay), which one goes on where, and what the way is called that one takes.
#
#   TubeFlight  the player in it, from under one bell to the deck under another
#   TubeFliers  everybody else
#
# Up and down between the strata it goes by lift (ShaftSystem).
# =============================================================================
extends Node3D
class_name TubeSystem

## By WorldSystems.DECK_LEVELS.
const PATHS: Array[String] = [
	"res://data/ways/tubes.tres", "res://data/ways/tubes_manifold.tres", "res://data/ways/tubes_glare.tres"]

## All of them in one.
static var plan: TubePlan = _read_plans()

var ways: Array[TubeWay] = []
## By stop: the TubeTrips to every other, the nearest first.
var trips: Array[Array] = []
var bells: Array[TubeBell] = []
var flight: TubeFlight
var fliers: TubeFliers

## By stratum: the drawing for the boards beside the bells, and what it is painted with.
var maps: Array[TubeMap] = []
var papers: Array[StandardMaterial3D] = []

var _builder: TubeBuilder
var _work: int = -1
## What is on the left and on the right of a fork, by the piece that ends in it.
var _sides: Dictionary[int, PackedInt32Array] = {}


static func _read_plans() -> TubePlan:
	var plans: Array[TubePlan] = []
	for path in PATHS:
		plans.append(load(path) as TubePlan)
	return TubePlan.join(plans)


## The way through every piece and the glass round it take a while to work out: that is done
## while the other systems are being built.
func _ready() -> void:
	name = "TubeSystem"
	_builder = TubeBuilder.new(self)
	_work = WorkerThreadPool.add_task(_work_out, true, "The tubes")
	for level in PATHS.size():
		_draw_map(level)
	flight = TubeFlight.new(self)
	add_child(flight)
	fliers = TubeFliers.new(self)
	add_child(fliers)


func _work_out() -> void:
	for i in plan.pieces.size():
		ways.append(TubeWay.new(plan, i))
	for stop in plan.titles.size():
		trips.append(TubeTrip.find_all(stop, plan, ways))
	_builder.work_out()


func _draw_map(level: int) -> void:
	var map := TubeMap.new(level)
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.albedo_color = TubeMap.PAPER
	maps.append(map)
	papers.append(paper)
	var easel := SubViewport.new()
	easel.name = "Map%d" % level
	easel.size = TubeMap.PIXELS
	easel.disable_3d = true
	easel.render_target_update_mode = SubViewport.UPDATE_ONCE
	easel.add_child(map)
	add_child(easel)
	_take_off(easel, paper)


## Once it has been drawn it is a picture like any other, with smaller ones for farther off.
func _take_off(easel: SubViewport, paper: StandardMaterial3D) -> void:
	await RenderingServer.frame_post_draw
	var picture := easel.get_texture().get_image()
	easel.queue_free()
	if picture == null or picture.is_empty():
		return
	picture.generate_mipmaps()
	paper.albedo_color = Color.WHITE
	paper.albedo_texture = ImageTexture.create_from_image(picture)
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func on_world_ready(context: WorldContext) -> void:
	WorkerThreadPool.wait_for_task_completion(_work)
	_work = -1
	bells = _builder.build()
	flight.serve(context.player as CharacterBody3D)
	add_to_group(Heard.GROUP)
	var long := 0.0
	for row in plan.rows:
		for piece in row:
			long += ways[piece].length
	print("[TubeSystem] Ready: %d lines, %d stops, %.1f km of glass" % [
			plan.lines.size(), plan.titles.size(), long / 1000.0])


func _exit_tree() -> void:
	if _work >= 0:
		WorkerThreadPool.wait_for_task_completion(_work)


## The air that is drawn in under a bell.
func tell(heard: Heard) -> void:
	for bell in bells:
		heard.hum(bell.get_instance_id(), &"station", bell.global_position + Vector3.UP * 2.6)


## Of the pieces that go on from one the one on the left, and the one on the right.
func get_sides(piece: int) -> PackedInt32Array:
	const LOOKS: float = 14.0
	if not _sides.has(piece):
		var next := plan.next[piece]
		if next.size() == 2:
			var fork := ways[piece].get_place(ways[piece].length).affine_inverse()
			if (fork * ways[next[0]].get_point(LOOKS)).x > (fork * ways[next[1]].get_point(LOOKS)).x:
				next = PackedInt32Array([next[1], next[0]])
		_sides[piece] = next
	return _sides[piece]


## Does that one only lead down to the deck?
func is_way_out(piece: int) -> bool:
	return plan.next[piece].size() == 1 and plan.ways_out.has(plan.next[piece][0])


## The stop one comes to without choosing anything again, or -1.
func get_way_out(piece: int) -> int:
	while plan.next[piece].size() == 1:
		piece = plan.next[piece][0]
	return plan.ways_out.find(piece)


## All stops one passes or comes to going straight on from there, in their order.
func get_stops_ahead(piece: int) -> PackedStringArray:
	var ahead := PackedStringArray()
	while not plan.next[piece].is_empty():
		for other in plan.next[piece].slice(1):
			if is_way_out(other):
				ahead.append(plan.titles[get_way_out(other)])
		piece = plan.next[piece][0]
	ahead.append(plan.titles[plan.ways_out.find(piece)])
	return ahead


## What stands on the sign of a way that goes on from a fork.
func get_name_of(piece: int) -> String:
	const MOST: int = 3
	if is_way_out(piece):
		return "OUT  %s" % plan.titles[get_way_out(piece)]
	var ahead := get_stops_ahead(piece)
	if ahead.size() > MOST:
		ahead = ahead.slice(0, MOST - 1) + PackedStringArray([ahead[-1]])
	return "  ·  ".join(ahead)
