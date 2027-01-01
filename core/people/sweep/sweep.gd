# =============================================================================
# sweep.gd — Sweep: a ring of light goes over somebody from the feet to the crown, and what was
# on them or wrong with them is not any more.
#
# How the Manifold cleans and mends (ShopCounter): nobody touches anybody. They stand still for it.
# =============================================================================
extends MeshInstance3D
class_name Sweep

const CLEANS: Color = Color(0.88, 0.97, 1.0)
const MENDS: Color = Color(0.36, 1.0, 0.82)
const WIDE: float = 0.44
const HIGH: float = 1.9
const TAKES: float = 1.9

static var _current: Sweep = null


## Calls `then` when it has passed. False while it is at it already.
static func begin(player: CharacterBody3D, color: Color, then: Callable) -> bool:
	if is_instance_valid(_current):
		return false
	_current = Sweep.new()
	player.add_child(_current)
	_current._run(player, color, then)
	return true


static func is_going_on() -> bool:
	return is_instance_valid(_current)


func _run(player: CharacterBody3D, color: Color, then: Callable) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = WIDE - 0.012
	ring.outer_radius = WIDE + 0.012
	ring.rings = 40
	ring.ring_segments = 5
	mesh = ring
	material_override = IrisAccess.get_light(color)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 1.6
	glow.omni_range = 2.2
	add_child(glow)
	player.set_movement_enabled(false)
	SoundSystems.play_at(&"tube_go", player.global_position)
	var tween := create_tween()
	tween.tween_property(self, ^"position:y", HIGH, TAKES * 0.5).from(0.05).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(then)
	tween.tween_property(self, ^"position:y", 0.05, TAKES * 0.5).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		player.set_movement_enabled(true)
		queue_free())
