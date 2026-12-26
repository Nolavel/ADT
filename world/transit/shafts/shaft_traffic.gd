# =============================================================================
# shaft_traffic.gd — ShaftTraffic: the cabins other people go up and down in.
#
# The cabins of a shaft go one way in a row, each keeps its distance to the one before it,
# and at the end of the shaft it goes back to the beginning. The player's cabin is one of
# the row: on a ride they all go its way, those behind keep back, those ahead stay ahead,
# and where it stands in a gate they wait.
#
# Near the player a cabin has its lines and somebody in it (FigureRow), farther off it is an
# outline that shines. A MultiMesh for every part.
# =============================================================================
extends Node3D
class_name ShaftTraffic

const IN_A_SHAFT: int = 4
## Up to here a cabin has its lines, metres, and no more of them than that at a time. Beyond
## the second it is less than two pixels in the haze.
const LINES: float = 90.0
const NEAR_AT_ONCE: int = 4
const FAR: float = 1400.0
## None is taken back to the beginning closer to the player than that, metres.
const SEEN: float = 250.0
## One keeps so far behind the next, and slows down from that far on, metres.
const KEEPS_BACK: float = 45.0
const SLOWS_FROM: float = 160.0
const SPEED: float = 135.0
## So much faster than the player go those ahead, metres a second.
const STAYS_AHEAD: float = 6.0
## Metres a second squared.
const PULL: float = 60.0
## Of all cabins, how many have somebody in them.
const RIDERS: float = 0.8
const PARTS: Array[String] = ["Pod", "PodLeft", "PodRight", "Cage"]
const MIX: CrowdMix = preload("res://data/crowd/transit_mix.tres")
const NOWHERE: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


## The cabins of one shaft, in their order from below.
class Row:
	var place: Vector3
	var length: float
	var way: float = 1.0
	var at := PackedFloat32Array()
	var speed := PackedFloat32Array()
	var has_rider: Array[bool] = []


	## Metres on the way of the row, never below 0: past the end it begins again.
	func get_way_to(from: float, to: float) -> float:
		return fposmod((to - from) * way, length)


var _system: ShaftSystem
var _service: ShaftService
var _rows: Array[Row] = []
var _near: Array[MultiMesh] = []
var _far: Array[MultiMesh] = []
## They take turns: no more cabins than that are near.
var _riders: Array[Citizen] = []
var _figures: Array[FigureRow] = []


func _init(system: ShaftSystem, service: ShaftService) -> void:
	name = "ShaftTraffic"
	_system = system
	_service = service


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for gates in _system.shafts:
		var row := Row.new()
		row.place = gates[0].dock.origin
		row.length = gates[-1].dock.origin.y - row.place.y
		row.way = -1.0 if _rows.size() % 2 == 1 else 1.0
		for k in IN_A_SHAFT:
			row.at.append(row.length * (k + random.randf_range(0.2, 0.8)) / IN_A_SHAFT)
			row.speed.append(SPEED)
			row.has_rider.append(random.randf() < RIDERS)
		_rows.append(row)
	_add_shapes()
	_add_riders(random)


