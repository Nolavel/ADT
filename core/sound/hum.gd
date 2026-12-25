# =============================================================================
# hum.gd — Hum: put one beside anything that stands still and makes a noise.
#
# A pump, a vent, a transformer: a place in a scene, or `add_child(Hum.new(&"vent", at))` in
# whatever builds one. There may be hundreds of them. They are not asked one by one:
# SoundscapeSystem reports them all, as any system does whose things hum (Heard).
# =============================================================================
extends Node3D
class_name Hum

const GROUP: StringName = &"hums"

## Its SoundDef in data/sound_bank.tres. The record of it has to loop.
@export var sound: StringName = &""
@export_range(0.0, 1.0) var loudness: float = 1.0
@export_range(0.5, 2.0) var pitch: float = 1.0


func _init(of_sound: StringName = &"", at: Vector3 = Vector3.ZERO, at_pitch: float = 1.0) -> void:
	sound = of_sound
	position = at
	pitch = at_pitch


func _ready() -> void:
	add_to_group(GROUP)
