# =============================================================================
# way_map.gd — WayMap: where people walk and where hovers fly, for whoever must not
# stand there. Pure data, there before any system is. WayPlanner writes it.
# =============================================================================
extends RefCounted
class_name WayMap

## What lies farther above or below is in another stratum.
const STRATUM_APART: float = 500.0

const WAYS: Array[WayLine] = [
	preload("res://data/ways/caldera_path.tres"),
	preload("res://data/ways/metro_walk.tres"),
	preload("res://data/ways/lower_row.tres"),
	preload("res://data/ways/swale_row.tres"),
	preload("res://data/ways/hollow_path.tres"),
	preload("res://data/ways/west_shore.tres"),
	preload("res://data/ways/west_court.tres"),
	preload("res://data/ways/west_hill.tres"),
	preload("res://data/ways/bimini_line.tres"),
	preload("res://data/ways/market_steps.tres"),
	preload("res://data/ways/darwins_garden.tres"),
	preload("res://data/ways/darwins_quarry.tres"),
	preload("res://data/ways/darwins_row.tres"),
	preload("res://data/ways/shelf.tres"),
	preload("res://data/ways/shelf_walk.tres"),
	preload("res://data/ways/shelf_roof.tres"),
	preload("res://data/ways/shelf_roof_walk.tres"),
	preload("res://data/ways/chutes.tres"),
	preload("res://data/ways/chutes_lane.tres"),
	preload("res://data/ways/belt_01.tres"),
	preload("res://data/ways/belt_02.tres"),
	preload("res://data/ways/belt_03.tres"),
	preload("res://data/ways/belt_04.tres"),
	preload("res://data/ways/belt_05.tres"),
	preload("res://data/ways/belt_06.tres"),
	preload("res://data/ways/belt_07.tres"),
	preload("res://data/ways/belt_08.tres"),
	preload("res://data/ways/belt_09.tres"),
	preload("res://data/ways/belt_10.tres"),
	preload("res://data/ways/belt_11.tres"),
	preload("res://data/ways/belt_12.tres"),
	preload("res://data/ways/belt_13.tres"),
	preload("res://data/ways/belt_14.tres"),
	preload("res://data/ways/belt_15.tres"),
	preload("res://data/ways/belt_16.tres"),
	preload("res://data/ways/belt_17.tres"),
	preload("res://data/ways/belt_18.tres"),
	preload("res://data/ways/belt_19.tres"),
	preload("res://data/ways/link_n1.tres"),
	preload("res://data/ways/link_n2.tres"),
	preload("res://data/ways/link_n3.tres"),
	preload("res://data/ways/link_n4.tres"),
	preload("res://data/ways/link_n5.tres"),
	preload("res://data/ways/link_w1.tres"),
	preload("res://data/ways/link_w2.tres"),
	preload("res://data/ways/link_w3.tres"),
	preload("res://data/ways/link_w4.tres"),
	preload("res://data/ways/link_s1.tres"),
	preload("res://data/ways/link_s2.tres"),
	preload("res://data/ways/link_s3.tres"),
	preload("res://data/ways/link_s4.tres"),
	preload("res://data/ways/ring_deck.tres"),
	preload("res://data/ways/finger_deck_0.tres"),
	preload("res://data/ways/finger_deck_1.tres"),
	preload("res://data/ways/finger_deck_2.tres"),
	preload("res://data/ways/finger_deck_4.tres"),
	preload("res://data/ways/finger_deck_5.tres"),
	preload("res://data/ways/manifold_ring.tres"),
	preload("res://data/ways/sky_square_0.tres"),
	preload("res://data/ways/sky_square_2.tres"),
	preload("res://data/ways/sky_square_5.tres"),
	preload("res://data/ways/glare_crown.tres"),
	preload("res://data/ways/glare_north.tres"),
	preload("res://data/ways/glare_west.tres"),
	preload("res://data/ways/glare_south.tres"),
	preload("res://data/ways/glare_east.tres"),
	preload("res://data/ways/glare_head_0.tres"),
	preload("res://data/ways/glare_head_2.tres"),
	preload("res://data/ways/glare_head_5.tres"),
]
const AIRWAYS: Array[Airway] = [
	preload("res://data/ways/air_b1.tres"),
	preload("res://data/ways/air_b2.tres"),
	preload("res://data/ways/air_b3.tres"),
	preload("res://data/ways/air_caldera.tres"),
	preload("res://data/ways/air_belt.tres"),
	preload("res://data/ways/air_belt_back.tres"),
	preload("res://data/ways/air_ring_high.tres"),
	preload("res://data/ways/air_ring_low.tres"),
	preload("res://data/ways/air_finger_0.tres"),
	preload("res://data/ways/air_finger_1.tres"),
	preload("res://data/ways/air_finger_2.tres"),
	preload("res://data/ways/air_finger_4.tres"),
	preload("res://data/ways/air_finger_5.tres"),
]
## By WorldSystems.DECK_LEVELS. Not a constant: what stands in one is read when scripts
## are compiled, before there is a DeckPlates.
static var levels: Array[DeckPlates] = [
	preload("res://data/ways/plates.tres"),
	preload("res://data/ways/plates_manifold.tres"),
	preload("res://data/ways/plates_glare.tres"),
]
## On the slopes of the island, every floor of them at a height of its own.
static var quarters: Array[QuarterPlan] = [
	preload("res://data/ways/quarter_lower_doggerland.tres"),
	preload("res://data/ways/quarter_west_shore.tres"),
	preload("res://data/ways/quarter_bimini_line.tres"),
	preload("res://data/ways/quarter_darwins_west.tres"),
	preload("res://data/ways/quarter_darwins_middle.tres"),
	preload("res://data/ways/quarter_darwins_east.tres"),
	preload("res://data/ways/quarter_shelf.tres"),
	preload("res://data/ways/quarter_shelf_square.tres"),
	preload("res://data/ways/quarter_chutes.tres"),
	preload("res://data/ways/quarter_belt_01.tres"),
	preload("res://data/ways/quarter_belt_02.tres"),
	preload("res://data/ways/quarter_belt_03.tres"),
	preload("res://data/ways/quarter_belt_04.tres"),
	preload("res://data/ways/quarter_belt_05.tres"),
	preload("res://data/ways/quarter_belt_06.tres"),
	preload("res://data/ways/quarter_belt_07.tres"),
	preload("res://data/ways/quarter_belt_08.tres"),
	preload("res://data/ways/quarter_belt_09.tres"),
	preload("res://data/ways/quarter_belt_10.tres"),
	preload("res://data/ways/quarter_belt_11.tres"),
	preload("res://data/ways/quarter_belt_12.tres"),
	preload("res://data/ways/quarter_belt_13.tres"),
	preload("res://data/ways/quarter_belt_14.tres"),
	preload("res://data/ways/quarter_belt_15.tres"),
	preload("res://data/ways/quarter_belt_16.tres"),
	preload("res://data/ways/quarter_belt_17.tres"),
	preload("res://data/ways/quarter_belt_18.tres"),
	preload("res://data/ways/quarter_belt_19.tres"),
	preload("res://data/ways/quarter_link_n1.tres"),
	preload("res://data/ways/quarter_link_n2.tres"),
	preload("res://data/ways/quarter_link_n3.tres"),
	preload("res://data/ways/quarter_link_n4.tres"),
	preload("res://data/ways/quarter_link_n5.tres"),
	preload("res://data/ways/quarter_link_w1.tres"),
	preload("res://data/ways/quarter_link_w2.tres"),
	preload("res://data/ways/quarter_link_w3.tres"),
	preload("res://data/ways/quarter_link_w4.tres"),
	preload("res://data/ways/quarter_link_s1.tres"),
	preload("res://data/ways/quarter_link_s2.tres"),
	preload("res://data/ways/quarter_link_s3.tres"),
	preload("res://data/ways/quarter_link_s4.tres"),
]


