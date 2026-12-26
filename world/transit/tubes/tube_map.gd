# =============================================================================
# tube_map.gd — TubeMap: the tubes of one stratum as a drawing, for the board beside every
# bell. One has to know where to lean before one is in there.
#
# Seen from above as it is, north at the top: the ways people walk, the tubes over them, their
# stops, and where a lift goes to the other strata. Drawn once when the game starts.
# =============================================================================
extends Control
class_name TubeMap

## Of the drawing, pixels, and of the board it goes on, metres.
const PIXELS: Vector2i = Vector2i(1152, 864)
const BOARD: Vector2 = Vector2(1.6, 1.2)
## By their order in a network.
const COLORS: Array[Color] = [Color("6ed6d8"), Color("edac45"), Color("a6da74"), Color("eb8cbe")]
const NAMES: Array[String] = ["DOGGERLAND", "MANIFOLD", "GLARE"]
const PAPER: Color = Color("141d24")
const WAYS: Color = Color("41525e")
const INK: Color = Color("f5f0e0")
const LETTERS: int = 29
const TITLE: int = 40
## Round the drawing, and what the title takes.
const MARGIN: float = 56.0
const HEAD: float = 84.0
const DOT: float = 11.0

var level: int
var _scale: float
var _middle: Vector2
## What no name may cover.
var _taken: Array[Rect2] = []


func _init(of_level: int) -> void:
	level = of_level
	size = Vector2(PIXELS)
	var on_map := PackedVector2Array()
	for line in _get_lines():
		for point in _get_points(line, 0):
			on_map.append(Vector2(point.x, point.z))
	var bounds := Rect2(on_map[0] if not on_map.is_empty() else Vector2.ZERO, Vector2.ZERO)
	for at in on_map:
		bounds = bounds.expand(at)
	var room := Vector2(PIXELS) - Vector2(MARGIN * 2.0, MARGIN * 2.0 + HEAD)
	_scale = minf(room.x / maxf(bounds.size.x, 1.0), room.y / maxf(bounds.size.y, 1.0))
	_middle = bounds.get_center()


## The colour of a line, by its number among all of them.
static func get_color(line: int) -> Color:
	var first := line
	while first > 0 and TubeSystem.plan.levels[first - 1] == TubeSystem.plan.levels[line]:
		first -= 1
	return COLORS[(line - first) % COLORS.size()]


## On the board: from its middle, right and up, metres.
func get_place(point: Vector3) -> Vector2:
	var at := (_put(point) / Vector2(PIXELS) - Vector2.ONE * 0.5) * BOARD
	return Vector2(at.x, -at.y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for way in WayMap.WAYS:
		if WayMap.get_plates(way.points[0].y) == WayMap.levels[level]:
			_draw_way(way.points, WAYS, 4.0, way.is_ring)
	for line in _get_lines():
		_draw_way(_get_points(line, 0), PAPER, 18.0)
	_draw_branches()
	for line in _get_lines():
		_draw_way(_get_points(line, 0), get_color(line), 11.0)
	for finger: int in ShaftSystem.NAMES:
		var at := ShaftSystem.get_place(finger)
		_draw_lift(_put(Vector3(at.x, 0.0, at.y)))
	for line in _get_lines():
		for stop in TubeSystem.plan.stops[line]:
			var at := _put(_get_bell(stop))
			draw_circle(at, DOT + 3.0, PAPER)
			draw_circle(at, DOT, INK, false, 5.0, true)
			_taken.append(Rect2(at - Vector2.ONE * DOT * 1.4, Vector2.ONE * DOT * 2.8))
	for line in _get_lines():
		for stop in TubeSystem.plan.stops[line]:
			_write(TubeSystem.plan.titles[stop], _put(_get_bell(stop)))
	_draw_head()


func _draw_head() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(MARGIN * 0.6, 58.0), "TUBES   %s" % NAMES[level], HORIZONTAL_ALIGNMENT_LEFT, -1.0, TITLE, COLORS[1])
	var right := size.x - MARGIN * 0.6
	for entry: String in ["LIFT", "YOU ARE HERE"]:
		right -= font.get_string_size(entry, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTERS).x
		draw_string(font, Vector2(right, 56.0), entry, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTERS, INK)
		right -= 24.0
		if entry == "LIFT":
			_draw_lift(Vector2(right, 46.0))
		else:
			draw_circle(Vector2(right, 46.0), DOT, INK, true, -1.0, true)
		right -= 48.0


