# =============================================================================
# great_gallery_table.gd — GreatGalleryTable: the great gallery through the rim of the caldera,
# from the Narrows between two towers out to the terrace over the frozen sea. "The Long
# Light" is written over both its gates.
#
# The picture it goes back to is Stan's (2026-12-26): leaning pillars, light in stripes from
# one side, green at their feet, people small in it. Three straight runs of it, and where
# they meet a gate hides what comes. Each is a quarter of its own, for only the one round the
# player is peopled. How to plan it anew: LowerDoggerlandTable.
#
# It falls 18 metres from the caldera to the sea. The light comes from the north.
# =============================================================================
extends RefCounted
class_name GreatGalleryTable

const TITLE: String = "THE LONG LIGHT"
const FILES: Array[String] = ["quarter_gallery_west", "quarter_gallery_middle", "quarter_gallery_east"]
const TITLES: Array[String] = ["Great Gallery, west run", "Great Gallery, middle run", "Great Gallery, east run"]

## On the floor in the mouth, out in the caldera and out at the sea.
const WEST_GATE := Vector3(508.0, 118.0, -170.0)
const EAST_GATE := Vector3(1159.5, 100.0, -132.0)
## Of every run: degrees from east towards south, how many bays, and how high it ends.
const RUNS: Array[Vector3] = [Vector3(-3.0, 23.0, 112.5), Vector3(9.0, 24.0, 106.0), Vector3(3.8, 24.0, 100.0)]
const KINDS: Array[StringName] = [
	&"gallery_bay", &"gallery_bay", &"gallery_bay_stall", &"gallery_bay", &"gallery_bay_door", &"gallery_bay",
	&"gallery_bay", &"gallery_bay",
]


static func fill_west(to: QuarterPlanner) -> void:
	to.add_portal(TITLE, WEST_GATE, -90.0)
	_fill_run(to, 0)


static func fill_middle(to: QuarterPlanner) -> void:
	_fill_run(to, 1)


static func fill_east(to: QuarterPlanner) -> void:
	_fill_run(to, 2)
	to.add_portal(TITLE, EAST_GATE, 90.0)


## Where a run begins. The end of the last but one gate leads on from the run before.
static func get_start(run: int) -> Vector3:
	var at := WEST_GATE + Vector3.RIGHT * QuarterPlanner.GATE
	for i in run:
		at += get_ahead(i) * RUNS[i].y * Gallery.BAY + _get_knee(i) * QuarterPlanner.GATE
	return at


## Which way a run goes, downhill included.
static func get_ahead(run: int) -> Vector3:
	var level := WEST_GATE.y if run == 0 else RUNS[run - 1].z
	var falls := asin((level - RUNS[run].z) / (RUNS[run].y * Gallery.BAY))
	var turn := deg_to_rad(RUNS[run].x)
	return Vector3(cos(turn) * cos(falls), -sin(falls), sin(turn) * cos(falls))


## Level, halfway between the run and the next.
static func _get_knee(run: int) -> Vector3:
	var turn := deg_to_rad((RUNS[run].x + RUNS[run + 1].x) * 0.5)
	return Vector3(cos(turn), 0.0, sin(turn))


static func _fill_run(to: QuarterPlanner, run: int) -> void:
	var bays := int(RUNS[run].y)
	var from := get_start(run)
	var frame := to.add_gallery(from, get_ahead(run), bays, KINDS)
	if run < RUNS.size() - 1:
		to.add_knee(from + get_ahead(run) * bays * Gallery.BAY + _get_knee(run) * QuarterPlanner.GATE * 0.5, _get_knee(run))
	to.frame = frame
	for i in bays:
		var middle := -(i + 0.5) * Gallery.BAY
		var kind := i % KINDS.size()
		## They sit along the wall and look into the light, and somebody tends what grows.
		if kind == 0 or kind == 6:
			to.add_prop(&"ledge", Vector3(6.72, 0.0, middle + 1.6), -90.0)
		if kind == 3:
			to.add_job(Vector3(-5.75, 0.0, middle + 2.2), -90.0)
		if kind == 5:
			to.add_haunt(Vector3(-5.6, 0.0, middle + 0.9), -80.0)
			to.add_haunt(Vector3(-5.5, 0.0, middle + 2.1), -100.0)
		if kind == 1 and i % 16 > 8:
			to.add_haunt(Vector3(5.7, 0.0, middle - 0.6), 75.0)
	to.frame = Transform3D.IDENTITY
