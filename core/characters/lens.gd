# =============================================================================
# lens.gd — Lens: whoever stands right before the camera is seen through.
#
# The camera has no say in a crowded aisle: there is always somebody's back between it and
# the player. So nothing of a body is drawn nearer to it than an arm's length.
# =============================================================================
extends RefCounted
class_name Lens

## Metres. Nothing is drawn nearer than the first, all of it beyond the second.
const CLEAR: float = 0.7
const FULL: float = 1.7


static func keep_clear(material: BaseMaterial3D) -> void:
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = CLEAR
	material.distance_fade_max_distance = FULL
