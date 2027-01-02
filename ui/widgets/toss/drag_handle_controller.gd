# =============================================================================
# drag_handle_controller.gd
# ## RU: Контроллер drag-handle. Отпустил с толчком — хэндл летит к той цели,
#        что ближе всего по направлению толчка, и гарантированно попадает.
#        Отпустил без движения — интеракт по цели под хэндлом (если есть).
# ## ENG: Drag-handle controller. Release with a nudge — the handle flies to
#         whichever target best matches the nudge direction and always lands.
#         Release without motion — interact with the target underneath, if any.
#
# Рассчитан на НЕПОДВИЖНУЮ россыпь целей: выбор идёт по направлению и
# расстоянию. Для барабана главного меню он не подходит — там цель одна и она
# двигается, поэтому у барабана свой контроллер (revolver_hammer_controller.gd).
#
# Morph (optional): a MorphIcon parented under the handle, driven from Phase:
#   IDLE / FLYING → LINE
#   DRAGGING      → CIRCLE
# Typed against the MorphIcon base, never a concrete morph — a second morph
# is a new script under ui/widgets/morphs/ and nothing here changes.
# =============================================================================
extends Node
class_name DragHandleController

signal target_interacted(target: DragTargetButton)
## Emitted whenever the internal phase changes. Useful for external visuals.
signal phase_changed(phase: int)

@export var nearest_radius: float = 130.0
## RU: Минимальная скорость толчка (px/сек), чтобы засчитать направление
## ENG: Minimum nudge speed (px/sec) for the direction to register
@export var nudge_threshold: float = 6.0
## RU: Время полёта до цели, сек / ENG: flight duration to the target, sec
@export var flight_time: float = 0.18

enum Phase { IDLE, DRAGGING, FLYING }

## RU: Окно усреднения скорости, сек / ENG: velocity averaging window, sec
const SAMPLE_WINDOW: float = 0.09

var handle: Control
var targets: Array[DragTargetButton] = []
## Optional morph icon. Null is the normal, silent case.
var morph: MorphIcon = null

const TRACER_INTERVAL: float = 2.6
const TRACER_DURATION: float = 0.52

var _phase: int = Phase.IDLE
var _handle_home: Vector2 = Vector2.ZERO
var _grab_offset: Vector2 = Vector2.ZERO
var _samples: Array[Dictionary] = []
var _velocity: Vector2 = Vector2.ZERO
## RU: Блокировка захвата на время переходов между экранами
## ENG: Blocks grabbing while screens are transitioning
var _locked: bool = false
var _handle_hovered: bool = false
var _guide_alpha: float = 0.0
var _tracer_cooldown: float = 0.9
var _tracer_progress: float = -1.0
var _tracer_target_idx: int = 0
var _guide_overlay: Control = null


# -----------------------------------------------------------------------------

func setup(p_handle: Control, p_targets: Array, p_morph: MorphIcon = null, p_allow_direct_click: bool = true) -> void:
	handle = p_handle
	morph = p_morph
	targets.clear()
	for t in p_targets:
		if t is DragTargetButton:
			var dt := t as DragTargetButton
			targets.append(dt)
			if p_allow_direct_click:
				dt.enable_direct_click()
				dt.pressed.connect(func() -> void: fly_to_target(dt))
	_handle_home = handle.position
	handle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	handle.button_down.connect(_on_handle_down)
	handle.button_up.connect(_on_handle_up)
	handle.mouse_entered.connect(_on_handle_mouse_entered)
	handle.mouse_exited.connect(_on_handle_mouse_exited)
	_attach_guide_overlay()
	_sync_morph()


func _attach_guide_overlay() -> void:
	if handle == null or _guide_overlay != null:
		return
	var host := handle.get_parent() as Control
	if host == null:
		return
	_guide_overlay = Control.new()
	_guide_overlay.name = "TossGuideOverlay"
	_guide_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guide_overlay.draw.connect(_draw_guide_overlay)
	host.add_child(_guide_overlay)
	var insert_idx: int = handle.get_index()
	for t: DragTargetButton in targets:
		if t.get_parent() == host:
			insert_idx = mini(insert_idx, t.get_index())
	host.move_child(_guide_overlay, insert_idx)


