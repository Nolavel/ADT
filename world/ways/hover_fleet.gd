# =============================================================================
# hover_fleet.gd — HoverFleet: the hovers near the player, each in its proper shape.
#
# Whoever flies them (AirTraffic, ArteryTraffic) says in every frame where each one is:
# start(), draw() for everybody near, finish(). One MultiMesh a shape.
#
# Of every kind there are two versions by how far off it is, the one with its lines and an
# outline, which throws the shadow of both. In the lanes nobody opens a door, so the car with
# a cabin is never drawn here.
# =============================================================================
extends Node3D
class_name HoverFleet

const FINISH: Shader = preload("res://vfx/shaders/coachwork.gdshader")
const GLASS: Shader = preload("res://vfx/shaders/coach_glass.gdshader")
## Up to here a hover has its lines and lamps, farther off its outline will do, metres.
const LINES: float = 75.0
## Pixels, as in hover_from_afar.gdshaderinc.
const LEAST_LAMP: float = 1.25
const WHOLE_MAP: AABB = AABB(Vector3(-6000.0, 0.0, -6000.0), Vector3(12000.0, 4500.0, 12000.0))

## Of each shape.
var _most: int
## Of every kind the one with its lines, then its outline.
var _shapes: Array[MultiMesh] = []
var _drawn := PackedInt32Array()
## Of every kind, whichever version they are.
var _shadows: Array[MultiMesh] = []

static var _enamel: ShaderMaterial = null
static var _glass: ShaderMaterial = null


func _init(most: int) -> void:
	_most = most
	name = "HoverFleet"
	var enamel := ShaderMaterial.new()
	enamel.shader = FINISH
	## The outline sticks out of the other one here and there. By its far side, seen from the
	## sun, it throws the same shadow and none on what it stands for.
	var shade := StandardMaterial3D.new()
	shade.cull_mode = BaseMaterial3D.CULL_FRONT
	for kind: HoverShapes.Kind in HoverShapes.Kind.values():
		var title: String = (HoverShapes.Kind.find_key(kind) as String).to_pascal_case()
		_shapes.append(add_copies(self, title, HoverShapes.get_mesh(kind, false), most, enamel,
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
		_shapes.append(add_copies(self, title + "Outline", HoverShapes.get_mesh(kind, true), most,
				make_outline_finish(HoverShapes.BARS_AT[kind]), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
		_shadows.append(add_copies(self, title + "Shadow", HoverShapes.get_mesh(kind, true), most * 2, shade,
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	_drawn.resize(_shapes.size())
	start()
	finish()


## A part of a cabin from tools/coachwork: paint, and glass if it has any, which has closed
## where the outline of the cabin takes over, metres away. `room` is where people sit in it,
## seen lit from outside.
static func dress(part: MeshInstance3D, livery: Color, outline_from: float, room: AABB) -> void:
	_mix_paints()
	part.set_surface_override_material(0, _enamel)
	part.set_instance_shader_parameter(&"livery", livery)
	part.set_instance_shader_parameter(&"room", Vector4(room.end.x, room.position.z, room.end.z, room.end.y))
	if part.mesh.get_surface_count() > 1:
		part.set_surface_override_material(1, _glass)
		part.set_instance_shader_parameter(&"closed_from", outline_from * 0.95)


## The same for a mesh of one's own that is drawn many times.
static func paint(mesh: ArrayMesh) -> void:
	_mix_paints()
	mesh.surface_set_material(0, _enamel)
	if mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, _glass)


static func _mix_paints() -> void:
	if _enamel != null:
		return
	_enamel = ShaderMaterial.new()
	_enamel.shader = FINISH
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS


## The enamel of an outline. Its lamps, bars at those two heights, never get narrower than
## those from afar are when these take over. `beacon_at` is where the police have a blue one.
static func make_outline_finish(bars_at: Vector2, beacon_at := Vector3.ZERO) -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.shader = FINISH
	finish.set_shader_parameter("least", LEAST_LAMP)
	finish.set_shader_parameter("bars_at", bars_at)
	finish.set_shader_parameter("beacon_at", beacon_at)
	return finish


## Many of one thing that go where they are told, anywhere on the map. The custom data of
## each is for its colour.
static func add_copies(parent: Node3D, title: String, mesh: Mesh, count: int, material: Material = null,
		shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = shadow
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	instance.custom_aabb = WHOLE_MAP
	parent.add_child(instance)
	return multimesh


func start() -> void:
	_drawn.fill(0)


## `place` is where the skids would touch, `livery` a linear colour, `away` the square of how
## far off they are. False when there is no room for one more.
func draw(kind: HoverShapes.Kind, place: Transform3D, livery: Color, away: float) -> bool:
	var shape := kind * 2
	if away >= LINES * LINES or _drawn[shape] >= _most:
		shape += 1
	var i := _drawn[shape]
	if i >= _most:
		return false
	place = place.translated_local(Vector3.UP * HoverShapes.FLOOR_UP)
	_shadows[kind].set_instance_transform(_drawn[kind * 2] + _drawn[kind * 2 + 1], place)
	_shapes[shape].set_instance_transform(i, place)
	_shapes[shape].set_instance_custom_data(i, livery)
	_drawn[shape] = i + 1
	return true


func finish() -> void:
	for kind in _shadows.size():
		var near := _drawn[kind * 2]
		var far := _drawn[kind * 2 + 1]
		_shapes[kind * 2].visible_instance_count = near
		_shapes[kind * 2 + 1].visible_instance_count = far
		_shadows[kind].visible_instance_count = near + far
		## Of every kind three nodes, as in _init(). One with nobody in it is still a draw call,
		## and the shadow another one in every cascade of the sun.
		(get_child(kind * 3) as Node3D).visible = near > 0
		(get_child(kind * 3 + 1) as Node3D).visible = far > 0
		(get_child(kind * 3 + 2) as Node3D).visible = near + far > 0
