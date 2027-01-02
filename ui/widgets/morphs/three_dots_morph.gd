# =============================================================================
# three_dots_morph.gd
# ## ENG: Three-dot morph icon for menu handles.
#         Idle   → horizontal line
#         Hover  → async wave (±amp)
#         Drag / pull / throw → continuous clockwise circle
#
#         Pure _draw(), no child nodes. Spring physics via SpringPoint,
#         carried over unchanged from the HTML motion study.
#
#         First concrete MorphIcon. Everything a controller talks to —
#         Mode, to_line()/to_wave()/to_circle(), get_mode() — belongs to
#         that base class; the only method overridden here is set_mode(),
#         because the only thing specific to three dots is where the dots
#         are asked to go. Parent it under any Button and let whoever owns
#         the gesture drive it; the morph never reads input itself.
# =============================================================================
class_name ThreeDotsMorph
extends MorphIcon

@export_group("Geometry")
@export var spacing: float = 14.0
@export var dot_radius: float = 3.5
@export var circle_radius: float = 11.0

@export_group("Motion")
@export var wave_speed: float = 5.8
@export var wave_amp: float = 6.0
@export var circle_speed: float = 1.2
## Phase offsets so the three dots never sit on one straight line while waving.
@export var wave_phases: Array[float] = [0.0, 2.1, 4.2]

@export_group("Look")
@export var color: Color = Color(0.94, 0.89, 0.78, 1.0)

@export_group("Medallion")
## Renders the machined brass reticle ring + periodic heartbeat impulse ripple
## so menu driving handles read immediately as primary interactive triggers.
## Disable on passive HUD seals (e.g. autosave_seal.tscn).
@export var show_handle_ring: bool = true
## Optional right-pointing pull chevron for single-axis revolver menus.
@export var show_direction_chevron: bool = false
@export var ring_radius: float = 29.0
@export var ring_color: Color = Color(0.86, 0.72, 0.42, 1.0)
@export var ring_bright_color: Color = Color(0.98, 0.89, 0.64, 1.0)
@export var impulse_period: float = 2.2
## Optional short affordance labels rendered cleanly below the outer ripple.
@export var caption_idle: String = ""
@export var caption_active: String = ""

## When true, mouse_entered → WAVE, mouse_exited → LINE (only while idle).
## Controllers that own drag/pull should leave this false and drive modes
## themselves so hover does not fight the active gesture.
@export var auto_hover_wave: bool = false

var _dots: Array[SpringPoint] = []
var _time: float = 0.0
var _cx: float = 0.0
var _cy: float = 0.0
var _hovered: bool = false
var _hover_mix: float = 0.0
var _active_mix: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild_dots()
	resized.connect(_on_resized)
	if auto_hover_wave:
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)
	if show_handle_ring:
		var parent_btn := get_parent() as BaseButton
		if parent_btn != null:
			parent_btn.mouse_entered.connect(_on_parent_mouse_entered)
			parent_btn.mouse_exited.connect(_on_parent_mouse_exited)
	set_process(true)


func _on_resized() -> void:
	_rebuild_dots()


func _rebuild_dots() -> void:
	_cx = size.x * 0.5
	_cy = size.y * 0.5
	_dots.clear()
	_dots.append(SpringPoint.new(_cx - spacing, _cy))
	_dots.append(SpringPoint.new(_cx, _cy))
	_dots.append(SpringPoint.new(_cx + spacing, _cy))
	# Re-apply current mode targets so a resize does not leave dots stranded.
	_apply_mode_targets(true)


# -----------------------------------------------------------------------------
# ## ENG: The one MorphIcon override
# -----------------------------------------------------------------------------

## MorphIcon's to_line()/to_wave()/to_circle() all route here, so this is the
## single place three dots decide what a mode looks like.
func set_mode(new_mode: Mode) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	_apply_mode_targets(false)


# -----------------------------------------------------------------------------
# ## ENG: Targets + spring step
# -----------------------------------------------------------------------------

func _apply_mode_targets(instant: bool) -> void:
	match mode:
		Mode.LINE:
			_dots[0].set_target(_cx - spacing, _cy)
			_dots[1].set_target(_cx, _cy)
			_dots[2].set_target(_cx + spacing, _cy)
		Mode.WAVE, Mode.CIRCLE:
			# Continuous modes refresh every frame in _update_targets().
			pass
	if instant:
		for d in _dots:
			d.snap()


func _update_targets() -> void:
	if mode == Mode.WAVE:
		for i in 3:
			var phase: float = wave_phases[i] if i < wave_phases.size() else float(i) * 2.1
			var y: float = _cy + sin(_time * wave_speed + phase) * wave_amp
			_dots[i].set_target(_cx + float(i - 1) * spacing, y)

	elif mode == Mode.CIRCLE:
		# Positive angle in Godot 2D = clockwise (canvas Y down).
		var base: float = _time * circle_speed
		for i in 3:
			var a: float = base + (float(i) * TAU) / 3.0 - PI * 0.5
			var x: float = _cx + cos(a) * circle_radius
			var y: float = _cy + sin(a) * circle_radius
			_dots[i].set_target(x, y)


