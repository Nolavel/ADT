# =============================================================================
# way_out.gd — WayOut: how people get to a platform and away from it.
# =============================================================================
extends CrowdVenue
class_name WayOut


## Somebody sets out for the platform, unless the player would see them appear.
func send_somebody_up() -> void:
	pass


## Somebody at the end of the platform wants to leave.
func take_down(_citizen: Citizen) -> void:
	pass
