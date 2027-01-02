# =============================================================================
# gust_dust.gd — GustDust: what one sees of a wind: dust along the floor, and scraps of paper.
# =============================================================================
extends Node3D
class_name GustDust

enum Kind { STREAK, CLOUD, SCRAP }

const LASTS: float = 1.1
const ROOM: Vector3 = Vector3(7.0, 0.7, 7.0)

var _kinds: Array[GPUParticles3D] = []


func _ready() -> void:
	_add(90, Vector2(0.45, 0.014), Color(0.86, 0.80, 0.70, 0.20), Vector2(11.0, 19.0), Kind.STREAK)
	_add(34, Vector2(1.7, 1.1), Color(0.78, 0.72, 0.62, 0.13), Vector2(6.0, 13.0), Kind.CLOUD)
	_add(26, Vector2(0.10, 0.07), Color(0.80, 0.76, 0.66, 1.0), Vector2(5.0, 12.0), Kind.SCRAP)


func blow(over: Vector3, dir: Vector3) -> void:
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), over + Vector3.UP * 0.75 - dir * 4.0)
	for kind in _kinds:
		kind.restart()
		kind.emitting = true


## Streaks lie along the way they fly, scraps tumble.
func _add(count: int, size: Vector2, color: Color, pace: Vector2, kind: Kind) -> void:
	var is_streak := kind == Kind.STREAK
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = ROOM
	how.direction = Vector3.FORWARD
	how.spread = 7.0 if is_streak else 22.0
	how.initial_velocity_min = pace.x
	how.initial_velocity_max = pace.y
	how.gravity = Vector3(0.0, -3.4, 0.0) if kind == Kind.SCRAP else Vector3.ZERO
	how.damping_min = 3.0
	how.damping_max = 8.0
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 1.4
	how.particle_flag_align_y = is_streak
	if not is_streak:
		how.angle_min = -180.0
		how.angle_max = 180.0
		var spin := 500.0 if kind == Kind.SCRAP else 40.0
		how.angular_velocity_min = -spin
		how.angular_velocity_max = spin
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade.add_point(0.12, Color.WHITE)
	fade.add_point(0.6, Color.WHITE)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	how.color_ramp = ramp
	var look := StandardMaterial3D.new()
	look.albedo_color = color
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED if is_streak else BaseMaterial3D.BILLBOARD_PARTICLES
	if kind == Kind.CLOUD:
		look.albedo_texture = _make_puff()
		how.scale_curve = _make_growth()
	var sheet := QuadMesh.new()
	## Along Y: that is what turns with the way it goes.
	sheet.size = Vector2(size.y, size.x) if is_streak else size
	sheet.material = look
	var some := GPUParticles3D.new()
	some.amount = count
	some.lifetime = LASTS
	some.one_shot = true
	some.explosiveness = 0.82
	some.emitting = false
	some.process_material = how
	some.draw_pass_1 = sheet
	some.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	some.visibility_aabb = AABB(Vector3(-16.0, -6.0, -30.0), Vector3(32.0, 14.0, 44.0))
	add_child(some)
	_kinds.append(some)


static func _make_puff() -> GradientTexture2D:
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var puff := GradientTexture2D.new()
	puff.gradient = soft
	puff.width = 64
	puff.height = 64
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.96, 0.5)
	return puff


static func _make_growth() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.0))
	var growth := CurveTexture.new()
	growth.curve = curve
	return growth
