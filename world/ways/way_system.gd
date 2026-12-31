# =============================================================================
# way_system.gd — WaySystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for where people walk: the paths of
# the caldera, the decks and bridges between the towers over the ice, and the docks
# hovers come down to (WayMap, data/ways/). Stands before every system that asks how
# high the ground is.
#
# What flies there is AirTraffic, who walks there is up to CrowdSystem.
# =============================================================================
class_name WaySystem
extends Node3D

const WAY_SHADER: Shader = preload("res://vfx/shaders/way.gdshader")
const NIGHT_PAINT: ShaderMaterial = preload("res://assets/tres/painted_mass_night.tres")

const LAMP_HEIGHT: float = 7.0
## Under the beams of the metro.
const DECK_LAMP_HEIGHT: float = 5.4
const LAMP_REACH: float = 1.7
const LAMP_COLOR: Color = Color("ffc27a")

const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")

var _lights: LampLights
var _docks: Dictionary[Airway, Array] = {}
var _stalls: Array[Stall] = []
var _halls: Array[GlareHall] = []


func _ready() -> void:
	add_to_group(Heard.GROUP)
	name = "WaySystem"
	GroundGrading.lay(get_tree(), WayMap.WAYS, WayMap.quarters)
	var ground := GroundHeight.new(get_tree())
	_lights = LampLights.new()
	add_child(_lights)
	var on_ground := make_material(false)
	var on_deck := make_material(true)
	for way in WayMap.WAYS:
		var root := Node3D.new()
		root.name = way.title.to_pascal_case()
		add_child(root)
		if way.kind != WayLine.Kind.PATH:
			WayBuilder.new(way, ground).build(root, on_deck if way.kind == WayLine.Kind.DECK else on_ground)
		_put_up_lamps(root, way, ground)
	var plates_count := 0
	for plates in WayMap.levels:
		var root := Node3D.new()
		root.name = "Decks%d" % get_child_count()
		add_child(root)
		DeckBuilder.new(plates).build(root, on_deck)
		plates_count += plates.places.size()
		for place in plates.doors:
			_lights.add(place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 3.0, 0.8)))
		for place in plates.lifts:
			_add_service_lift(place)
		for place in plates.stalls:
			_add_stall(place)
	if ResourceLoader.exists(HorseshoePlan.PATH):
		var horseshoes := HorseshoeBuilder.new(load(HorseshoePlan.PATH) as HorseshoePlan)
		horseshoes.build(self)
		_halls = horseshoes.halls
	for quarter in WayMap.quarters:
		var root := Node3D.new()
		root.name = quarter.title.to_pascal_case()
		add_child(root)
		QuarterBuilder.new(quarter, ground).build(root)
		plates_count += quarter.places.size()
		for i in quarter.stalls.size():
			var counter := quarter.counters.find(i)
			if counter < 0:
				_add_stall(quarter.stalls[i], true)
			else:
				_add_counter(quarter.stalls[i], quarter.trades[counter], quarter.ways_in[counter])
		for place in quarter.lamps:
			_lights.add(place, true)
	var count := 0
	for airway in WayMap.AIRWAYS:
		count += _build_docks(airway)
	print("[WaySystem] Ready: %d ways, %d plates, %d lamps, %d docks, %d stalls" % [
		WayMap.WAYS.size(), plates_count, _lights.get_count(), count, _stalls.size()])


func on_world_ready(context: WorldContext) -> void:
	var lighting := context.get_system(EnvironmentLightingSystem) as EnvironmentLightingSystem
	lighting.city_lights_changed.connect(_lights.set_brightness)
	_lights.set_brightness(lighting.city_lights)


## Of something else that shines on a deck by night, one of the lights lent out here. -Z where it shines.
func add_light(place: Transform3D, color: Color) -> void:
	_lights.add(place, false, color)


## The docks of an airway, in the order it names them.
func get_docks(airway: Airway) -> Array[Dock]:
	var docks: Array[Dock] = []
	docks.assign(_docks[airway])
	return docks


func get_halls() -> Array[GlareHall]:
	return _halls


func get_stalls() -> Array[Stall]:
	return _stalls


## A stall with somebody at the pots.
func tell(heard: Heard) -> void:
	for stall in _stalls:
		if stall.is_minded:
			heard.hum(stall.get_instance_id(), &"stall", stall.global_position + Vector3.UP * 1.2,
					Vector3.ZERO, 1.0, 0.94 + 0.03 * (stall.get_instance_id() % 5))


func _physics_process(_delta: float) -> void:
	const EVERY: int = 30
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for i in range(Engine.get_physics_frames() % EVERY, _stalls.size(), EVERY):
		_stalls[i].look_for(camera.global_position)


