# =============================================================================
# tube_traffic.gd — TubeTraffic: the pods other people ride in.
#
# The pods of a line go one way in a row, each keeps its distance to the one before it, and
# at the end of the line a pod goes back to the beginning. The player's pod is one of the
# row: on a ride the whole line goes along with it, those behind keep back, those ahead stay
# ahead. Where it stands in a shaft the others wait.
#
# Near the player a pod has its lines and somebody in it (FigureRow), farther off it is an
# outline that shines. A MultiMesh for every part.
# =============================================================================
extends Node3D
class_name TubeTraffic

const PODS: int = 48
## Up to here a pod has its lines, metres, and no more of them than that at a time. Beyond
## the second it is less than two pixels in the haze.
const LINES: float = 90.0
const NEAR_AT_ONCE: int = 8
const FAR: float = 1400.0
## None is taken back to the beginning closer to the player than that, metres.
const SEEN: float = 250.0
## One keeps so far behind the next, and slows down from that far on, metres.
const KEEPS_BACK: float = 45.0
const SLOWS_FROM: float = 160.0
## So much faster than the player go those ahead, metres a second.
const STAYS_AHEAD: float = 6.0
## Metres a second squared.
const PULL: float = 60.0
## Of all pods, how many have somebody in them.
const RIDERS: float = 0.8
const PARTS: Array[String] = ["Pod", "PodLeft", "PodRight", "Cage"]
const MIX: CrowdMix = preload("res://data/crowd/transit_mix.tres")
const NOWHERE: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


## The pods of one line, in their order along it.
class Row:
	var data: TubeRouteData
	var path: TubePath
	var way: float = 1.0
	var at := PackedFloat32Array()
	var speed := PackedFloat32Array()
	var has_rider: Array[bool] = []


	## Metres on the way of the row, never below 0: past the end it begins again.
	func get_way_to(from: float, to: float) -> float:
		return fposmod((to - from) * way, path.length)


var _network: TubeNetworkSystem
var _service: TubeService
var _rows: Array[Row] = []
var _near: Array[MultiMesh] = []
var _far: Array[MultiMesh] = []
## Eight people take turns: no more pods than that are near.
var _riders: Array[Citizen] = []
var _figures: Array[FigureRow] = []


func _init(network: TubeNetworkSystem, service: TubeService) -> void:
	name = "TubeTraffic"
	_network = network
	_service = service


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	_fill_lines(random)
	_add_shapes()
	_add_riders(random)


## By their length. On a short one everybody would see a pod come out of nowhere.
func _fill_lines(random: RandomNumberGenerator) -> void:
	var total := 0.0
	for id in _network.get_route_ids():
		var row := Row.new()
		row.data = _network.get_data(id)
		row.path = _network.get_line(id)
		if row.path.length > SEEN * 3.0:
			total += row.path.length
			_rows.append(row)
	for row in _rows:
		var count := maxi(roundi(PODS * row.path.length / total), 1)
		for k in count:
			row.at.append(row.path.length * (k + random.randf_range(0.2, 0.8)) / count)
			row.speed.append(row.data.speed)
			row.has_rider.append(random.randf() < RIDERS)