func _process(delta: float) -> void:
	_time += delta
	var target_hover: float = 1.0 if (_hovered or mode == Mode.WAVE) else 0.0
	var target_active: float = 1.0 if mode == Mode.CIRCLE else 0.0
	_hover_mix = lerpf(_hover_mix, target_hover, minf(1.0, delta * 12.0))
	_active_mix = lerpf(_active_mix, target_active, minf(1.0, delta * 14.0))
	_update_targets()
	for d in _dots:
		d.update(delta)
	queue_redraw()


func _draw() -> void:
	var energy: float = maxf(_hover_mix, _active_mix)
	if show_handle_ring:
		_draw_medallion(Vector2(_cx, _cy), energy)

	for i: int in _dots.size():
		var d: SpringPoint = _dots[i]
		var is_center_hot: bool = show_handle_ring and i == 1 and energy > 0.08
		var dot_col: Color = color.lerp(ring_bright_color, energy) if is_center_hot else color
		var rad: float = dot_radius + (0.65 * energy if is_center_hot else 0.0)
		draw_circle(Vector2(d.x, d.y), rad, dot_col)


func _draw_medallion(c: Vector2, energy: float) -> void:
	var period: float = maxf(impulse_period, 0.4)
	var pulse_t: float = fmod(_time, period) / period
	var pulse_ease: float = 1.0 - pow(1.0 - pulse_t, 2.2)
	var ripple_r: float = ring_radius + lerpf(2.0, 24.0 + 6.0 * energy, pulse_ease)
	var ripple_a: float = (1.0 - pulse_t) * lerpf(0.28, 0.42, energy)
	var accent: Color = ring_color.lerp(ring_bright_color, energy)

	# Expanding heartbeat shockwave ripple + secondary energized halo on hover/drag.
	if ripple_a > 0.01:
		draw_arc(c, ripple_r, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, ripple_a), 1.35, true)
	if energy > 0.04:
		var outer_r: float = ring_radius + 17.0 + sin(_time * 4.5) * 1.6
		draw_arc(c, outer_r, 0.0, TAU, 48, Color(ring_bright_color.r, ring_bright_color.g, ring_bright_color.b, 0.22 * energy), 1.15, true)

	# Warm halo + dark ink core plate.
	draw_circle(c, ring_radius + 6.5, Color(accent.r, accent.g, accent.b, lerpf(0.08, 0.17, energy)))
	draw_circle(c, ring_radius, Color(0.022, 0.018, 0.014, 0.94))

	# Segmented machined reticle arcs (slowly counter-breathing on active).
	var rot: float = _time * (0.45 * _active_mix)
	var arc_w: float = lerpf(1.9, 2.6, energy)
	draw_arc(c, ring_radius, -0.55 + rot, 0.55 + rot, 24, accent, arc_w, true)
	draw_arc(c, ring_radius, PI - 0.55 + rot, PI + 0.55 + rot, 24, Color(accent.r, accent.g, accent.b, lerpf(0.68, 0.94, energy)), 1.75, true)
	draw_arc(c, ring_radius, 0.85 + rot, PI - 0.85 + rot, 24, Color(color.r, color.g, color.b, 0.26), 1.15, true)
	draw_arc(c, ring_radius, -PI + 0.85 + rot, -0.85 + rot, 24, Color(color.r, color.g, color.b, 0.26), 1.15, true)

	# Four cardinal precision ticks.
	for k: int in 4:
		var a: float = float(k) * PI * 0.5 + rot
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * (ring_radius - 3.4), c + dir * (ring_radius + 4.4), accent, 1.55, true)

	# Optional right-pointing pull chevron for the revolver drum handle.
	if show_direction_chevron:
		var kick: float = sin(minf(pulse_t * 3.0, 1.0) * PI) * 2.5
		var ch_x: float = c.x + ring_radius + 9.0 + kick + energy * 2.0
		var chev_col: Color = Color(ring_bright_color.r, ring_bright_color.g, ring_bright_color.b, lerpf(0.76, 1.0, energy))
		draw_polyline(
			PackedVector2Array([
				Vector2(ch_x - 3.5, c.y - 6.2),
				Vector2(ch_x + 4.2, c.y),
				Vector2(ch_x - 3.5, c.y + 6.2),
			]),
			chev_col,
			2.1,
			true
		)

	# Clean affordance caption well below the outer ripple (zero overlap).
	var cap: String = caption_active if (_active_mix > 0.35 or _hover_mix > 0.55) and not caption_active.is_empty() else caption_idle
	if not cap.is_empty():
		var font: Font = UiTheme.font_mono()
		if font != null:
			var font_sz: int = 11
			var tw: float = font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
			var cap_y: float = c.y + ring_radius + 36.0
			var cap_col: Color = Color(accent.r, accent.g, accent.b, lerpf(0.66, 0.94, energy))
			draw_string(font, Vector2(c.x - tw * 0.5, cap_y), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, cap_col)


# -----------------------------------------------------------------------------
# ## ENG: Optional auto-hover + parent button hover response
# -----------------------------------------------------------------------------

func _on_mouse_entered() -> void:
	if mode == Mode.LINE:
		to_wave()


func _on_mouse_exited() -> void:
	if mode == Mode.WAVE:
		to_line()


func _on_parent_mouse_entered() -> void:
	_hovered = true
	if mode == Mode.LINE:
		to_wave()
		SoundSystems.play(&"menu_tick")


func _on_parent_mouse_exited() -> void:
	_hovered = false
	if mode == Mode.WAVE:
		to_line()
