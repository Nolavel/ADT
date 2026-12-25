# =============================================================================
# city_rhythm.gd — CityRhythm: how busy the city is, by the hour.
#
# One day for everybody who fills it: people on foot, people who travel, traffic.
# The lamps have the same kind of curve in EnvironmentLightingSettings.
# =============================================================================
extends Resource
class_name CityRhythm

## Hour of the day, 0 to 24, to how much of what fits is there, 0 to 1.
@export var strollers: Curve
@export var travellers: Curve
@export var traffic: Curve
## Who eats at the stalls.
@export var meals: Curve
