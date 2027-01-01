extends RefCounted

# The coupe owns its switches. No polling, lights or wear on the street fleet.
enum Light { AUTO, LOW, HIGH, OFF }

const Wiper := preload("res://tools/ordinata/ordinata_wiper.gd")
const Rig := preload("res://tools/ordinata/ordinata_rig.gd")
const LAMPS := ["AUTO", "LOW", "HI", "OFF"]
const WASH := ["AUTO", "INT", "RUN", "OFF"]
const HORN_AT := Vector3(0, 0.55, -1.77)
const FLASH_PERIOD := 0.76

var sky: EnvironmentLightingSystem
var lamps := Light.AUTO
var hazards := false
var flashing := false
var brake := 0.0
var horn := false
var wiper: Wiper
var beam := SpotLight3D.new()
var _auto_low := false
var _sense_in := 0.0
var _mist := 0.0
var _clock := 0.0
var _horn_time := 0.0
var _wait_for_lift := false
var _last_beam := -1


func _init(body: HoverBase, rig: Rig) -> void:
	beam.name = "RoadLight"
	beam.position = Vector3(0, 0.62, -2.26)
	beam.light_color = Color("daecff")
	beam.visible = false
	body.add_child(beam)
	wiper = Wiper.new(body.get_node("Model"), rig.glass)


func switches(body: HoverBase, enabled: bool, delta: float) -> void:
	if enabled:
		if InputSystems.is_gear_toggle_pressed(&"hover_lamps"):
			lamps = ((lamps + 1) % LAMPS.size()) as Light
		if InputSystems.is_gear_toggle_pressed(&"hover_hazards"):
			hazards = not hazards
			_clock = 0.0
		if InputSystems.is_gear_toggle_pressed(&"hover_wiper"):
			wiper.cycle()
	var held := enabled and InputSystems.is_horn_held()
	if held and not horn:
		# Cover a tap even between two turns of SoundscapeSystem's roll call.
		_horn_time = 0.16
	_horn_time = maxf(0.0, _horn_time - delta) if enabled else 0.0
	if horn and not held and _horn_time <= 0.0:
		SoundSystems.play_at(&"car_horn_release", body.to_global(HORN_AT))
	horn = held or _horn_time > 0.0


## A new W press overrides the governor until released. The W press used
## to accelerate to the setpoint must not turn into an accidental overtake.
func target(body: HoverBase, drive: HoverDrive, pedal: float) -> float:
	if not drive.is_flying or InputSystems.is_brake_pressed() or pedal < 0.0:
		body.cruise_speed = 0.0
	elif InputSystems.is_gear_toggle_pressed(&"sprint"):
		if body.cruise_speed == 0.0 and drive.speed >= 1.0:
			body.cruise_speed = minf(body.indicated_speed(), drive.air_speed)
			_wait_for_lift = pedal > 0.0
		else:
			body.cruise_speed = 0.0
	if pedal <= 0.0:
		_wait_for_lift = false
	elif not _wait_for_lift:
		return 0.0
	return body.cruise_speed


func update(body: HoverBase, rig: Rig, occupied: bool, slowing: bool, delta: float) -> void:
	_sense_in -= delta
	if occupied and _sense_in <= 0.0:
		_sense_in = 0.25
		_sense(body)
	if not occupied:
		_mist = 0.0
		_sense_in = 0.0
	var level := int(lamps)
	if lamps == Light.AUTO:
		level = Light.LOW if _auto_low else Light.OFF
	if not occupied:
		level = Light.OFF
	if level != _last_beam:
		_last_beam = level
		var high := level == Light.HIGH
		beam.visible = level != Light.OFF
		beam.rotation.x = -0.042 if high else -0.16
		beam.spot_range = 76.0 if high else 32.0
		beam.spot_angle = 21.0 if high else 34.0
		beam.light_energy = 13.0 if high else 6.0
		beam.spot_attenuation = 0.85 if high else 1.0
	if hazards:
		_clock = fmod(_clock + delta, FLASH_PERIOD)
	flashing = hazards and _clock < FLASH_PERIOD * 0.5
	brake = 0.19 if slowing and occupied else maxf(0.0, brake - delta)
	wiper.advance(delta, _mist, occupied)
	var beam_power := 0.0
	if occupied and (lamps != Light.OFF):
		beam_power = 8.0 if level == Light.HIGH else (4.2 if level == Light.LOW else 0.72)
	rig.signals(Vector4(beam_power, float(occupied and lamps != Light.OFF),
			float(brake > 0.0), 1.0 if flashing else (-1.0 if hazards else 0.0)), lamps, body.cruise_speed)
	var mode: String = LAMPS[lamps]
	if lamps == Light.AUTO and beam.visible:
		mode += "+"
	body.equipment_readout = "LGT %s  WIP %s%s" % [mode, WASH[wiper.mode], "  HAZ" if hazards else ""]


func _sense(body: HoverBase) -> void:
	var point := body.global_position + Vector3.UP * 1.55
	var query := PhysicsRayQueryParameters3D.create(point, point + Vector3.UP * 16.0,
			CollisionLayers.GROUND | CollisionLayers.WALL, [body.get_rid()])
	var cover := not body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	var dark := sky.city_lights if is_instance_valid(sky) else 0.0
	_mist = WorldSystems.get_fog_band_factor(point.y)
	_auto_low = cover or dark > (0.21 if _auto_low else 0.35) or _mist > (0.24 if _auto_low else 0.43)