func _add_shapes() -> void:
	var model := ShaftCabin.MODEL.instantiate()
	for title in PARTS:
		var mesh := (model.get_node(title) as MeshInstance3D).mesh.duplicate() as ArrayMesh
		HoverFleet.paint(mesh)
		_near.append(HoverFleet.add_copies(self, title, mesh, NEAR_AT_ONCE, null,
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	var outline := HoverFleet.make_outline_finish(Vector2.ZERO)
	for title: String in ["PodFar", "CageFar"]:
		var mesh := (model.get_node(title) as MeshInstance3D).mesh
		_far.append(HoverFleet.add_copies(self, title, mesh, _rows.size() * IN_A_SHAFT, outline,
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	model.free()


func _add_riders(random: RandomNumberGenerator) -> void:
	for i in NEAR_AT_ONCE:
		var rider := Citizen.new(MIX.pick(random), random.randi_range(0, 4000))
		var figures := _get_figures(rider.look)
		if figures == null:
			figures = FigureRow.new(rider.look, rider.look.from_afar)
			figures.custom_aabb = HoverFleet.WHOLE_MAP
			add_child(figures)
			_figures.append(figures)
		figures.take(rider, rider.dye)
		_riders.append(rider)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var near := 0
	var far := 0
	for i in _rows.size():
		var row := _rows[i]
		_move(row, i, eye, delta)
		for k in row.at.size():
			var stands := Transform3D(Basis.IDENTITY, row.place + Vector3.UP * row.at[k])
			var away := stands.origin.distance_to(eye)
			if away > FAR:
				continue
			var cage := stands.translated(Vector3.UP * ShaftCabin.MIDDLE)
			if near < NEAR_AT_ONCE and away < LINES:
				for part in _near.size():
					_near[part].set_instance_transform(near, cage if PARTS[part] == "Cage" else stands)
					_near[part].set_instance_custom_data(near, ShaftSystem.ACCENT)
				_seat(near, row.has_rider[k], stands.rotated_local(Vector3.UP, k * 1.7))
				near += 1
			else:
				_far[0].set_instance_transform(far, stands)
				_far[1].set_instance_transform(far, cage)
				for shape in _far:
					shape.set_instance_custom_data(far, ShaftSystem.ACCENT)
				far += 1
	for shape in _near:
		shape.visible_instance_count = near
	for shape in _far:
		shape.visible_instance_count = far
	for k in range(near, NEAR_AT_ONCE):
		_seat(k, false, NOWHERE)
	for figures in _figures:
		figures.visible = near > 0


func _move(row: Row, index: int, eye: Vector3, delta: float) -> void:
	var is_with_them := _service.phase != ShaftService.Phase.PARKED and _service.gate.shaft == index
	var is_riding := is_with_them and _service.phase == ShaftService.Phase.RIDING
	var at_service := _service.height - row.place.y
	if is_riding:
		row.way = _service.way
	var first := 0.0
	var last := row.length
	if not is_riding and Vector2(row.place.x - eye.x, row.place.z - eye.z).length() < SEEN:
		first = SEEN if eye.y - row.place.y < SEEN else 0.0
		last -= SEEN if row.place.y + row.length - eye.y < SEEN else 0.0
	var count := row.at.size()
	for i in count:
		var next := posmod(i + roundi(row.way), count)
		var room := row.get_way_to(row.at[i], row.at[next])
		var pace := row.speed[next]
		var top := SPEED
		if is_with_them:
			var away := row.get_way_to(row.at[i], at_service)
			if away < room:
				room = away
				pace = _service.speed
			if is_riding and (row.at[i] - at_service) * row.way > 0.0:
				top = maxf(top, _service.speed + STAYS_AHEAD)
		var wanted := lerpf(minf(pace, top), top, smoothstep(KEEPS_BACK, SLOWS_FROM, room))
		row.speed[i] = minf(wanted if room > KEEPS_BACK else minf(wanted, pace * 0.8), row.speed[i] + PULL * delta)
		var at := row.at[i] + row.way * row.speed[i] * delta
		if row.way > 0.0 and at >= last:
			at = first
		elif row.way < 0.0 and at <= first:
			at = last
		row.at[i] = at


func _seat(k: int, is_there: bool, place: Transform3D) -> void:
	var rider := _riders[k]
	_get_figures(rider.look).put(rider.slot, place if is_there else NOWHERE,
			rider.archetype.manner.get_move(PersonManner.Posture.STAND, rider.who),
			fposmod(k * 0.37, 1.0), Vector2.ZERO, 0.0)


func _get_figures(look: PersonLook) -> FigureRow:
	for figures in _figures:
		if figures.look == look:
			return figures
	return null
