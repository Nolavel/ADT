# =============================================================================
# figures.gd — Figures: people as pictures, a row (FigureRow) for each look.
#
# As a child of a carriage they move with it, and everybody's place is a place in the
# room.
# =============================================================================
extends Node3D
class_name Figures

const FAR: float = 90.0
const NOWHERE: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var _seen_from: float
var _are_far: bool
var _bounds: AABB
var _rows: Dictionary[PersonLook, FigureRow] = {}


## `are_far` for those nobody sees from nearer than FAR: a dozen pixels tall.
func _init(bounds: AABB, seen_from: float, are_far: bool = false) -> void:
	name = "Figures"
	_bounds = bounds
	_seen_from = seen_from
	_are_far = are_far


func get_row(look: PersonLook) -> FigureRow:
	if not _rows.has(look):
		var row := FigureRow.new(look, look.from_farther if _are_far else look.from_afar)
		row.custom_aabb = _bounds
		row.visibility_range_end = _seen_from
		add_child(row)
		_rows[look] = row
	return _rows[look]