func refresh_home() -> void:
	if handle != null and _phase == Phase.IDLE:
		_handle_home = handle.position
	for t in targets:
		t.refresh_home_position()


func fly_to_target(target: DragTargetButton) -> void:
	if _locked or _phase != Phase.IDLE or target == null:
		return
	SoundSystems.play(&"menu_tick")
	_fly_to(target)


func _process(delta: float) -> void:
	if _phase == Phase.DRAGGING:
		_process_drag(delta)

	if _guide_overlay == null or handle == null or not handle.is_visible_in_tree():
		return

	var needs_redraw: bool = false
	var target_guide: float = 1.0 if (_handle_hovered or _phase == Phase.DRAGGING) else 0.0
	if absf(_guide_alpha - target_guide) > 0.005:
		_guide_alpha = lerpf(_guide_alpha, target_guide, minf(1.0, delta * 9.0))
		needs_redraw = true

	if _tracer_progress >= 0.0:
		_tracer_progress += delta / TRACER_DURATION
		needs_redraw = true
		if _tracer_progress >= 1.0:
			_tracer_progress = -1.0
			_tracer_cooldown = TRACER_INTERVAL
			_advance_tracer_target()
	elif _phase == Phase.IDLE and not _locked and not targets.is_empty():
		_tracer_cooldown -= delta
		if _tracer_cooldown <= 0.0:
			_tracer_progress = 0.0
			needs_redraw = true

	if _phase == Phase.DRAGGING:
		needs_redraw = true

	if needs_redraw:
		_guide_overlay.queue_redraw()


func _advance_tracer_target() -> void:
	var vis: Array[int] = _visible_target_indices()
	if vis.is_empty():
		return
	var next_pos: int = (vis.find(_tracer_target_idx) + 1) % vis.size()
	_tracer_target_idx = vis[next_pos]


func _visible_target_indices() -> Array[int]:
	var out: Array[int] = []
	for i: int in targets.size():
		if targets[i] != null and targets[i].is_visible_in_tree():
			out.append(i)
	return out


func _on_handle_mouse_entered() -> void:
	_handle_hovered = true
	if _tracer_progress < 0.0 and _phase == Phase.IDLE and not _locked:
		_tracer_progress = 0.0
	if _guide_overlay != null:
		_guide_overlay.queue_redraw()


func _on_handle_mouse_exited() -> void:
	_handle_hovered = false


func _target_edge_point(t: DragTargetButton, h_center: Vector2, inv_xform: Transform2D, margin: float) -> Vector2:
	var t_center: Vector2 = inv_xform * t.get_global_rect().get_center()
	var delta_v: Vector2 = t_center - h_center
	if delta_v.length() < 1.0:
		return t_center
	var dir: Vector2 = delta_v.normalized()
	var half_ext := Vector2(t.size.x * 0.5 + margin, t.size.y * 0.5 + margin * 0.7)
	var edge_dist: float = minf(
		half_ext.x / maxf(absf(dir.x), 0.001),
		half_ext.y / maxf(absf(dir.y), 0.001)
	)
	return t_center - dir * edge_dist


