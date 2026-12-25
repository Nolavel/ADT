# =============================================================================
# artery_network.gd — ArteryNetwork: the arteries and every flight on them, as data.
#
# A flight is where a hover is after every second, from the bay it comes out of to the
# bay it goes into. It leaves every PERIOD seconds, day and night, and how many of them
# really fly is up to the hour. Nothing has to be simulated: a clock says where everybody
# is, to the shader for the whole city and to ArteryTraffic for those near the player.
#
# ArteryPlanner writes it.
# =============================================================================
extends Resource
class_name ArteryNetwork

const PERIOD: float = 30.0
## Side of a cell in `cells`, metres.
const CELL: float = 200.0

## All flights one behind the other: a point for every second.
@export var points: PackedVector3Array = PackedVector3Array()
## By flight: its first point, how many it has, when it leaves within the period, and the
## strata it leaves from and goes to.
@export var flights: PackedInt32Array = PackedInt32Array()
@export var lengths: PackedInt32Array = PackedInt32Array()
@export var leaves: PackedFloat32Array = PackedFloat32Array()
@export var from_stratum: PackedByteArray = PackedByteArray()
@export var to_stratum: PackedByteArray = PackedByteArray()
## Where they come out of a tower: on the wall, +Z out of it.
@export var bays: Array[Transform3D] = []
## Ways through towers: the middle of each, Z along it, and how deep it is.
@export var portals: Array[Transform3D] = []
@export var portal_depths: PackedFloat32Array = PackedFloat32Array()
## Along the middle of every line at intervals, -Z ahead: what marks it in the air.
@export var marks: Array[Transform3D] = []
## Who comes through a cube of the world: flight, from which second to which, by threes.
@export var cells: Dictionary[Vector3i, PackedInt32Array] = {}


func add_flight(samples: PackedVector3Array, leaves_at: float, from: int, to: int) -> void:
	flights.append(points.size())
	lengths.append(samples.size())
	leaves.append(leaves_at)
	from_stratum.append(from)
	to_stratum.append(to)
	points.append_array(samples)
	var flight := flights.size() - 1
	var cell := get_cell(samples[0])
	var from_second := 0
	for second in range(1, samples.size() + 1):
		var here := get_cell(samples[second]) if second < samples.size() else Vector3i.MAX
		if here != cell:
			if not cells.has(cell):
				cells[cell] = PackedInt32Array()
			cells[cell].append_array([flight, from_second, second])
			cell = here
			from_second = second


static func get_cell(at: Vector3) -> Vector3i:
	return Vector3i((at / CELL).floor())


## 0 to 1, always the same for the same two numbers, here and in artery_traffic.gdshader.
static func roll(a: int, b: int) -> float:
	const MASK: int = 0xFFFFFFFF
	var h := ((a * 73856093) & MASK) ^ ((b * 19349663) & MASK)
	h ^= h >> 13
	h = (h * 1274126177) & MASK
	h ^= h >> 16
	return (h & 65535) / 65536.0


func add_line(middle: PackedVector3Array, is_ring: bool, _stratum: int) -> void:
	const EVERY: float = 190.0
	var gone := EVERY * 0.5
	for i in middle.size() - (0 if is_ring else 1):
		var ahead := middle[(i + 1) % middle.size()] - middle[i]
		gone += ahead.length()
		if gone >= EVERY:
			gone -= EVERY
			marks.append(Transform3D(Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z), Vector3.UP), middle[i]))


## No mark inside a tower.
func finish() -> void:
	marks = marks.filter(func(mark: Transform3D) -> bool:
			for i in portals.size():
				var at := portals[i].affine_inverse() * mark.origin
				if absf(at.z) < portal_depths[i] * 0.5 + 25.0 and absf(at.x) < 30.0 and absf(at.y) < 30.0:
					return false
			return true)


## Where the one of flight `flight` is that left `seconds` ago. Catmull-Rom, as the shader
## has it (artery_traffic.gdshader).
func get_point(flight: int, seconds: float) -> Vector3:
	var last := lengths[flight] - 1
	var at := clampf(seconds, 0.0, last)
	var i := mini(int(at), last - 1)
	var part := at - i
	var base := flights[flight]
	var a := points[base + maxi(i - 1, 0)]
	var b := points[base + i]
	var c := points[base + i + 1]
	var d := points[base + mini(i + 2, last)]
	return b.cubic_interpolate(c, a, d, part)
