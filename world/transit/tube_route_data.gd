# =============================================================================
# tube_route_data.gd — TubeRouteData
#
# Declarative spline specification for one pneumatic tube route inside
# TubeNetworkSystem. Pure data Resource so routes can later be authored or
# exported as .tres files without changing the runtime network builder.
# =============================================================================
class_name TubeRouteData
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var speed: float = 95.0
@export var tube_radius: float = 2.0
@export var is_loop: bool = false
@export var points: PackedVector3Array = PackedVector3Array()
@export var station_indices: PackedInt32Array = PackedInt32Array()
@export var accent_color: Color = Color(0.90, 0.66, 0.26, 1.0)