func _draw_guide_overlay() -> void:
	if _guide_overlay == null or handle == null or not handle.is_visible_in_tree():
		return
	var inv_xform: Transform2D = _guide_overlay.get_global_transform_with_canvas().affine_inverse()
	var h_center: Vector2 = inv_xform * _handle_center()
	var brass := Color(0.86, 0.72, 0.42, 1.0)
	var bright := Color(0.98, 0.89, 0.64, 1.0)

	var vis: Array[int] = _visible_target_indices()
	if vis.is_empty():
		return

	if _guide_alpha > 0.02:
		for idx: int in vis:
			var t: DragTargetButton = targets[idx]
			var p1: Vector2 = _target_edge_point(t, h_center, inv_xform, 14.0)
			var delta_v: Vector2 = p1 - h_center
			if delta_v.length() > 48.0:
				var dir: Vector2 = delta_v.normalized()
				var p0: Vector2 = h_center + dir * 34.0
				var is_hot: bool = (t.drag_state == DragTargetButton.DragState.NEAREST)
				# Subtle soot under-stroke keeps dashed guides legible over sunlit pavement.
				var shadow_col := Color(0.02, 0.015, 0.01, (0.58 if is_hot else 0.40) * _guide_alpha)
				var gcol := Color(
					bright.r if is_hot else brass.r,
					bright.g if is_hot else brass.g,
					bright.b if is_hot else brass.b,
					(0.82 if is_hot else 0.54) * _guide_alpha
				)
				_draw_dashed_segment(_guide_overlay, p0, p1, shadow_col, 3.0)
				_draw_dashed_segment(_guide_overlay, p0, p1, gcol, 1.5)

	if _tracer_progress >= 0.0 and _tracer_progress <= 1.0 and _phase == Phase.IDLE:
		var tidx: int = _tracer_target_idx if vis.has(_tracer_target_idx) else vis[0]
		var target_btn: DragTargetButton = targets[tidx]
		var p1: Vector2 = _target_edge_point(target_btn, h_center, inv_xform, 16.0)
		var delta_v: Vector2 = p1 - h_center
		if delta_v.length() > 48.0:
			var dir: Vector2 = delta_v.normalized()
			var p0: Vector2 = h_center + dir * 35.0
			var tail: float = clampf(p0.distance_to(p1) * 0.72, 48.0, 98.0)
			TargetContour.draw_kinetic_tracer(_guide_overlay, p0, p1, brass, bright, _tracer_progress, tail, 0.96)


static func _draw_dashed_segment(ci: CanvasItem, from: Vector2, to: Vector2, col: Color, width: float) -> void:
	var delta_v: Vector2 = to - from
	var total: float = delta_v.length()
	if total < 4.0:
		return
	var dir: Vector2 = delta_v / total
	var cur: float = 0.0
	while cur < total:
		var seg_end: float = minf(cur + 7.0, total)
		ci.draw_line(from + dir * cur, from + dir * seg_end, col, width, true)
		cur += 14.0


func set_locked(value: bool) -> void:
	_locked = value
	if handle != null:
		handle.disabled = value
	for t in targets:
		if t._direct_click_enabled:
			t.disabled = value


func get_phase() -> int:
	return _phase


# -----------------------------------------------------------------------------
# ## RU: Захват и протяжка / ENG: Grab and drag
# -----------------------------------------------------------------------------

func _on_handle_down() -> void:
	SoundSystems.play(&"menu_tick")
	if _locked or _phase == Phase.FLYING:
		return
	_set_phase(Phase.DRAGGING)
	_grab_offset = handle.get_global_mouse_position() - handle.global_position
	handle.z_index = 100
	_samples.clear()
	_velocity = Vector2.ZERO
	for t in targets:
		t.set_drag_state(DragTargetButton.DragState.AWAITING)


func _process_drag(_delta: float) -> void:
	var mouse: Vector2 = handle.get_global_mouse_position()
	handle.global_position = mouse - _grab_offset
	_push_sample(mouse)
	_velocity = _measure_velocity()

	var center: Vector2 = _handle_center()
	## RU: подсвечиваем ту, в которую полетим, если отпустить сейчас
	## ENG: highlight whichever target we'd fly to if released right now
	var candidate: DragTargetButton = _pick_target(center)

	for t in targets:
		if t == candidate:
			t.set_drag_state(DragTargetButton.DragState.NEAREST)
			t.lean_toward(center)
		else:
			t.set_drag_state(DragTargetButton.DragState.AWAITING)
			t.reset_position()


func _on_handle_up() -> void:
	if _phase != Phase.DRAGGING:
		return
	var target: DragTargetButton = _pick_target(_handle_center())
	if target != null:
		_fly_to(target)
	else:
		_clear_targets()
		reset_handle()


# -----------------------------------------------------------------------------
# ## RU: Выбор цели / ENG: Target selection
# -----------------------------------------------------------------------------

