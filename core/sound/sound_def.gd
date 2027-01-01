# =============================================================================
# sound_def.gd — SoundDef: one sound of the city, how loud it is and how far it carries.
#
# Everything a record cannot say about itself. Whoever makes the noise names it by `id`
# and says where; the rest stands in data/sound_bank.tres.
# =============================================================================
extends Resource
class_name SoundDef

@export var id: StringName = &""
## One of them is played, never the same twice running. A single one that loops is a hum:
## it is lent a voice for as long as it is near (SoundscapeSystem).
@export var streams: Array[AudioStream] = []
## City: out there. Here: in the same place as the player. Signs: on the glass of the eye.
@export var bus: StringName = &"City"
## dB, over what the record has.
@export_range(-60.0, 24.0, 0.5) var loudness: float = 0.0
## It is as loud as that from so far, no louder from nearer, and cannot be heard from
## beyond `reach`, metres.
@export var near: float = 4.0
@export var reach: float = 60.0
## How much higher or lower it may come out, as a part of its pitch.
@export_range(0.0, 0.5) var spread: float = 0.0
## No more of it at a time, and no sooner after the last one, seconds.
@export var most: int = 4
@export var gap: float = 0.0
## Attack and release in seconds for a sustained sound. Contacts need faster edges than ambience.
@export var envelope: Vector2 = Vector2(0.35, 0.45)
## Something one can be inside of. There one hears that from inside, and not this.
@export var is_vehicle: bool = false
