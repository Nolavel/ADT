# =============================================================================
# strata_fog_decks.gd — StrataFogDecks
#
# Drives the two paired shader-based cloud/inversion decks separating the
# three vertical strata:
#   - Lower smog deck (Doggerland <-> Manifold): Y = 1000 m / 1035 m
#   - Upper inversion deck (Manifold <-> Glare): Y = 2500 m / 2535 m
#
# Subscribes to GameClockSystem.minute_passed via on_world_ready() to tint
# deck colours cleanly across dawn, day, dusk, and night without per-frame
# CPU work (set_process(false)).
# =============================================================================
class_name StrataFogDecks
extends Node3D

@export var lower_base_day: Color = Color(0.33, 0.29, 0.23, 1.0)
@export var lower_highlight_day: Color = Color(0.54, 0.48, 0.385, 1.0)
@export var lower_base_night: Color = Color(0.10, 0.068, 0.042, 1.0)
@export var lower_highlight_night: Color = Color(0.26, 0.165, 0.088, 1.0)

@export var upper_base_day: Color = Color(0.78, 0.83, 0.89, 1.0)
@export var upper_highlight_day: Color = Color(0.97, 0.98, 1.0, 1.0)
@export var upper_base_night: Color = Color(0.13, 0.16, 0.25, 1.0)
@export var upper_highlight_night: Color = Color(0.34, 0.39, 0.52, 1.0)

@export var dusk_tint: Color = Color(0.88, 0.52, 0.38, 1.0)

var _lower_mats: Array[ShaderMaterial] = []
var _upper_mats: Array[ShaderMaterial] = []


func _ready() -> void:
	set_process(false)
	_collect_materials()
	_apply_time_of_day(12.0)


func on_world_ready(context: WorldContext) -> void:
	var clock := context.get_system(GameClockSystem) as GameClockSystem
	if clock == null:
		push_warning("[StrataFogDecks] GameClockSystem not found; using midday deck colors")
		return
	clock.minute_passed.connect(_apply_time_of_day)
	_apply_time_of_day(clock.get_hour_of_day())


func _collect_materials() -> void:
	_lower_mats.clear()
	_upper_mats.clear()
	for node_name: String in ["LowerSmogDeckA", "LowerSmogDeckB"]:
		var mat := _get_sheet_material(node_name)
		if mat != null:
			_lower_mats.append(mat)
	for node_name: String in ["UpperInversionDeckA", "UpperInversionDeckB"]:
		var mat := _get_sheet_material(node_name)
		if mat != null:
			_upper_mats.append(mat)


func _get_sheet_material(node_name: String) -> ShaderMaterial:
	var sheet := get_node_or_null(node_name) as MeshInstance3D
	if sheet == null:
		return null
	return sheet.material_override as ShaderMaterial


func _apply_time_of_day(hour_of_day: float) -> void:
	var day_factor: float = _compute_day_factor(hour_of_day)
	var dusk_factor: float = _compute_dusk_factor(hour_of_day)

	var low_base: Color = lower_base_night.lerp(lower_base_day, day_factor)
	var low_hi: Color = lower_highlight_night.lerp(lower_highlight_day, day_factor)
	low_hi = low_hi.lerp(dusk_tint * 0.72, dusk_factor * 0.45)

	var up_base: Color = upper_base_night.lerp(upper_base_day, day_factor)
	var up_hi: Color = upper_highlight_night.lerp(upper_highlight_day, day_factor)
	up_hi = up_hi.lerp(dusk_tint, dusk_factor * 0.55)

	for mat: ShaderMaterial in _lower_mats:
		mat.set_shader_parameter("base_color", low_base)
		mat.set_shader_parameter("highlight_color", low_hi)
	for mat: ShaderMaterial in _upper_mats:
		mat.set_shader_parameter("base_color", up_base)
		mat.set_shader_parameter("highlight_color", up_hi)


func _compute_day_factor(hour_of_day: float) -> float:
	if hour_of_day <= 5.5 or hour_of_day >= 19.5:
		return 0.0
	if hour_of_day >= 8.5 and hour_of_day <= 16.5:
		return 1.0
	if hour_of_day < 8.5:
		var t: float = (hour_of_day - 5.5) / 3.0
		return t * t * (3.0 - 2.0 * t)
	var t_down: float = (19.5 - hour_of_day) / 3.0
	return t_down * t_down * (3.0 - 2.0 * t_down)


func _compute_dusk_factor(hour_of_day: float) -> float:
	var dawn: float = maxf(0.0, 1.0 - absf(hour_of_day - 6.5) / 1.5)
	var sunset: float = maxf(0.0, 1.0 - absf(hour_of_day - 18.0) / 1.6)
	return maxf(dawn, sunset)
