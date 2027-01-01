# =============================================================================
# votive_camera.gd — VotiveCamera: what a witness's Votive has taken, as a picture.
#
# A human cannot read an eye, they photograph the scene (docs/blackrock_authorities.md, 0 and 4b).
# So whatever the city shows of somebody is a picture of the city itself, out of the eyes of
# whoever took it: the place, the one on the ground, what is in his hand, and him as he
# stood. From afar he is a few dots, from behind he has no face, and nobody has to explain it.
#
# One small view for the whole game, drawn once for each picture and never in between. It is
# always drawn at the same size, and what was taken from afar is made coarser afterwards.
# Without a screen there are no pictures, and everything else goes on.
# =============================================================================
extends Node
class_name VotiveCamera

## As wide and as high as the place for it on a screen (air_notice.gdshaderinc).
const SIZE: Vector2i = Vector2i(400, 316)
## Dots across from so near, and how quickly there are fewer, and the fewest.
const SHARP_AT: float = 4.0
const FALLS_OFF: float = 1.3
const COARSEST: int = 58
## Half of what is in the picture, metres, near by and farther off.
const HALF_NEAR: float = 1.0
const HALF_FAR: float = 1.35
## In front of the eyes of whoever takes it: their own head and Votive are not in it.
const BEFORE_THE_EYES: float = 0.55
const SEES_TO: float = 420.0
## Drawn and there to be read after so many pictures of the game.
const READY_AFTER: int = 2
## The darkest and the lightest are never nearer to each other than this.
const LEAST_SPAN: float = 0.25

## On this layer is what only the player is shown: prompts, marks. Nobody else can photograph that.
const FOR_HIS_EYES: int = 1 << 18

## Who has taken something and is waiting for it: { report, view }.
var _queue: Array[Dictionary] = []
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _look := Environment.new()
var _waits: int = -1


func _ready() -> void:
	name = "VotiveCamera"
	_view.size = SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.use_taa = false
	_view.positional_shadow_atlas_size = 1024
	_view.mesh_lod_threshold = 3.0
	_view.gui_disable_input = true
	_camera.near = 0.12
	## It is put somewhere and not moved there: between two places it would look at neither.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = SEES_TO
	_view.add_child(_camera)
	add_child(_view)
	set_process(false)


## What hangs under `what` by now is for the player alone.
static func keep_out(what: Node) -> void:
	if what is VisualInstance3D:
		(what as VisualInstance3D).layers = FOR_HIS_EYES
	for child in what.get_children():
		keep_out(child)


## From `eye`, of him and of whoever lies before him. It is in the report before the report is through.
func take(report: WitnessReport, eye: Vector3, him: CharacterBody3D, deed: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var middle := him.global_position
	var aside := Vector3(deed.x - middle.x, 0.0, deed.z - middle.z).limit_length(1.0) * 0.4
	middle += aside + Vector3.UP * 1.05
	var way := (middle - eye).normalized()
	var distance := eye.distance_to(middle)
	var half := lerpf(HALF_NEAR, HALF_FAR, smoothstep(2.0, 7.0, distance))
	var from := eye + way * minf(BEFORE_THE_EYES, distance * 0.3)
	_queue.append({
		"report": report, "distance": distance, "fov": rad_to_deg(2.0 * atan(half / from.distance_to(middle))),
		"view": Transform3D(Basis.looking_at(way), from),
	})
	set_process(true)


func _process(_delta: float) -> void:
	if _waits > 0:
		_waits -= 1
		return
	if _waits == 0:
		_waits = -1
		var taken: Dictionary = _queue.pop_front()
		_develop(taken["report"], taken["distance"])
	if _queue.is_empty():
		set_process(false)
		return
	_set_up(_queue[0])


func _set_up(shot: Dictionary) -> void:
	var main := get_viewport().get_camera_3d()
	if main == null:
		_queue.clear()
		return
	_camera.global_transform = shot["view"]
	_camera.fov = shot["fov"]
	_camera.cull_mask = main.cull_mask & ~FOR_HIS_EYES
	_camera.environment = _get_plain_look()
	_camera.make_current()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_waits = READY_AFTER


## The sky and the haze of the hour, and nothing that is worked out over many pictures.
func _get_plain_look() -> Environment:
	var world := get_viewport().find_world_3d().environment
	if world == null:
		return null
	_look = world.duplicate() as Environment
	_look.glow_enabled = false
	_look.ssao_enabled = false
	_look.ssil_enabled = false
	_look.ssr_enabled = false
	_look.sdfgi_enabled = false
	_look.volumetric_fog_enabled = false
	return _look


func _develop(report: WitnessReport, distance: float) -> void:
	var picture := _view.get_texture().get_image()
	if picture == null or picture.is_empty():
		return
	picture.convert(Image.FORMAT_RGB8)
	_spread(picture)
	picture.convert(Image.FORMAT_L8)
	var wide := clampi(roundi(SIZE.x * pow(SHARP_AT / maxf(distance, 0.5), FALLS_OFF)), COARSEST, SIZE.x)
	if wide < SIZE.x:
		picture.resize(wide, roundi(float(wide) * SIZE.y / SIZE.x), Image.INTERPOLATE_BILINEAR)
	report.picture = picture


## From black to white, whatever the light was. Read off a handful of dots in the middle, where he stands: a white
## sky or a row of lamps is none of his business.
static func _spread(picture: Image) -> void:
	var size := picture.get_size()
	var few := picture.get_region(Rect2i(size.x / 4, size.y / 6, size.x / 2, size.y * 2 / 3))
	few.resize(20, 20, Image.INTERPOLATE_BILINEAR)
	var darkest := 1.0
	var lightest := 0.0
	for x in few.get_width():
		for y in few.get_height():
			var light := few.get_pixel(x, y).get_luminance()
			darkest = minf(darkest, light)
			lightest = maxf(lightest, light)
	var span := maxf(lightest - darkest, LEAST_SPAN)
	var contrast := 1.0 + 2.0 * darkest / span
	picture.adjust_bcs(1.0 / (span * contrast), contrast, 1.0)
