# =============================================================================
# wayside.gd — Wayside: whoever of the crowd was driven off from where people are.
#
# They stand about until nobody looks, and are gone.
# =============================================================================
extends CrowdVenue
class_name Wayside


func look_after(now: float) -> void:
	for citizen: Citizen in people.duplicate():
		if not crowd.is_seen(citizen.get_position(now)):
			crowd.dismiss(citizen)


func direct(citizen: Citizen, _now: float) -> void:
	citizen.wait(10.0, FigureSheet.Clip.ON_THE_LINE)


func is_on_ground() -> bool:
	return true
