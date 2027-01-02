# =============================================================================
# camera_follow.gd
# Camera3D — хост. Держит саму камеру, слушает PlayerState.mode_changed
# и переключает активный компонент поведения (см. camera/components/).
# Shake применяется поверх результата активного компонента, как чистое
# аддитивное смещение (см. CameraShakeComponent) — сюда никогда не пишет
# напрямую ни один компонент.
#
# MENU обрабатывается отдельно от компонентов: камера просто плавно
# отъезжает в menu_pause_offset и замирает, пока PlayerState.mode == MENU,
# а при выходе возвращается туда, где был активный компонент.
#
# STATUS/INVENTORY/CRAFTING/MAP-состояния камеры убраны полностью
# (см. историю проекта) — будем пересматривать подход к ним отдельно позже.
# X-Ray-система убрана полностью.
#
# The scene sets physics_interpolation_mode = OFF on this node, and it has to
# stay off: this camera already smooths itself exponentially in _physics_process
# and then writes its own global_transform in _process (plus the additive shake),
# so the engine's interpolation on top would be a second smoother fighting the
# first — the transform it would blend from is one this file has already blended.
# =============================================================================
extends Camera3D

@export var target: Node3D

@export_group("MENU_PAUSE")
@export var menu_pause_offset: Vector3 = Vector3(0, 1.5, -5.0)
@export var menu_pause_pitch_deg: float = -7.5
@export var menu_pause_transition_duration: float = 0.6

@export_group("Shake")
@export var shake_enabled_in_game_only: bool = true
@export var shake_area: NodePath


@onready var lbl_current_mode: Label = $CameraSettings/VBoxContainer/CurrentMode
@onready var lbl_orbital: Label = $CameraSettings/VBoxContainer/Orbital
@onready var lbl_follow: Label = $CameraSettings/VBoxContainer/Follow

# === Компоненты по PlayerState.Mode ===
var _on_foot: OnFootCameraComponent
var _seated: SeatedCameraComponent
var _flying: FlightCameraComponent
var _active_component: Node

var _shake: CameraShakeComponent

## Публичный геттер. Единственный потребитель сегодня —
## ui/debug/stream_debug_panel.gd (состояние lock-on). Линейка зума, которая
## его завела, удалена вместе с изо-камерой.
func get_on_foot_component() -> OnFootCameraComponent:
	return _on_foot


func in_fitted_cockpit() -> bool:
	return _seated != null and _active_component == _seated and _seated.in_fitted_cockpit()

# === MENU / переход между состояниями (только GAME <-> MENU_PAUSE) ===
enum CameraState { GAME, MENU_PAUSE }
var current_state: CameraState = CameraState.GAME
var saved_game_transform: Transform3D

var state_animating: bool = false
var state_anim_time: float = 0.0
var state_start_transform: Transform3D
var state_target_transform: Transform3D
var state_duration: float = 0.6

## The metro car, bus or lift the player is in, or null.
var _carriage: Carriage = null
## The camera as the last tick left it, without shake.
var _in_tick: Transform3D

# --- Additive CameraJuice (recoil kick, damage roll, landing dip) ---
var _recoil_pitch_deg: float = 0.0
var _damage_roll_deg: float = 0.0
var _land_dip_y: float = 0.0
var _land_dip_vel: float = 0.0
var _last_hp: float = -1.0
var _last_mag_rounds: Dictionary = {}


func _ready() -> void:
	projection = PROJECTION_PERSPECTIVE

	add_to_group(&"follow_camera")
	_on_foot = OnFootCameraComponent.new()
	_on_foot.camera = self
	_on_foot.lbl_current_mode = lbl_current_mode
	_on_foot.lbl_orbital = lbl_orbital
	_on_foot.lbl_follow = lbl_follow
	add_child(_on_foot)

	_seated = SeatedCameraComponent.new()
	_seated.camera = self
	_seated.on_foot = _on_foot
	add_child(_seated)

	_flying = FlightCameraComponent.new()
	_flying.camera = self
	_flying.on_foot = _on_foot
	add_child(_flying)

	_shake = CameraShakeComponent.new()
	add_child(_shake)

	if shake_area:
		var area = get_node_or_null(shake_area)
		if area:
			area.shake_cam_process.connect(_on_shake_cam_process)
			area.stop_shake_cam_process.connect(_on_stop_shake_cam_process)
			print("✅ Камера подключена к Area3D для ShakeCam")

	PlayerState.mode_changed.connect(_on_player_state_mode_changed)
	_switch_active_component(PlayerState.mode)

	make_current()


func _process(delta: float) -> void:
	if not target:
		return

	# Меню-анимация и MENU_PAUSE — кадровые (визуальные твины), остаются здесь.
	if state_animating:
		_update_state_animation(delta)
		_draw_in_carriage(global_transform)
		_apply_shake_on_top(delta)
		return

	if current_state == CameraState.MENU_PAUSE:
		global_transform = state_target_transform
		if not shake_enabled_in_game_only:
			_apply_shake_on_top(delta)
		return

	# GAME: следование камеры ушло в _physics_process (см. ниже).
	# Здесь в GAME только shake поверх уже посчитанной физикой трансформации.
	_draw_in_carriage(_in_tick)
	_apply_shake_on_top(delta)


