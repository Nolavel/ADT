# =============================================================================
# person_props.gd — PersonProps: what somebody has in their hand while they do it.
#
# Some movements hold something. Without it they are a mime, so whoever plays one asks
# here what it is and PersonRig puts it into the right hand. Only for people with a body:
# from where one is a picture nobody sees a cup.
# =============================================================================
class_name PersonProps

const OF: Dictionary[StringName, StringName] = {
	&"own/drink": &"pouch",
	&"own/drink_idle": &"cup",
	&"own/phone_text": &"slate",
}
const CUP: Color = Color("b9a077")
const BREW: Color = Color("3a2a20")
const FOIL: Color = Color("c9b48c")
const SEAM: Color = Color("8a5a34")
const CASE: Color = Color("1b252c")
const SCREEN: Color = Color("8ce5df")

static var _built: Dictionary[StringName, ArrayMesh] = {}


## In the grip of the right hand: X is up when the hand holds a cup, Z out of the palm.
static func get_mesh(prop: StringName) -> ArrayMesh:
	if not _built.has(prop):
		var builder := MassBuilder.new()
		match prop:
			&"cup":
				builder.frame = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.0, 0.03))
				builder.prism(MassBuilder.get_ring(0.036), -0.045, 0.05, CUP)
				builder.prism(MassBuilder.get_ring(0.029), 0.05, 0.0515, BREW)
			&"pouch":
				## What a stall hands out: warm by itself, one eats out of its neck.
				builder.box(Vector3(0.13, 0.115, 0.05), Vector3(-0.015, 0.0, 0.035), FOIL)
				builder.box(Vector3(0.05, 0.075, 0.034), Vector3(0.072, 0.0, 0.035), FOIL.darkened(0.12))
				builder.box(Vector3(0.012, 0.085, 0.04), Vector3(0.1, 0.0, 0.035), SEAM)
				builder.box(Vector3(0.016, 0.12, 0.054), Vector3(-0.082, 0.0, 0.035), SEAM)
				builder.lamp(Vector3(0.018, 0.1, 0.002), Vector3(-0.03, 0.0, 0.061), Color("ff8a3c"), 1.6)
			&"slate":
				builder.box(Vector3(0.15, 0.08, 0.009), Vector3(0.025, 0.0, 0.022), CASE)
				builder.lamp(Vector3(0.136, 0.068, 0.002), Vector3(0.025, 0.0, 0.0272), SCREEN, 0.9)
		_built[prop] = builder.get_mesh()
	return _built[prop]