## All there is to walk on beside the ways: the decks, then the quarters.
static func get_all_plates() -> Array[DeckPlates]:
	var all: Array[DeckPlates] = levels.duplicate()
	all.append_array(quarters)
	return all


## Height of the floor of a quarter at a point, or NAN where there is none: there one
## stands on the ground.
static func get_floor(at: Vector3) -> float:
	for quarter in quarters:
		var height := quarter.get_floor(at)
		if not is_nan(height):
			return height
	return NAN


## Metres to the edge of the nearest floor of a quarter seen from above, below zero on it.
static func get_room_to_quarters(at: Vector3) -> float:
	var room := INF
	for quarter in quarters:
		for plate in quarter.get_near(at):
			if absf(quarter.places[plate].origin.y - at.y) < STRATUM_APART:
				room = minf(room, quarter.get_room_beside(plate, at))
	return room


## The plates of the level nearest to that height.
static func get_plates(height: float) -> DeckPlates:
	var best := 0
	for i in WorldSystems.DECK_LEVELS.size():
		if absf(WorldSystems.DECK_LEVELS[i] - height) < absf(WorldSystems.DECK_LEVELS[best] - height):
			best = i
	return levels[best]


## Metres to the edge of the nearest way or plate of a stratum seen from above, below
## zero on it.
static func get_room(point: Vector3, with_squares: bool = true) -> float:
	var room := INF
	for way in WAYS:
		if absf(way.points[0].y - point.y) < STRATUM_APART:
			room = minf(room, get_room_beside(way, point))
	var plates := get_plates(point.y)
	for plate in plates.get_near(point):
		if with_squares or plates.kinds[plate] != DeckPlates.Kind.SQUARE:
			room = minf(room, plates.get_room_beside(plate, point))
	return room


static func get_room_beside(way: WayLine, point: Vector3) -> float:
	var along := way.find(point)
	var on_way := way.get_point(along)
	var away := Vector2(on_way.x - point.x, on_way.z - point.z).length()
	if way.is_ring or along > 0.02 and along < way.get_length() - 0.02 or away < 0.02:
		return away - way.half_width
	## Its end is square.
	var beyond := way.place(along).affine_inverse() * point
	return maxf(absf(beyond.x) - way.half_width, absf(beyond.z))


## Moves a place along its own line until nothing one walks on is nearer than `margin`:
## `place_at` gives the point for a distance, `from` is the wanted one. A square is wide
## enough to walk round whatever stands on it.
static func keep_off(place_at: Callable, from: float, margin: float) -> float:
	for step in 40:
		for way: float in [1.0, -1.0]:
			var at := from + way * step * 2.0
			if get_room(place_at.call(at), false) >= margin:
				return at
	return from