func _add_stall(place: Transform3D, burns_by_day: bool = false) -> void:
	var stall := Stall.new()
	stall.kind = absi(roundi(place.origin.x * 0.13) + roundi(place.origin.z * 0.29))
	_put_down(stall, place)
	_lights.add(place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 2.3, 1.1)), burns_by_day)


## In the wall of a house, which has a lamp over it.
func _add_counter(place: Transform3D, trade: String, way_in: float) -> void:
	var stall := Stall.new()
	stall.trade = trade
	stall.way_in = way_in
	_put_down(stall, place)


func _put_down(stall: Stall, place: Transform3D) -> void:
	stall.name = "Stall%d" % _stalls.size()
	stall.transform = place
	add_child(stall)
	_stalls.append(stall)


## Of what one walks on, for whoever builds a deck of their own as well.
static func make_material(is_deck: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WAY_SHADER
	material.set_shader_parameter("is_deck", 1.0 if is_deck else 0.0)
	return material


## One post on alternate sides, all of them one MultiMesh.
func _put_up_lamps(root: Node3D, way: WayLine, ground: GroundHeight) -> void:
	var is_deck := way.kind == WayLine.Kind.DECK
	var height := DECK_LAMP_HEIGHT if is_deck else LAMP_HEIGHT
	var post := MassBuilder.new()
	var paint := DeckBuilder.Paint.new(way.points[0].y)
	var is_above := WorldSystems.get_stratum_by_height(way.points[0].y) == WorldSystems.Stratum.GLARE
	var dark := paint.dark if is_above else DARK
	var steel := paint.steel if is_above else STEEL
	post.box(Vector3(0.34, 0.7, 0.34), Vector3(0.0, 0.35, 0.0), dark)
	post.box(Vector3(0.14, height, 0.14), Vector3(0.0, height * 0.5, 0.0), steel)
	post.box(Vector3(LAMP_REACH, 0.1, 0.1), Vector3(-LAMP_REACH * 0.5, height, 0.0), steel)
	post.box(Vector3(0.1, 0.9, 0.08), Vector3(-0.35, height - 0.4, 0.0), steel, Basis(Vector3.BACK, 0.75))
	post.box(Vector3(0.95, 0.14, 0.34), Vector3(-LAMP_REACH, height, 0.0), dark)
	post.lamp(Vector3(0.8, 0.05, 0.26), Vector3(-LAMP_REACH, height - 0.09, 0.0), LAMP_COLOR, 7.5)
	var places := get_lamp_places(way)
	for i in places.size():
		if way.kind == WayLine.Kind.PATH:
			places[i].origin.y = ground.at(Vector2(places[i].origin.x, places[i].origin.z)) - 0.1
		_lights.add(places[i] * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-LAMP_REACH, height - 0.2, 0.0)))
	Copies.add(root, "Lamps", post.get_mesh(), places, NIGHT_PAINT, true)


## On alternate sides of a way, except where a quarter has its floors and lamps of its own.
## The planner asks as well: nothing goes where a post is.
static func get_lamp_places(way: WayLine) -> Array[Transform3D]:
	var count := roundi(way.get_length() / way.lamp_step)
	var aside := way.half_width - 0.35 if way.kind != WayLine.Kind.PATH else way.half_width + 0.4
	var places: Array[Transform3D] = []
	for i in count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var place := way.place(way.get_length() * (i + 0.5) / count, side * aside)
		place.basis = Basis(Vector3.UP, place.basis.get_euler().y + (0.0 if side > 0.0 else PI))
		if WayMap.get_room_to_quarters(place.origin) > 0.5:
			places.append(place)
	return places


## Where a bus comes down, to the right of it.
func _build_docks(airway: Airway) -> int:
	_docks[airway] = []
	for i in airway.dock_at.size():
		var berth := airway.place_berth(i)
		var dock := Dock.new()
		dock.name = "%s_%s%d" % [airway.bus_line.get_slice(" ", 0), airway.dock_titles[i].to_pascal_case(), i]
		dock.title = airway.dock_titles[i]
		dock.is_on_ground = not airway.docks_on_street and WorldSystems.find_deck_level(berth.origin.y) < 0
		dock.way_in = airway.dock_ways.slice(i * Airway.LEGS, (i + 1) * Airway.LEGS)
		dock.transform = berth * Transform3D(Basis.IDENTITY, Vector3(Dock.FROM_BUS, -Dock.STEP, 0.0))
		add_child(dock)
		_docks[airway].append(dock)
	return airway.dock_at.size()


## Down to the ice, for whoever has business there or has fallen on it.
func _add_service_lift(place: Transform3D) -> void:
	var down := WorldSystems.DECK_LEVEL - WorldSystems.SEA_LEVEL
	var lift := Lift.new(down - 0.02)
	lift.transform = place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02 - down, 0.0))
	lift.name = "ServiceLift%d" % get_child_count()
	add_child(lift)
