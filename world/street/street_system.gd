# =============================================================================
# street_system.gd — StreetSystem
#
# Scene-scoped orchestrator (WORLD_SYSTEM_SCRIPTS) for the streets of the caldera
# (StreetMap, data/streets/): cuts the ground to them, lays the asphalt, puts up
# lamps and shelters. Stands before every system that asks how high the ground is.
#
# What drives on them is StreetTraffic.
# =============================================================================
class_name StreetSystem
extends Node3D

const STREET_SHADER: Shader = preload("res://vfx/shaders/street.gdshader")
const NIGHT_PAINT: ShaderMaterial = preload("res://assets/tres/painted_mass_night.tres")

const LAMP_STEP: float = 27.0
const LAMP_HEIGHT: float = 7.0
const LAMP_REACH: float = 2.3
const LAMP_COLOR: Color = Color("ffc27a")
const LAMP_ENERGY: float = 14.0
## Farther than this a lamp only shines and lights nothing.
const LIGHT_RANGE: float = 85.0
## A crossing lies this far behind a stop, so a bus never stands on it.
const CROSSING_BEHIND: float = 16.0

const STEEL: Color = Color("384856")
const DARK: Color = Color("202d35")

var _lights: Array[SpotLight3D] = []
var _shelters: Array[BusShelter] = []


func _ready() -> void:
	name = "StreetSystem"
	GroundGrading.lay(get_tree(), StreetMap.STREETS)
	var ground := GroundHeight.new(get_tree())
	for street in StreetMap.STREETS:
		var root := Node3D.new()
		root.name = street.title.to_pascal_case()
		add_child(root)
		StreetBuilder.new(street, ground).build(root, _make_material(street))
		_put_up_lamps(root, street)
		_put_up_shelters(root, street)
	print("[StreetSystem] Ready: %d streets, %d lamps, %d shelters" % [
		StreetMap.STREETS.size(), _lights.size(), _shelters.size()])


func on_world_ready(context: WorldContext) -> void:
	var lighting := context.get_system(EnvironmentLightingSystem) as EnvironmentLightingSystem
	lighting.city_lights_changed.connect(_on_city_lights_changed)
	_on_city_lights_changed(lighting.city_lights)


## The shelters of a street, in the order of its stops, right side first.
func get_shelters() -> Array[BusShelter]:
	return _shelters


func _on_city_lights_changed(brightness: float) -> void:
	for light in _lights:
		light.visible = brightness > 0.02
		light.light_energy = LAMP_ENERGY * brightness


func _make_material(street: StreetLine) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = STREET_SHADER
	material.set_shader_parameter("road_half", street.road_half)
	var crossings := PackedFloat32Array()
	for stop in street.stops:
		for way: float in [-1.0, 1.0]:
			crossings.append(fposmod(stop + way * CROSSING_BEHIND, street.get_length()))
	material.set_shader_parameter("crossing_count", crossings.size())
	crossings.resize(24)
	material.set_shader_parameter("crossings", crossings)
	return material


## One post on alternate sides, all of them one MultiMesh.
func _put_up_lamps(root: Node3D, street: StreetLine) -> void:
	var post := MassBuilder.new()
	post.box(Vector3(0.34, 0.7, 0.34), Vector3(0.0, 0.35, 0.0), DARK)
	post.box(Vector3(0.14, LAMP_HEIGHT, 0.14), Vector3(0.0, LAMP_HEIGHT * 0.5, 0.0), STEEL)
	post.box(Vector3(LAMP_REACH, 0.1, 0.1), Vector3(-LAMP_REACH * 0.5, LAMP_HEIGHT, 0.0), STEEL)
	post.box(Vector3(0.1, 0.9, 0.08), Vector3(-0.35, LAMP_HEIGHT - 0.4, 0.0), STEEL, Basis(Vector3.BACK, 0.75))
	post.box(Vector3(0.95, 0.14, 0.34), Vector3(-LAMP_REACH, LAMP_HEIGHT, 0.0), DARK)
	post.lamp(Vector3(0.8, 0.05, 0.26), Vector3(-LAMP_REACH, LAMP_HEIGHT - 0.09, 0.0), LAMP_COLOR, 7.5)
	var count := roundi(street.get_length() / LAMP_STEP)
	var aside := street.road_half + 0.5 if street.road_half > 0.0 else street.walk - 0.4
	var up := StreetBuilder.KERB if street.road_half > 0.0 else 0.0
	var places: Array[Transform3D] = []
	for i in count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var place := street.place(street.get_length() * (i + 0.5) / count, side * aside, up)
		place.basis = Basis(Vector3.UP, place.basis.get_euler().y + (0.0 if side > 0.0 else PI))
		places.append(place)
		var light := SpotLight3D.new()
		light.transform = place * Transform3D(
				Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-LAMP_REACH, LAMP_HEIGHT - 0.2, 0.0))
		light.light_color = LAMP_COLOR
		light.spot_range = LAMP_HEIGHT * 2.2
		light.spot_angle = 66.0
		light.spot_attenuation = 0.8
		light.spot_angle_attenuation = 0.7
		light.distance_fade_enabled = true
		light.distance_fade_begin = LIGHT_RANGE - 20.0
		light.distance_fade_length = 20.0
		root.add_child(light)
		_lights.append(light)
	var instance := MultiMeshInstance3D.new()
	instance.name = "Lamps"
	instance.multimesh = post.multiply(places)
	instance.material_override = NIGHT_PAINT
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(instance)


## Two for every stop, each on the right of the traffic it serves.
func _put_up_shelters(root: Node3D, street: StreetLine) -> void:
	for i in street.stops.size():
		for side: float in [1.0, -1.0]:
			var shelter := BusShelter.new()
			shelter.name = "%s_%s" % [street.stop_titles[i].to_pascal_case(), "R" if side > 0.0 else "L"]
			shelter.title = street.stop_titles[i]
			var place := street.place(street.stops[i], side * (street.get_half_width() - 0.75), StreetBuilder.KERB)
			shelter.transform = Transform3D(
					Basis(Vector3.UP, place.basis.get_euler().y + (0.0 if side > 0.0 else PI)), place.origin)
			root.add_child(shelter)
			_shelters.append(shelter)