## RU: Приоритет: цель под хэндлом → цель по направлению толчка → ближайшая.
## ENG: Priority: target under handle → target matching nudge → nearest one.
func _pick_target(center: Vector2) -> DragTargetButton:
	for t in targets:
		if t.get_global_rect().has_point(center):
			return t

	if _velocity.length() >= nudge_threshold:
		return _best_by_direction(center, _velocity.normalized())

	return _nearest_target(center)


## RU: Из всех целей берём ту, что лучше всего совпадает с направлением.
##     Никакого конуса — что-то выбирается всегда.
## ENG: Pick whichever target best matches the direction.
##      No cone — something is always selected.
func _best_by_direction(origin: Vector2, dir: Vector2) -> DragTargetButton:
	var best: DragTargetButton = null
	var best_dot: float = -2.0
	for t in targets:
		var to_t: Vector2 = t.get_global_rect().get_center() - origin
		if to_t.length() < 1.0:
			continue
		var dot: float = dir.dot(to_t.normalized())
		if dot > best_dot:
			best_dot = dot
			best = t
	return best


func _nearest_target(point: Vector2) -> DragTargetButton:
	var best: DragTargetButton = null
	var best_d: float = nearest_radius
	for t in targets:
		var d: float = point.distance_to(t.get_global_rect().get_center())
		if d < best_d:
			best_d = d
			best = t
	return best


# -----------------------------------------------------------------------------
# ## RU: Полёт / ENG: Flight
# -----------------------------------------------------------------------------

func _fly_to(target: DragTargetButton) -> void:
	_set_phase(Phase.FLYING)
	handle.disabled = true

	for t in targets:
		if t == target:
			t.set_drag_state(DragTargetButton.DragState.ACTIVE)
		else:
			t.set_drag_state(DragTargetButton.DragState.AWAITING)

	var start_center: Vector2 = _handle_center()
	var dest_center: Vector2 = target.get_global_rect().get_center()
	var dest: Vector2 = dest_center - handle.size * 0.5
	var flight_dir: Vector2 = (dest_center - start_center).normalized()

	var tw: Tween = handle.create_tween()
	tw.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(handle, "global_position", dest, flight_time)
	await tw.finished

	target.play_impact_kick(flight_dir)
	_set_phase(Phase.IDLE)
	handle.z_index = 0
	handle.disabled = false
	_clear_targets()

	SoundSystems.play(&"menu_pick")
	target_interacted.emit(target)


# -----------------------------------------------------------------------------

func _handle_center() -> Vector2:
	return handle.get_global_rect().get_center()


func _push_sample(pos: Vector2) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	_samples.append({"t": now, "p": pos})
	while _samples.size() > 2 and now - _samples[0]["t"] > SAMPLE_WINDOW:
		_samples.pop_front()


func _measure_velocity() -> Vector2:
	if _samples.size() < 2:
		return Vector2.ZERO
	var dt: float = _samples[-1]["t"] - _samples[0]["t"]
	if dt <= 0.0001:
		return Vector2.ZERO
	return (_samples[-1]["p"] - _samples[0]["p"]) / dt


func _clear_targets() -> void:
	for t in targets:
		t.set_drag_state(DragTargetButton.DragState.IDLE)
		t.reset_position()


## RU: Вернуть хэндл на исходное место. Вызывать при открытии виджета.
## ENG: Return the handle to its home slot. Call when the widget opens.
func reset_handle(instant: bool = false) -> void:
	_set_phase(Phase.IDLE)
	handle.z_index = 0
	handle.disabled = false
	_clear_targets()
	if instant:
		handle.position = _handle_home
		return
	var tw: Tween = handle.create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(handle, "position", _handle_home, 0.3)


# -----------------------------------------------------------------------------
# ## ENG: Phase + morph sync
# -----------------------------------------------------------------------------

func _set_phase(p: int) -> void:
	if p == _phase:
		return
	_phase = p
	phase_changed.emit(_phase)
	_sync_morph()


func _sync_morph() -> void:
	if morph == null:
		return
	match _phase:
		Phase.DRAGGING, Phase.FLYING:
			morph.to_circle()
		_:
			morph.to_line()
