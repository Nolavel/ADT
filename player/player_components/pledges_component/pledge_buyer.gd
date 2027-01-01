# =============================================================================
# pledge_buyer.gd — PledgeBuyer: somebody in the Glare has bought what was his (PledgesComponent).
#
# While he is up there one of those about him wears it: a thin pink ring over the head. Whoever lies on
# the floor can be searched (SearchComponent), and that is how he gets it back. It is a robbery like any other.
# Who it is is settled when he comes near enough to see them, and it stays with them while they are about.
# =============================================================================
extends Node
class_name PledgeBuyer

const LOOK_TICKS: int = 40
const NEAR: float = 55.0
## Not somebody who stands next to him already.
const NOT_NEARER: float = 9.0
const PINK: Color = Color(1.0, 0.16, 0.52)
## Over their eyes.
const OVER_THE_EYES: float = 0.21

var pledges: PledgesComponent = null

var _who: NPCBase = null
## Bodies are lent: with another id it is somebody else.
var _id: StringName = &""
var _has: PledgesComponent.Part
var _ring: MeshInstance3D = null


func _physics_process(_delta: float) -> void:
	if Engine.get_physics_frames() % LOOK_TICKS != 0:
		return
	var sold := pledges.get_sold()
	if _who != null and (not is_instance_valid(_who) or _who.actor_id != _id or not _who.is_visible_in_tree() or not sold.has(_has)):
		_let_go()
	if _who == null and not sold.is_empty():
		_find(sold[0])


func has_it(body: NPCBase) -> bool:
	return body != null and body == _who and body.actor_id == _id


func take_back() -> PledgesComponent.Part:
	var part := _has
	_let_go()
	pledges.give_back(part)
	return part


func _find(part: PledgesComponent.Part) -> void:
	var player := pledges.get_parent() as Node3D
	if player.global_position.y < WorldSystems.STRATUM_MANIFOLD_TOP:
		return
	var nearest := NEAR
	for node in get_tree().get_nodes_in_group(ActorBase.GROUP_PERCEIVED_ACTOR):
		var body := node as NPCBase
		if body == null or body.nature != ActorBase.Nature.HUMAN or body.archetype == null or body.archetype.responds_by_approaching \
				or body.is_seated() or body.is_knocked_down() or not body.is_visible_in_tree():
			continue
		var away := body.global_position.distance_to(player.global_position)
		if away > NOT_NEARER and away < nearest:
			nearest = away
			_who = body
	if _who == null:
		return
	_who.ensure_actor_id()
	_id = _who.actor_id
	_has = part
	_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.135
	ring.outer_radius = 0.168
	ring.rings = 28
	ring.ring_segments = 5
	_ring.mesh = ring
	## Not a lamp: in the sun of the Glare that would burn out to white, and grey it must not be.
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = PINK
	_ring.material_override = look
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = (_who.get_node(^"Rig") as PersonRig).get_eye_world_pos().y - _who.global_position.y + OVER_THE_EYES
	_who.add_child(_ring)


func _let_go() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null
	_who = null
	_id = &""
