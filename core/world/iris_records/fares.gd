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
## In the Manifold and at the clinic below: skin printed and a bone set. And clothes cleaned by light.
@export var mend: int = 9
@export var clean: int = 3
## The curtain of light in the doorway of a hall of the Glare does both.
@export var veil: int = 14
## In a hall of the Glare: at a table, at the counter, in an armchair.
@export var dinner: int = 18
@export var cup_glare: int = 8
@export var quiet_hour: int = 12
## A night, however long. What is not there is owed: nobody is turned away.
@export var bed: int = 10

@export_group("Money")
## The name in the eye he comes with.
@export var first_holder: String = "SYD FORTUNE"
## The names one may come by with other eyes, one after the other.
@export var other_holders: PackedStringArray = ["TOMAS REY", "IVO LINDQVIST", "DANTE OKORO", "NILS HARGREAVE", "RUBEN KATO", "MARLON VEGA"]
## On the eye of somebody the city has not seen before.
@export var start_credit: int = 30
## What a machine gives for a coupon.
@export var coupon_worth: int = 3
## What the one in Doggerland wants who changes eyes, in coupons.
@export var new_eyes: int = 25
## And for closing him up, in coupons.
@export var stapled: int = 10
## For a part of himself, in the order of PledgesComponent.Part, and how much more it costs to have it back.
@export var pawn_pays: PackedInt32Array = [60, 50, 40, 30, 20]
@export var ransom: float = 1.5
## Hours of the city until it is sold.
@export var pawned_for: float = 48.0
## What LOANS gives, how much more goes back, and the hours of the city until they stop being friendly.
@export var loan: int = 60
@export var loan_back: float = 1.5
@export var loan_for: float = 24.0
## More than that nobody may owe them at once.
@export var loan_most: int = 150
## Of whatever comes in, this goes to them.
@export var loan_takes: float = 0.5
## Owed by whoever goes through without paying.
@export var fine: int = 20

@export_group("Other people's wages, in credit")
## What somebody of the Manifold has on the eye after a shift.
@export var shift_pay: Vector2i = Vector2i(18, 30)