func _add_shapes() -> void:
	var count := 0
	for row in _rows:
		count += row.at.size()
	var model := TubePod.MODEL.instantiate()
	for title in PARTS:
		var mesh := (model.get_node(title) as MeshInstance3D).mesh.duplicate() as ArrayMesh
		HoverFleet.paint(mesh)
		_near.append(HoverFleet.add_copies(self, title, mesh, NEAR_AT_ONCE, null,
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	var outline := HoverFleet.make_outline_finish(Vector2.ZERO)
	for title: String in ["PodFar", "CageFar"]:
		var mesh := (model.get_node(title) as MeshInstance3D).mesh
		_far.append(HoverFleet.add_copies(self, title, mesh, count, outline,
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
	for row in _rows:
		_move(row, eye, delta)
		for i in row.at.size():
			var middle := row.path.get_point(row.at[i])
			var away := middle.distance_to(eye)
			if away > FAR:
				continue
			var along := row.path.get_direction(row.at[i])
			var across := Vector3.RIGHT if absf(along.y) > 0.98 else along.cross(Vector3.UP).normalized()
			var stands := Transform3D(Basis.IDENTITY, middle + Vector3.DOWN * TubePod.MIDDLE)
			var turned := Transform3D(Basis(across, along, across.cross(along)), middle)
			if near < NEAR_AT_ONCE and away < LINES:
				for k in _near.size():
					_near[k].set_instance_transform(near, turned if PARTS[k] == "Cage" else stands)
					_near[k].set_instance_custom_data(near, row.data.accent_color)
				_seat(near, row, i, stands, along)
				near += 1
			else:
				_far[0].set_instance_transform(far, stands)
				_far[1].set_instance_transform(far, turned)
				for shape in _far:
					shape.set_instance_custom_data(far, row.data.accent_color)
				far += 1
	for shape in _near:
		shape.visible_instance_count = near
	for shape in _far:
		shape.visible_instance_count = far
	for k in range(near, NEAR_AT_ONCE):
		_get_figures(_riders[k].look).put(_riders[k].slot, NOWHERE, &"", 0.0, Vector2.ZERO, 0.0)
	for figures in _figures:
		figures.visible = near > 0


func _move(row: Row, eye: Vector3, delta: float) -> void:
	var length := row.path.length
	var is_with_them := _service.is_on(row.data.id)
	var is_riding := is_with_them and _service.phase == TubeService.Phase.RIDING
	if is_riding:
		row.way = _service.way
	var first := 0.0
	var last := length
	if not is_riding and not row.data.is_loop:
		first = SEEN if row.path.points[0].distance_to(eye) < SEEN else 0.0
		last -= SEEN if row.path.points[-1].distance_to(eye) < SEEN else 0.0
	var count := row.at.size()
	for i in count:
		var next := posmod(i + roundi(row.way), count)
		var room := row.get_way_to(row.at[i], row.at[next]) if count > 1 else length
		var pace := row.speed[next]
		var top := row.data.speed
		if is_with_them:
			var away := row.get_way_to(row.at[i], _service.line_at)
			if away < room:
				room = away
				pace = _service.speed
			if is_riding and _is_ahead(row, row.at[i]):
				top = maxf(top, _service.speed + STAYS_AHEAD)
		var wanted := lerpf(minf(pace, top), top, smoothstep(KEEPS_BACK, SLOWS_FROM, room))
		row.speed[i] = minf(wanted if room > KEEPS_BACK else minf(wanted, pace * 0.8), row.speed[i] + PULL * delta)
		var at := row.at[i] + row.way * row.speed[i] * delta
		if row.data.is_loop:
			at = fposmod(at, length)
		elif row.way > 0.0 and at >= last:
			at = first
		elif row.way < 0.0 and at <= first:
			at = last
		row.at[i] = at


func _is_ahead(row: Row, at: float) -> bool:
	if row.data.is_loop:
		return row.get_way_to(_service.line_at, at) < row.path.length * 0.5
	return (at - _service.line_at) * row.way > 0.0


func _seat(k: int, row: Row, i: int, stands: Transform3D, along: Vector3) -> void:
	var rider := _riders[k]
	var place := NOWHERE
	if row.has_rider[i]:
		var ahead := along * row.way
		var yaw := atan2(ahead.x, ahead.z) if absf(ahead.y) < 0.98 else float(i)
		place = stands * Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	_get_figures(rider.look).put(rider.slot, place,
			rider.archetype.manner.get_move(PersonManner.Posture.STAND, rider.who),
			fposmod(i * 0.37, 1.0), Vector2.ZERO, 0.0)


func _get_figures(look: PersonLook) -> FigureRow:
	for figures in _figures:
		if figures.look == look:
			return figures
	return null