func _physics_process(delta: float) -> void:
	if not target:
		return
	_follow_sitting()
	_carriage = Carriage.carrying(target) \
			if _active_component in [_on_foot, _seated, _flying] else null
	_on_foot.room = _carriage
	if _carriage != null:
		_on_foot.ride_along(_carriage)
		state_start_transform = _carriage.carry(state_start_transform)
		state_target_transform = _carriage.carry(state_target_transform)
	if state_animating or current_state == CameraState.MENU_PAUSE:
		return   # в эти состояния камера пишется из _process

	# Следование считаем в фиксированном такте — dt здесь всегда стабилен,
	# поэтому exp-сглаживание идёт ровными шагами (лог 2026-07-22: в _process
	# dt плясал 0.022↔0.032 и колбасил камеру на дистанции при гладкой цели).
	if _active_component and _active_component.has_method("update"):
		_active_component.update(delta)
	_in_tick = global_transform


## On foot there are two views: standing and on a seat.
func _follow_sitting() -> void:
	if PlayerState.mode != PlayerState.Mode.ON_FOOT:
		return
	var wanted := _get_wanted_on_foot()
	if _active_component != wanted:
		_switch_active_component(PlayerState.mode)


## On foot is also on a seat and in a tube.
func _get_wanted_on_foot() -> Node:
	if target == null:
		return _on_foot
	if TubeFlight.flying(target) != null:
		return _flying
	return _seated if Sitting.of(target).is_sitting() else _on_foot


## A train covers a metre in a tick and is drawn in between. The camera on board
## has to be drawn in the same place of it, or the walls shake around the player.
## The same goes for a car.
func _draw_in_carriage(in_tick: Transform3D) -> void:
	if is_instance_valid(_carriage):
		global_transform = _carriage.to_drawn(in_tick)
	elif is_instance_valid(PlayerState.current_hover):
		var car := PlayerState.current_hover
		global_transform = car.get_global_transform_interpolated() \
				* (car.global_transform.affine_inverse() * in_tick)


## Shake считается ПОСЛЕ того как компонент/анимация уже посчитали базовую
## трансформацию камеры на этот кадр — поэтому shake не может накопиться
## и не может оставить смещение, если вдруг перестанет вызываться.
func _apply_shake_on_top(delta: float) -> void:
	_shake.update(delta)
	if _shake.is_active():
		global_position += _shake.get_offset()
		global_rotation += _shake.get_rotation_offset()

	# Damped additive recoil kick, damage roll, and vertical landing dip.
	var dt: float = minf(delta, 1.0 / 30.0)
	_recoil_pitch_deg = lerpf(_recoil_pitch_deg, 0.0, Smoothing.damp_factor(14.0, dt))
	_damage_roll_deg = lerpf(_damage_roll_deg, 0.0, Smoothing.damp_factor(11.0, dt))
	if absf(_land_dip_y) > 0.0005 or absf(_land_dip_vel) > 0.001:
		var acc: float = -_land_dip_y * 190.0 - _land_dip_vel * 22.0
		_land_dip_vel += acc * dt
		_land_dip_y += _land_dip_vel * dt
	else:
		_land_dip_y = 0.0
		_land_dip_vel = 0.0

	if absf(_land_dip_y) > 0.0005:
		global_position.y += _land_dip_y
	if absf(_recoil_pitch_deg) > 0.01 or absf(_damage_roll_deg) > 0.01:
		global_rotation += Vector3(deg_to_rad(_recoil_pitch_deg), 0.0, deg_to_rad(_damage_roll_deg))


# ============================================
# ПЕРЕКЛЮЧЕНИЕ АКТИВНОГО КОМПОНЕНТА ПО PlayerState.Mode
# ============================================
func _switch_active_component(mode) -> void:
	if _active_component and _active_component.has_method("exit"):
		_active_component.exit()

	match mode:
		PlayerState.Mode.ON_FOOT:
			_active_component = _get_wanted_on_foot()
		PlayerState.Mode.HOVER:
			_active_component = _seated
		_:
			_active_component = null

	if _active_component and _active_component.has_method("enter"):
		_active_component.enter()


func _on_player_state_mode_changed(old_mode, new_mode) -> void:
	# The world goes away with somebody at the wheel: they get out, nobody looks on.
	if not is_inside_tree():
		return
	if new_mode == PlayerState.Mode.MENU:
		_transition_to_menu()
		return

	if old_mode == PlayerState.Mode.MENU:
		_return_to_game()

	_switch_active_component(new_mode)