func _draw_lift(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2.ONE * 9.0, Vector2.ONE * 18.0), PAPER)
	draw_rect(Rect2(at - Vector2.ONE * 7.0, Vector2.ONE * 14.0), ShaftSystem.ACCENT)


func _draw_way(points: PackedVector3Array, color: Color, width: float, is_ring: bool = false) -> void:
	const EVERY: int = 4
	var drawn := PackedVector2Array()
	for i in points.size():
		if i % EVERY == 0 or i == points.size() - 1:
			drawn.append(_put(points[i]))
	if is_ring:
		drawn.append(drawn[0])
	if drawn.size() > 1:
		draw_polyline(drawn, color, width, true)


## Where one line leaves another one.
func _draw_branches() -> void:
	var plan := TubeSystem.plan
	for line in _get_lines():
		var first := plan.rows[2 * line][0]
		for piece in plan.pieces.size():
			if plan.next[piece].has(first) and not plan.ways_in.has(piece) and not _leads_from_a_bell(piece):
				_draw_way(plan.pieces[piece], get_color(line), 7.0)


func _leads_from_a_bell(piece: int) -> bool:
	for way_in in TubeSystem.plan.ways_in:
		if TubeSystem.plan.next[way_in].has(piece):
			return true
	return false


## Beside its stop, where it covers least.
func _write(title: String, at: Vector2) -> void:
	const OFF: float = 20.0
	var font := get_theme_default_font()
	var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTERS).x
	var high := LETTERS * 1.05
	var best := Rect2()
	var least := INF
	for place: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(-1, 1), Vector2(0, -1), Vector2(0, 1)]:
		var room := Rect2(at + Vector2(place.x * OFF, place.y * OFF * 1.3), Vector2(wide, high))
		room.position.x -= wide * (1.0 - place.x) * 0.5
		room.position.y -= high * (0.5 - place.y * 0.5) if place.y != 0.0 else high * 0.5
		var costs := 0.0 if place.y == 0.0 else 40.0
		for other in _taken:
			costs += room.intersection(other).get_area() * 3.0
		costs += _get_covered(room) * 14.0
		if not Rect2(Vector2(12.0, HEAD), size - Vector2(24.0, HEAD + 10.0)).encloses(room):
			costs += 100000.0
		if costs < least:
			least = costs
			best = room
	_taken.append(best)
	var from := best.position + Vector2(0.0, LETTERS * 0.86)
	draw_string_outline(font, from, title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTERS, 9, PAPER)
	draw_string(font, from, title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTERS, INK)


## How many points of the tubes are in there.
func _get_covered(room: Rect2) -> int:
	var count := 0
	for line in _get_lines():
		for point in _get_points(line, 0):
			count += int(room.has_point(_put(point)))
	return count


func _get_lines() -> PackedInt32Array:
	var lines := PackedInt32Array()
	for line in TubeSystem.plan.lines.size():
		if TubeSystem.plan.levels[line] == level:
			lines.append(line)
	return lines


func _get_points(line: int, side: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for piece in TubeSystem.plan.rows[2 * line + side]:
		points.append_array(TubeSystem.plan.pieces[piece])
	return points


func _get_bell(stop: int) -> Vector3:
	return TubeSystem.plan.pieces[TubeSystem.plan.ways_in[stop]][0]


func _put(point: Vector3) -> Vector2:
	return (Vector2(point.x, point.z) - _middle) * _scale + Vector2(PIXELS.x * 0.5, (PIXELS.y + HEAD) * 0.5)
