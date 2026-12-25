# =============================================================================
# hover_fleet.gd — HoverFleet: the hovers near the player, each in its proper shape.
#
# Whoever flies them (AirTraffic, ArteryTraffic) says in every frame where each one is:
# start(), draw() for everybody near, finish(). One MultiMesh a shape.
#
# The car has two versions by how far off it is, the way HoverCar has them, and throws the
# shadow of the simpler one. In the lanes nobody opens a door, so the version with a cabin
# is never drawn here.
# =============================================================================
extends Node3D
class_name HoverFleet

enum Shape { CAR, CAR_OUTLINE, VAN, TRUCK }

const FINISH: Shader = preload("res://vfx/shaders/coachwork.gdshader")
## Up to here a car has its lines and lamps, farther off its outline will do, metres.
const LINES: float = 75.0
## Pixels, as in hover_from_afar.gdshaderinc.
const LEAST_LAMP: float = 1.25
const WHOLE_MAP: AABB = AABB(Vector3(-6000.0, 0.0, -6000.0), Vector3(12000.0, 4500.0, 12000.0))

## Of each shape.
var _most: int
var _shapes: Array[MultiMesh] = []
var _drawn := PackedInt32Array([0, 0, 0, 0])
## Of all cars, whichever version they are.
var _shadows: MultiMesh


func _init(most: int) -> void:
	_most = most
	name = "HoverFleet"
	var enamel := ShaderMaterial.new()
	enamel.shader = FINISH
	_shapes.append(add_copies(self, "Cars", HoverShapes.get_car(false), most, enamel,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	## Its lamps are as wide as those from afar when these take over.
	var outline := enamel.duplicate() as ShaderMaterial
	outline.set_shader_parameter("least", LEAST_LAMP)
	_shapes.append(add_copies(self, "Outlines", HoverShapes.get_car(true), most, outline,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	for kind: HoverShapes.Kind in [HoverShapes.Kind.VAN, HoverShapes.Kind.TRUCK]:
		_shapes.append(add_copies(self, "Vans" if kind == HoverShapes.Kind.VAN else "Trucks",
				HoverShapes.get_shape(kind).get_mesh(), most))
	_shadows = add_copies(self, "CarShadows", HoverShapes.get_car(true), most * 2, enamel,
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	start()
	finish()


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
	var shape := Shape.VAN if kind == HoverShapes.Kind.VAN else Shape.TRUCK
	if kind == HoverShapes.Kind.SEDAN:
		shape = Shape.CAR if away < LINES * LINES and _drawn[Shape.CAR] < _most else Shape.CAR_OUTLINE
	var i := _drawn[shape]
	if i >= _most:
		return false
	if kind == HoverShapes.Kind.SEDAN:
		place = place.translated_local(Vector3.UP * HoverShapes.COACH_UP)
		_shadows.set_instance_transform(_drawn[Shape.CAR] + _drawn[Shape.CAR_OUTLINE], place)
	_shapes[shape].set_instance_transform(i, place)
	_shapes[shape].set_instance_custom_data(i, livery)
	_drawn[shape] = i + 1
	return true


func finish() -> void:
	for shape in _shapes.size():
		_shapes[shape].visible_instance_count = _drawn[shape]
	_shadows.visible_instance_count = _drawn[Shape.CAR] + _drawn[Shape.CAR_OUTLINE]