# ============================================
# УНИФИЦИРОВАННАЯ АНИМАЦИЯ GAME <-> MENU_PAUSE (25% - 50% - 25%)
# ============================================
func _update_state_animation(delta: float) -> void:
	state_anim_time += delta
	var t: float = 0.0
	var phase1 = state_duration * 0.33
	var phase2 = state_duration * 0.67

	if state_anim_time < phase1:
		var progress = state_anim_time / phase1
		t = progress * 0.25
	elif state_anim_time < phase2:
		var progress = (state_anim_time - phase1) / (phase2 - phase1)
		t = 0.25 + progress * 0.5
	elif state_anim_time < state_duration:
		var progress = (state_anim_time - phase2) / (state_duration - phase2)
		t = 0.75 + progress * 0.25
	else:
		t = 1.0
		state_animating = false

	var te = t * t * (3.0 - 2.0 * t)
	var interp_pos = state_start_transform.origin.lerp(state_target_transform.origin, te)
	var start_quat = Quaternion(state_start_transform.basis)
	var target_quat = Quaternion(state_target_transform.basis)
	var interp_quat = start_quat.slerp(target_quat, te)
	global_transform = Transform3D(Basis(interp_quat), interp_pos)

	if not state_animating:
		global_transform = state_target_transform


func _transition_to_menu() -> void:
	if current_state == CameraState.MENU_PAUSE:
		return

	saved_game_transform = global_transform
	current_state = CameraState.MENU_PAUSE

	var frozen_pos = target.global_position
	var frozen_yaw = target.rotation.y

	var local_offset = menu_pause_offset.rotated(Vector3.UP, frozen_yaw)
	var target_pos = frozen_pos + local_offset

	var rot = Basis()
	rot = rot.rotated(Vector3.RIGHT, deg_to_rad(menu_pause_pitch_deg))
	rot = rot.rotated(Vector3.UP, frozen_yaw + PI)

	state_start_transform = global_transform
	state_target_transform = Transform3D(rot, target_pos)
	state_anim_time = 0.0
	state_duration = menu_pause_transition_duration
	state_animating = true


func _return_to_game() -> void:
	if current_state == CameraState.GAME:
		return

	current_state = CameraState.GAME

	state_start_transform = global_transform
	state_target_transform = saved_game_transform
	state_anim_time = 0.0
	state_duration = 0.6
	state_animating = true


# ============================================
# CAMERA SHAKE — публичный API, делегирует в CameraShakeComponent
# ============================================
func _on_shake_cam_process(amplitude: float, time: float) -> void:
	if shake_enabled_in_game_only and current_state != CameraState.GAME:
		return
	_shake.start(amplitude, time)


func _on_stop_shake_cam_process() -> void:
	_shake.stop()


## He is somewhere else from one moment to the next, and looks that way (Rooms).
func come_along(yaw: float) -> void:
	_on_foot.come_along(yaw)


func add_impulse_shake(strength: float = 1.0) -> void:
	if shake_enabled_in_game_only and current_state != CameraState.GAME:
		return
	_shake.add_impulse(strength)


func add_landing_impact(impact_speed: float) -> void:
	if shake_enabled_in_game_only and current_state != CameraState.GAME:
		return
	var norm: float = clampf((impact_speed - 3.0) / 11.0, 0.0, 1.0)
	if norm <= 0.02:
		return
	_land_dip_vel -= lerpf(0.85, 2.8, norm)
	if norm >= 0.35:
		_shake.add_impulse(lerpf(0.18, 0.72, norm))


# ============================================
# ПУБЛИЧНОЕ API
# ============================================
func set_target_reference(p: Node3D) -> void:
	target = p
	if _on_foot:
		_on_foot.target = p
		_on_foot.setup()
	_seated.target = p
	_flying.target = p
	_bind_target_juice(p)
	print("✅ SystemCamera: target назначен")


func _bind_target_juice(p: Node3D) -> void:
	if p == null:
		return
	var health := p.get_node_or_null(^"HealthComponent") as HealthComponent
	if health != null:
		_last_hp = health.current_health
		if not health.health_changed.is_connected(_on_target_health_changed):
			health.health_changed.connect(_on_target_health_changed)
	var weapon := p.get_node_or_null(^"WeaponComponent") as WeaponComponent
	if weapon != null and not weapon.ammo_changed.is_connected(_on_target_ammo_changed):
		weapon.ammo_changed.connect(_on_target_ammo_changed)


func _on_target_health_changed(current: float, _maximum: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp:
		var lost: float = _last_hp - current
		var strength: float = clampf(lost / 28.0, 0.32, 0.95)
		add_impulse_shake(strength)
		_damage_roll_deg = (-1.0 if randf() < 0.5 else 1.0) * lerpf(1.4, 3.6, strength)
	_last_hp = current


func _on_target_ammo_changed(item_id: StringName, rounds: int, _capacity: int, _reserve: int) -> void:
	var prev: int = int(_last_mag_rounds.get(item_id, rounds))
	_last_mag_rounds[item_id] = rounds
	if rounds < prev:
		# Crisp upward recoil kick + subtle micro-shake on every shot.
		_recoil_pitch_deg = minf(_recoil_pitch_deg + 2.1, 4.8)
		add_impulse_shake(0.26)
