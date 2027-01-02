# =============================================================================
# street_marks.gd — StreetMarks: what one sees of it (Yesterday) on a door and on the ground. Only what is near.
#
# A lock that was broken hangs there and spits. A new one is a bar of steel across the door with an eye of its own.
# Where somebody has died small lights stand on the ground for some days. In the Glare they are cleared away.
# =============================================================================
extends Node3D
class_name StreetMarks

enum Mark { BROKEN, MENDED, LIGHTS }

const EVERY_TICKS: int = 30
const SEEN_FROM: float = 60.0
## Before the wall, seen from the door.
const LOCK_AT: Vector3 = Vector3(0.0, 1.02, 0.05)
const STEEL: Color = Color("6f7f88")
const DARK: Color = Color("1a2226")
const SPARK: Color = Color("ffb45e")
const WARY: Color = Color("ff7a2e")
const FLAME: Color = Color("ffc27a")
## Fewer and fewer of them as it fades.
const LIGHTS: int = 7

static var _built: Dictionary[int, MassBuilder] = {}

var _yesterday: Yesterday
var _player: Node3D
## By trace: what stands there, and as what.
var _out: Dictionary[Trace, MeshInstance3D] = {}
var _as: Dictionary[Trace, int] = {}


func _init(yesterday: Yesterday, player: Node3D) -> void:
	name = "StreetMarks"
	_yesterday = yesterday
	_player = player


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % EVERY_TICKS == 11:
		_look()


func _look() -> void:
	var now := _yesterday.get_hour()
	var traces := _yesterday.get_traces()
	for trace: Trace in _out.keys():
		if not traces.has(trace) or trace.at.distance_to(_player.global_position) > SEEN_FROM * 1.2 or _as[trace] != _get_look(trace, now):
			_out[trace].queue_free()
			_out.erase(trace)
			_as.erase(trace)
	for trace in traces:
		var look := _get_look(trace, now)
		if look >= 0 and not _out.has(trace) and trace.at.distance_to(_player.global_position) < SEEN_FROM:
			_out[trace] = _put_up(trace, look)
			_as[trace] = look


## Which of the meshes, or -1.
func _get_look(trace: Trace, now: float) -> int:
	if trace.is_over(now):
		return -1
	if trace.kind == Trace.Kind.DOOR:
		return Mark.MENDED if trace.shows(now) else Mark.BROKEN
	if trace.kind == Trace.Kind.KILLING and trace.shows(now) and trace.at.y < WorldSystems.STRATUM_MANIFOLD_TOP:
		return Mark.LIGHTS + ceili(minf(trace.get_weight(now), 1.0) * LIGHTS)
	return -1


func _put_up(trace: Trace, look: int) -> MeshInstance3D:
	if not _built.has(look):
		_built[look] = MassBuilder.new()
		_build(_built[look], look)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _built[look].get_mesh()
	mesh.visibility_range_end = SEEN_FROM
	add_child(mesh)
	if trace.kind == Trace.Kind.DOOR:
		var rooms := get_tree().get_first_node_in_group(Rooms.GROUP) as Rooms
		var door := rooms.find_door(trace.key) if rooms != null else null
		if door != null:
			mesh.global_transform = door.place * Transform3D(Basis.IDENTITY, LOCK_AT)
	else:
		mesh.global_transform = Transform3D(Basis(Vector3.UP, float(posmod(hash(trace.at), 628)) * 0.01), _find_floor(trace.at))
	return mesh


func _find_floor(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 3.0, CollisionLayers.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else at


static func _build(to: MassBuilder, look: int) -> void:
	match look:
		Mark.BROKEN:
			var askew := Basis(Vector3.BACK, 0.5)
			to.box(Vector3(0.2, 0.34, 0.05), Vector3(0.48, -0.06, 0.02), STEEL, askew)
			to.box(Vector3(0.1, 0.12, 0.06), Vector3(0.44, -0.02, 0.03), DARK, askew)
			to.box(Vector3(0.02, 0.3, 0.02), Vector3(0.56, -0.34, 0.03), DARK, Basis(Vector3.BACK, -0.25))
			to.lamp(Vector3(0.03, 0.03, 0.03), Vector3(0.53, -0.5, 0.04), SPARK, 5.0)
		Mark.MENDED:
			to.box(Vector3(1.5, 0.16, 0.07), Vector3(0.0, 0.1, 0.03), STEEL)
			for side: float in [-1.0, 1.0]:
				to.box(Vector3(0.12, 0.3, 0.1), Vector3(side * 0.72, 0.1, 0.03), DARK)
			to.box(Vector3(0.3, 0.3, 0.1), Vector3(0.3, 0.1, 0.05), DARK)
			to.lamp(Vector3(0.1, 0.1, 0.02), Vector3(0.3, 0.1, 0.11), WARY, 5.0)
		_:
			for i in look - Mark.LIGHTS:
				var turn := i * 2.4
				var out := 0.16 + 0.085 * i
				var at := Vector3(cos(turn) * out, 0.0, sin(turn) * out)
				var tall := 0.07 + 0.05 * ((i * 5) % 3)
				to.box(Vector3(0.07, tall, 0.07), at + Vector3.UP * tall * 0.5, DARK)
				to.lamp(Vector3(0.045, 0.05, 0.045), at + Vector3.UP * (tall + 0.025), FLAME, 6.0)
