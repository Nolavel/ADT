# =============================================================================
# person_outfit.gd — PersonOutfit: the clothes of one on the body of another.
#
# A PersonLook is a whole person: the face belongs to the jacket. All men hang on one frame and all pictures are laid out
# alike (tools/people_kit), so face, neck and hands can be told from cloth by where they are in the picture. Here they are
# taken from one and the clothes from the other.
#
# The result is a PersonLook like any, for a PersonRig. It has no meshes for afar: nobody is in the crowd with it.
# =============================================================================
extends RefCounted
class_name PersonOutfit

## Where skin is in the picture of everybody: the head with what belongs to it, and the hands.
const HEAD: Rect2 = Rect2(0.666, 0.0, 0.334, 0.52)
const HANDS: Array[Rect2] = [Rect2(0.0, 0.825, 0.15, 0.175), Rect2(0.515, 0.825, 0.15, 0.175)]

static var _made: Dictionary[Array, PersonLook] = {}


## Cloth of `clothes`, skin of `who`. Both have to hang on the same frame.
static func make(clothes: PersonLook, who: PersonLook) -> PersonLook:
	if clothes == who or clothes.frame != who.frame:
		return clothes
	var key := [clothes, who]
	if not _made.has(key):
		_made[key] = _put_together(clothes, who)
	return _made[key]


static func _put_together(clothes: PersonLook, who: PersonLook) -> PersonLook:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pick(clothes.mesh, false))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pick(who.mesh, true))
	var look := PersonLook.new()
	look.frame = clothes.frame
	look.mesh = mesh
	look.painted = clothes.painted
	look.worn = clothes.worn
	look.wear_over(who)
	return look


static func _pick(mesh: ArrayMesh, is_skin: bool) -> Array:
	var arrays := mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var from: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var to := PackedInt32Array()
	for corner in range(0, from.size(), 3):
		if _is_skin((uvs[from[corner]] + uvs[from[corner + 1]] + uvs[from[corner + 2]]) / 3.0) == is_skin:
			to.append_array(from.slice(corner, corner + 3))
	arrays[Mesh.ARRAY_INDEX] = to
	return arrays


static func _is_skin(at: Vector2) -> bool:
	return HEAD.has_point(at) or HANDS[0].has_point(at) or HANDS[1].has_point(at)
