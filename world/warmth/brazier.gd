# =============================================================================
# brazier.gd — Brazier: a barrel with a fire in it. In Doggerland people stand round one, and
# whoever stands there gets warm (Warmth).
#
# Barrel, fire, smoke, light and sound. The barrel is solid; it stands where a table has put it
# (QuarterPlanner.add_fire()).
# =============================================================================
extends Node3D
class_name Brazier

const FLAME: Shader = preload("res://vfx/shaders/flame.gdshader")
const HIGH: float = 0.88
const WIDE: float = 0.31
## Metres, from the middle of it.
const REACH: float = 3.0
const RUST: Color = Color("4a2616")
const EMBER: Color = Color("ff6a1e")
const LIGHT: Color = Color("ff8a3c")
const LIGHT_SEEN: float = 42.0

static var _barrel: ArrayMesh = null
static var _sheet: QuadMesh = null


func _ready() -> void:
	add_to_group(Warmth.GROUP)
	set_meta(Warmth.REACH, REACH)
	if _barrel == null:
		_make()
	var barrel := MeshInstance3D.new()
	barrel.mesh = _barrel
	barrel.visibility_range_end = 180.0
	add_child(barrel)
	var flame := MeshInstance3D.new()
	flame.mesh = _sheet
	flame.position.y = HIGH - 0.1
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visibility_range_end = 110.0
	add_child(flame)
	var smoke := Steam.new(Vector2(1.5, 4.6), 0.5, 0.5, Vector2(60.0, 100.0), Color(0.16, 0.14, 0.12))
	smoke.position.y = HIGH + 0.5
	add_child(smoke)
	var light := OmniLight3D.new()
	light.light_color = LIGHT
	light.light_energy = 2.2
	light.omni_range = 6.5
	light.omni_attenuation = 1.4
	light.position.y = HIGH + 0.55
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_SEEN * 0.7
	light.distance_fade_length = LIGHT_SEEN * 0.3
	add_child(light)
	add_child(Hum.new(&"fire", Vector3.UP * HIGH, 0.94 + 0.03 * (get_index() % 5)))


static func _make() -> void:
	const SIDES: int = 10
	const HOLES: int = 4
	var masses := MassBuilder.new()
	for i in SIDES:
		var turn := Basis(Vector3.UP, TAU * i / SIDES)
		var broad := 2.0 * WIDE * tan(PI / SIDES)
		masses.box(Vector3(broad + 0.02, HIGH, 0.03), turn * Vector3(0.0, HIGH * 0.5, WIDE), RUST.darkened(0.16 * (i % 2)), turn)
		for ring: float in [0.06, 0.34, 0.62, HIGH]:
			masses.box(Vector3(broad + 0.05, 0.045, 0.06), turn * Vector3(0.0, ring, WIDE), RUST.darkened(0.45), turn)
	for i in HOLES:
		var turn := Basis(Vector3.UP, TAU * (i + 0.25) / HOLES)
		masses.lamp(Vector3(0.10, 0.12, 0.02), turn * Vector3(0.0, 0.20, WIDE + 0.01), EMBER, 3.0, turn)
	masses.lamp(Vector3(WIDE * 1.5, 0.02, WIDE * 1.5), Vector3(0.0, HIGH - 0.12, 0.0), EMBER, 3.0)
	_barrel = masses.get_mesh()
	_sheet = QuadMesh.new()
	_sheet.size = Vector2(0.85, 1.15)
	_sheet.center_offset = Vector3(0.0, 0.575, 0.0)
	var material := ShaderMaterial.new()
	material.shader = FLAME
	_sheet.material = material
	_sheet.custom_aabb = AABB(Vector3(-0.6, 0.0, -0.6), Vector3(1.2, 1.3, 1.2))
