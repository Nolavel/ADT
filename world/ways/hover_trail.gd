# =============================================================================
# hover_trail.gd — HoverTrail: the light the engines of a car leave behind them, for as long as it
# flies fast. It shows the way it slid, not the way it points.
#
# A child of the car, drawn in the world. Strips made anew every frame out of the last places the
# engines were at; for the one car somebody flies.
# =============================================================================
extends MeshInstance3D
class_name HoverTrail

const GLOW: Shader = preload("res://vfx/shaders/hover_trail.gdshader")
const LASTS: float = 0.7
## Metres a second: from there on one sees it, and there it is all there.
const SHOWS: Vector2 = Vector2(14.0, 34.0)
const WIDE: float = 0.09
const YOUNG: Color = Color(1.0, 0.66, 0.26)
const OLD: Color = Color(0.95, 0.07, 0.03)
const LEAST_STEP: float = 0.35

## Where the engines are, in the car's space.
var engines: Array[Vector3] = []
## An exposed nozzle has a visible plume beside the chase camera. Join the
## newest sample to it, including between distance-spaced history samples.
var attached := false

var _strips := ImmediateMesh.new()
## The oldest first: a place for every engine, then when it was there and how bright.
var _places: Array[PackedVector3Array] = []
var _when: PackedFloat32Array = PackedFloat32Array()
var _bright: PackedFloat32Array = PackedFloat32Array()
var _now: float = 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _strips
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var material := ShaderMaterial.new()
	material.shader = GLOW
	if attached:
		material.set_shader_parameter(&"near", Vector2(0.45, 1.75))
		material.set_shader_parameter(&"energy", 0.96)
	material_override = material
	extra_cull_margin = 80.0


## Every drawn frame: where the car is drawn, and how fast it goes, 0 when nobody flies it.
func follow(car: Transform3D, pace: float, delta: float) -> void:
	_now += delta
	while not _when.is_empty() and _now - _when[0] > LASTS:
		_places.remove_at(0)
		_when.remove_at(0)
		_bright.remove_at(0)
	var bright := smoothstep(6.0, 28.0, pace) if attached else smoothstep(SHOWS.x, SHOWS.y, pace)
	var temporary := false
	if bright > 0.0 or not _bright.is_empty() and _bright[-1] > 0.0:
		var here := PackedVector3Array()
		for engine in engines:
			here.append(car * engine)
		var gap := INF if _places.is_empty() else _places[-1][0].distance_to(here[0])
		if attached and gap > maxf(4.0, pace * delta * 2.0 + 1.0):
			_places.clear()
			_when.clear()
			_bright.clear()
		temporary = attached and gap > 0.001 and gap <= LEAST_STEP
		if temporary or gap > LEAST_STEP:
			_places.append(here)
			_when.append(_now)
			_bright.append(bright)
	_draw()
	if temporary:
		_places.pop_back()
		_when.resize(_when.size() - 1)
		_bright.resize(_bright.size() - 1)


func _draw() -> void:
	_strips.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if _when.size() < 3 or camera == null:
		return
	var eye := camera.global_position
	for engine in engines.size():
		_strips.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _when.size():
			var at := _places[i][engine]
			var along := _places[mini(i + 1, _when.size() - 1)][engine] - _places[maxi(i - 1, 0)][engine]
			var across := along.cross(eye - at).normalized() * WIDE
			var young := 1.0 - (_now - _when[i]) / LASTS
			var color := OLD.lerp(YOUNG, young * young) * _bright[i] * young
			for side: float in [-1.0, 1.0]:
				_strips.surface_set_color(Color(color.r, color.g, color.b, 1.0))
				_strips.surface_set_uv(Vector2(side * 0.5 + 0.5, 0.0))
				_strips.surface_add_vertex(at + across * side)
		_strips.surface_end()
