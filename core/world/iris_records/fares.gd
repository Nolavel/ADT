# =============================================================================
# fares.gd — Fares: what getting about costs, all of it in one place to tune.
# What money is in this city: docs/architecture/money.md.
# =============================================================================
extends Resource
class_name Fares

@export_group("A ride, in credit")
@export var bus: int = 2
@export var metro: int = 4
## The line above the clouds.
@export var sky: int = 8
@export var tube: int = 6
## The tubes that go up through the clouds, and the one that rings the city there.
@export var shaft: int = 12
@export var car: int = 4
## Another one for every so many metres at the wheel.
@export var car_metres: float = 500.0

@export_group("The body, in credit")
## A bowl at a stall: over the ice and in the caldera, in the Manifold, in the Glare.
@export var meal: int = 3
@export var meal_high: int = 6
@export var meal_glare: int = 12
## Out of a wall in the Manifold: a cup, an hour in a bed, a bath, a quarter of an hour of heat.
@export var cup: int = 2
@export var bed_hour: int = 3
@export var bath: int = 4
@export var heat: int = 2
## In a hall of the Glare: at a table, at the counter, in an armchair.
@export var dinner: int = 18
@export var cup_glare: int = 8
@export var quiet_hour: int = 12
## A night, however long. What is not there is owed: nobody is turned away.
@export var bed: int = 10

@export_group("Money")
## On the eye of somebody the city has not seen before.
@export var start_credit: int = 30
## What a machine gives for a token.
@export var token_worth: int = 3
## Owed by whoever goes through without paying.
@export var fine: int = 20

@export_group("Wages")
## The driver of a bus gets this for every passenger, of a train for every stop.
@export var bus_driver: int = 1
@export var train_driver: int = 2
## An hour under a green sign of the Manifold. A double shift is eight of them, paid for at the end.
@export var hour_of_hands: int = 3
@export var hour_at_night: int = 5
@export var hour_of_welding: int = 5
@export var double_shift: int = 36
