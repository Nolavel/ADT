# =============================================================================
# street_air.gd — StreetAir: the air between two rows of houses.
#
# It is thick there: steam, smoke, what drips and dries. One sees the next corner and not the
# one after that, and what is near is as clear as anywhere. A box; at its edge it thins out into
# the air of the stratum (EnvironmentLightingSystem).
# =============================================================================
extends RefCounted
class_name StreetAir

## From the edge of the box outwards, metres.
const EDGE: float = 16.0
const BEGINS: float = 12.0
const ENDS: float = 150.0
const CURVE: float = 0.72
const DENSITY: float = 0.93
## What the lamps of the street make of it at night, linear: smoke over sodium (docs/three_strata_plan.md).
const NIGHT: Color = Color(0.118, 0.076, 0.043)

var _into: Transform3D
var _half: Vector3


## `box` is the frame of its middle.
func _init(box: Transform3D, size: Vector3) -> void:
	_into = box.affine_inverse()
	_half = size * 0.5


## 1 within, 0 outside.
func get_share(at: Vector3) -> float:
	var out := ((_into * at).abs() - _half).max(Vector3.ZERO)
	return smoothstep(EDGE, 0.0, out.length())
