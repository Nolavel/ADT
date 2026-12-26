# =============================================================================
# tube_trip.gd — TubeTrip: the quickest way through the tubes from one stop to another:
# which pieces, when each begins after getting in, and how long all of it takes.
# =============================================================================
extends RefCounted
class_name TubeTrip

var from: int
var to: int
var pieces := PackedInt32Array()
var begins := PackedFloat32Array()
var seconds: float = 0.0


## From a stop to every other there is a way to, the nearest first.
static func find_all(from_stop: int, plan: TubePlan, ways: Array[TubeWay]) -> Array[TubeTrip]:
	var starts: Dictionary[int, float] = {plan.ways_in[from_stop]: 0.0}
	var came: Dictionary[int, int] = {}
	var open: Array[int] = [plan.ways_in[from_stop]]
	while not open.is_empty():
		var here := open[0]
		for piece in open:
			if starts[piece] < starts[here]:
				here = piece
		open.erase(here)
		var ends := starts[here] + ways[here].seconds
		for next in plan.next[here]:
			if ends < starts.get(next, INF):
				starts[next] = ends
				came[next] = here
				if not open.has(next):
					open.append(next)
	var trips: Array[TubeTrip] = []
	for stop in plan.titles.size():
		var piece := plan.ways_out[stop]
		if stop == from_stop or not starts.has(piece):
			continue
		var trip := TubeTrip.new()
		trip.from = from_stop
		trip.to = stop
		trip.seconds = starts[piece] + ways[piece].seconds
		trip.pieces.append(piece)
		while came.has(piece):
			piece = came[piece]
			trip.pieces.append(piece)
		trip.pieces.reverse()
		for leg in trip.pieces:
			trip.begins.append(starts[leg])
		trips.append(trip)
	trips.sort_custom(func(a: TubeTrip, b: TubeTrip) -> bool: return a.seconds < b.seconds)
	return trips
