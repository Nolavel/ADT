# =============================================================================
# person_rig.gd — PersonRig: the body of a character, the player's or anybody's.
#
# One skeleton, one mesh on it, one AnimationPlayer. What a script needs of a body it
# asks here and not by a path into the scene.
#
#   own/…  how this frame moves: a man and a woman have the same names in it
#   all/…  what is the same for both: fights, weapons, ladders
#
# wear() makes somebody else of them. Nothing is created or freed for it. The man in the
# scene is there for the editor: to fit a thing into a hand one has to see the hand.
# =============================================================================
extends Node3D
class_name PersonRig

const OWN: StringName = &"own"
const UPPER: StringName = &"upper"
const LOWER: StringName = &"lower"
const ACCENT: StringName = &"accent"
const ALL_FROM: StringName = &"all_from"

@export var look: PersonLook
@export var dye: PersonDye
## Nearer to the camera than this they are seen through (Lens). The player always is near
## and always is what one looks at.
@export var fades_within: float = Lens.FULL

var _held: MeshInstance3D = null

@onready var skeleton: Skeleton3D = %GeneralSkeleton
@onready var animations: AnimationPlayer = %AnimationPlayer
@onready var body: MeshInstance3D = %Body
@onready var look_at_modifier: LookAtModifier3D = %LookAt
@onready var head: BoneAttachment3D = %Head
@onready var eye_anchor: Marker3D = %EyeAnchor
@onready var votive: VotiveProjector = %VotiveProjector
@onready var right_grip: Node3D = %RightGrip
@onready var left_grip: Node3D = %LeftGrip


func get_eye_world_pos() -> Vector3:
	return eye_anchor.global_position if is_instance_valid(eye_anchor) else global_position + Vector3(0.0, 1.56, 0.0)


func _ready() -> void:
	if look != null:
		_put_on()


func wear(new_look: PersonLook, new_dye: PersonDye) -> void:
	look = new_look
	dye = new_dye if new_dye != null else PersonDye.new()
	if is_node_ready():
		_put_on()


func _put_on() -> void:
	if animations.has_animation_library(OWN):
		if animations.get_animation_library(OWN) != look.frame.moves:
			animations.remove_animation_library(OWN)
			animations.add_animation_library(OWN, look.frame.moves)
	else:
		animations.add_animation_library(OWN, look.frame.moves)
	look.frame.fit(skeleton)
	body.mesh = look.mesh
	body.skin = look.frame.skin
	for surface in look.mesh.get_surface_count():
		body.set_surface_override_material(surface, look.get_material(surface))
	body.set_instance_shader_parameter(UPPER, dye.upper)
	body.set_instance_shader_parameter(LOWER, dye.lower)
	body.set_instance_shader_parameter(ACCENT, dye.accent)
	body.set_instance_shader_parameter(ALL_FROM, fades_within)


## In the right hand, one of PersonProps, or nothing.
func hold(prop: StringName) -> void:
	if _held == null:
		if prop == &"":
			return
		_held = MeshInstance3D.new()
		_held.name = "Held"
		_held.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		right_grip.add_child(_held)
	_held.visible = prop != &""
	if _held.visible:
		_held.mesh = PersonProps.get_mesh(prop)


## Metres a second of a clip that goes somewhere, for these legs.
func get_pace(clip: StringName) -> float:
	return PersonMoves.get_pace(animations.get_animation(clip)) * skeleton.motion_scale
