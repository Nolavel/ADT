extends RefCounted

# The blade and the wet film use the same distance up the bowed windscreen.
# A pair of folding links keeps the shoe parallel to the cowl.
enum Mode { AUTO, INTERVAL, RUN, OFF }
const PERIOD := 1.22
const WIDTH := 0.531
const THROW := 0.727
const LINK := 0.374

var mode := Mode.AUTO
var position := 0.0
var wet := 0.0
var _time := 0.0
var _rest := 0.0
var _cleared := 0.0
var _glass: Array[ShaderMaterial]
var _arm := MeshInstance3D.new()
var _strip := ImmediateMesh.new()


func _init(model: Node3D, glass: Array[ShaderMaterial]) -> void:
	_glass = glass
	var rubber := StandardMaterial3D.new()
	rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
	rubber.vertex_color_use_as_albedo = true
	rubber.roughness = 0.49
	rubber.metallic = 0.44
	_arm.material_override = rubber
	_arm.mesh = _strip
	_arm.name = "Wiper"
	_arm.visible = false
	_arm.visibility_range_end = 15.0
	_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(_arm)
	for face in glass:
		face.set_shader_parameter(&"blade", Vector2(WIDTH, THROW))


func cycle() -> void:
	mode = ((mode + 1) % Mode.size()) as Mode
	_rest = 0.0


func advance(delta: float, mist: float, occupied: bool) -> void:
	var before := wet
	var old_clear := _cleared
	wet = move_toward(wet, smoothstep(0.15, 0.89, mist), delta * (0.46 if mist > 0.2 else 0.091))
	_cleared = move_toward(_cleared, 0.0, delta * (0.11 + wet * 0.23))
	_rest = maxf(0.0, _rest - delta)
	var auto := mode == Mode.AUTO and wet > 0.21
	var was_moving := _time > 0.0
	if was_moving or (occupied and _rest <= 0.0 and (auto or mode in [Mode.INTERVAL, Mode.RUN])):
		_time += delta
		if _time >= PERIOD:
			_time = 0.0
			_cleared = 1.0
			_rest = 2.65 if mode == Mode.INTERVAL else (2.1 * (1.0 - wet) if auto else 0.0)
		position = 0.5 - 0.5 * cos(TAU * _time / PERIOD)
		_arm.visible = position > 0.009
		if _arm.visible:
			_draw(position * THROW)
	if not was_moving and _time == 0.0 and before == wet and old_clear == _cleared:
		return
	var film := Vector4(wet, position, _cleared, float(_time >= PERIOD * 0.5))
	for face in _glass:
		face.set_shader_parameter(&"film", film)


# Quintic fit to surface 1 of Coach (X and bowed Z in metres). The maximum
# fit residual on the sweep grid is 3.5 mm, under the flexible rubber lip.
func _point(x: float, travel: float, stand: float) -> Vector3:
	var u := x * x / (WIDTH * WIDTH)
	var v := travel / THROW
	var a := 0.98711 + v * (0.02208 + v * (-0.32240 + v * (2.02617 + v * (-2.27256 + 0.78863 * v))))
	var b := -0.00642 + v * (-0.15433 + v * (1.23469 + v * (-1.82510 + 0.77852 * v)))
	var c := -0.02403 + v * (0.24989 + v * (-0.48756 + 0.25429 * v))
	var d := -0.00913 + v * (0.02939 - 0.00569 * v)
	var height := a + u * (b + u * (c + u * (d + u * (0.01007 - 0.03828 * v))))
	return Vector3(x, height + stand, -1.148 + 0.46 * x * x + travel)


func _draw(distance: float) -> void:
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_link(Vector2(-WIDTH, distance), Vector2(WIDTH, distance), 0.009, 0.006, 28, Color("10151c"))
	_link(Vector2(-0.43, distance), Vector2(0.43, distance), 0.004, 0.015, 20, Color("61666c"))
	var fold := sqrt(LINK * LINK - distance * distance * 0.25)
	for side: float in [-1.0, 1.0]:
		var base := Vector2(side * 0.134, 0.0)
		var elbow := base + Vector2(side * fold, distance * 0.5)
		_link(base, elbow, 0.009, 0.019, 12, Color("30343a"))
		_link(elbow, base + Vector2(0, distance), 0.006, 0.019, 12, Color("282b30"))
	_strip.surface_end()


func _link(a: Vector2, b: Vector2, width: float, stand: float, pieces: int, tint: Color) -> void:
	var across := a.direction_to(b).orthogonal() * width
	var left: Vector3
	var right: Vector3
	_strip.surface_set_color(tint)
	_strip.surface_set_normal(Vector3.UP)
	for i in pieces + 1:
		var p := a.lerp(b, float(i) / pieces)
		var l := _point(p.x + across.x, p.y + across.y, stand)
		var r := _point(p.x - across.x, p.y - across.y, stand)
		if i > 0:
			for vertex: Vector3 in [left, right, l, l, right, r]:
				_strip.surface_add_vertex(vertex)
		left = l
		right = r
