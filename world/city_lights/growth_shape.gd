# =============================================================================
# growth_shape.gd — GrowthShape: what a tower looks like over its old roof (TowerGrowth).
#
# A collar with struts where the next age has set its feet on the old roof, belts of machinery
# through the Manifold, then white walls with terraces, steps and a mast. Five shapes; two of them have
# an opening large enough to fly through. All of it is boxes: TowerShell puts them into the one
# mesh a tower has, and the large ones into its body.
# =============================================================================
extends RefCounted
class_name GrowthShape

const WALL: int = 1
const PLAIN: int = 0
const STEEL: int = 7
const OXIDE: int = 8
const SCREEN: int = 9
const MACHINES: int = 11
## What one flies through: wide, and high.
const GAP: float = 17.0
const WINDOW_HIGH: float = 38.0
const TERRACE_OUT: float = 3.8
const TERRACES_EVERY: float = 96.0
const BELTS_EVERY: float = 290.0
const BRIDGES_EVERY: float = 104.0


class Box:
	var size: Vector3
	var at: Vector3
	var finish: int
	## In the body as well.
	var is_solid: bool
	## Only drawn from nearer.
	var is_trim: bool

	func _init(how_large: Vector3, where: Vector3, made_of: int, solid: bool, trim: bool) -> void:
		size = how_large
		at = where
		finish = made_of
		is_solid = solid
		is_trim = trim


var boxes: Array[Box] = []
## Its highest point.
var tip: float = 0.0

var _wide: float
var _glare: float
var _dice := RandomNumberGenerator.new()


## All heights over the foot of the tower. `wide` is the old upper mass.
func _init(id: String, shape: int, wide: float, roof: float, top: float, glare: float) -> void:
	_wide = wide
	_glare = glare
	_dice.seed = ("shape of " + id).hash()
	_set_foot(roof)
	var long := top - roof
	match shape:
		TowerGrowth.Shape.TWIN:
			var parts := maxf(glare + 24.0, roof + long * 0.3) if top - glare > 150.0 else roof + long * 0.5
			_mass(wide, roof, parts)
			_belts(roof, parts)
			var turn := _dice.randi() % 2
			var slab := (wide - GAP) * 0.5
			for side: float in [-1.0, 1.0]:
				var high := top if side > 0.0 else top - (top - parts) * _dice.randf_range(0.10, 0.28)
				var aside := side * (GAP + slab) * 0.5
				var middle := Vector3(0.0, (parts + high) * 0.5, aside) if turn == 0 else Vector3(aside, (parts + high) * 0.5, 0.0)
				_box(Vector3(wide, high - parts, slab) if turn == 0 else Vector3(slab, high - parts, wide), middle, WALL)
				var head := Vector3(wide * 0.62, 26.0, slab * 0.74) if turn == 0 else Vector3(slab * 0.74, 26.0, wide * 0.62)
				_box(head, Vector3(middle.x, high + 13.0, middle.z), WALL)
				_box(head * Vector3(0.45, 1.5, 0.45), Vector3(middle.x, high + 45.0, middle.z), PLAIN)
				_mast(Vector3(middle.x, high + 64.0, middle.z), 62.0 if side > 0.0 else 30.0)
			## Bridges from one half to the other, far enough apart to fly between.
			var up := parts + BRIDGES_EVERY * 0.8
			while up < top - (top - parts) * 0.3:
				_box(Vector3(wide * 0.24, 8.0, GAP + 1.0) if turn == 0 else Vector3(GAP + 1.0, 8.0, wide * 0.24), Vector3(0.0, up, 0.0), WALL)
				up += BRIDGES_EVERY
			_terrace(wide, parts)
		TowerGrowth.Shape.CROSS:
			var lower := top - long * _dice.randf_range(0.10, 0.2)
			_box(Vector3(wide, top - roof, wide * 0.56), Vector3(0.0, (roof + top) * 0.5, 0.0), WALL)
			_box(Vector3(wide * 0.56, lower - roof, wide), Vector3(0.0, (roof + lower) * 0.5, 0.0), WALL)
			_belts(roof, lower)
			_terraces(wide, roof, lower, 0.78)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					_box(Vector3(4.2, top + 10.0 - roof, 4.2), Vector3(x * wide * 0.36, (roof + top + 10.0) * 0.5, z * wide * 0.36), PLAIN)
			_steps(Vector2(wide * 0.8, wide * 0.44), top, 3)
		TowerGrowth.Shape.WINDOW:
			var low := glare + _dice.randf_range(34.0, 60.0)
			var high := low + WINDOW_HIGH
			_mass(wide, roof, low)
			_belts(roof, low)
			var turn := _dice.randi() % 2
			var pier := (wide - GAP - 2.0) * 0.5
			for side: float in [-1.0, 1.0]:
				var aside := side * (wide - pier) * 0.5
				_box(Vector3(wide, WINDOW_HIGH, pier) if turn == 0 else Vector3(pier, WINDOW_HIGH, wide),
						Vector3(0.0, (low + high) * 0.5, aside) if turn == 0 else Vector3(aside, (low + high) * 0.5, 0.0), WALL)
			_terrace(wide, low)
			_terrace(wide, high + 2.0)
			_mass(wide, high, top)
			_terraces(wide, high, top, 1.0)
			_steps(Vector2(wide, wide) * 0.84, top, 4)
		TowerGrowth.Shape.BLADE:
			var side := -1.0 if _dice.randf() < 0.5 else 1.0
			var lower := top - long * _dice.randf_range(0.22, 0.36)
			_box(Vector3(wide * 0.66, top - roof, wide), Vector3(side * wide * 0.17, (roof + top) * 0.5, 0.0), WALL)
			_box(Vector3(wide * 0.34, lower - roof, wide * 0.76), Vector3(-side * wide * 0.33, (roof + lower) * 0.5, 0.0), WALL)
			_box(Vector3(3.4, top + 74.0 - roof, wide * 0.42), Vector3(side * (wide * 0.5 + 1.0), (roof + top + 74.0) * 0.5, 0.0), PLAIN)
			_belts(roof, lower)
			_terraces(wide, roof, lower, 0.9)
			_box(Vector3(wide * 0.38, 9.0, wide * 0.8), Vector3(-side * wide * 0.33, lower + 4.5, 0.0), PLAIN)
			_box(Vector3(wide * 0.4, 34.0, wide * 0.6), Vector3(side * wide * 0.2, top + 17.0, 0.0), WALL)
			_mast(Vector3(side * wide * 0.2, top + 34.0, 0.0), 88.0)
		TowerGrowth.Shape.BOUND:
			_box(Vector3(wide, top - roof, wide), Vector3(0.0, (roof + top) * 0.5, 0.0), WALL)
			_belts(roof, glare - 330.0)
		_:
			var first := maxf(roof + long * 0.42, minf(glare - 40.0, top - 60.0))
			var second := lerpf(first, top, 0.58)
			_mass(wide, roof, first)
			_mass(wide * 0.84, first, second)
			_mass(wide * 0.68, second, top)
			_belts(roof, first)
			_terrace(wide, first)
			_terrace(wide * 0.84, second)
			_terraces(wide, roof, first, 1.0)
			for x: float in [-0.5, 0.5]:
				for z: float in [-0.5, 0.5]:
					_box(Vector3(4.4, first + 16.0 - roof, 4.4), Vector3(x * wide, (roof + first + 16.0) * 0.5, z * wide), PLAIN)
					_box(Vector3(3.4, second + 12.0 - first, 3.4), Vector3(x * wide * 0.84, (first + second + 12.0) * 0.5, z * wide * 0.84), PLAIN)
			_steps(Vector2(wide, wide) * 0.56, top, 3)


func _box(size: Vector3, at: Vector3, finish: int, is_solid: bool = true, is_trim: bool = false) -> void:
	boxes.append(Box.new(size, at, finish, is_solid, is_trim))
	tip = maxf(tip, at.y + size.y * 0.5)


func _mass(wide: float, from: float, to: float) -> void:
	_box(Vector3(wide, to - from, wide), Vector3(0.0, (from + to) * 0.5, 0.0), WALL)
	## Two piers up every side.
	for q in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		for x: float in [-0.22, 0.22]:
			var size := (turn * Vector3(1.9, 0.0, 1.5)).abs() + Vector3.UP * (to - from + 3.0)
			_box(size, turn * Vector3(x * wide, 0.0, wide * 0.5 + 0.5) + Vector3.UP * (from + to + 3.0) * 0.5, PLAIN, false, true)


## Where the new stands on the old: a slab wider than either, struts down the old wall.
func _set_foot(roof: float) -> void:
	_box(Vector3(_wide + 8.0, 7.0, _wide + 8.0), Vector3(0.0, roof + 1.0, 0.0), MACHINES)
	_box(Vector3(_wide + 3.0, 22.0, _wide + 3.0), Vector3(0.0, roof + 15.0, 0.0), SCREEN)
	for q in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		for x: float in [-0.36, 0.36]:
			_box((turn * Vector3(3.6, 0.0, 3.0)).abs() + Vector3.UP * 92.0,
					turn * Vector3(x * _wide, 0.0, _wide * 0.5 + 1.3) + Vector3.UP * (roof - 14.0), OXIDE, false)


## Machinery storeys every so often, only below the Glare.
func _belts(from: float, to: float) -> void:
	var up := from + BELTS_EVERY * _dice.randf_range(0.7, 1.1)
	while up < minf(to, _glare - 190.0) - 40.0:
		var high := _dice.randf_range(9.0, 17.0)
		_box(Vector3(_wide + 2.4, high, _wide + 2.4), Vector3(0.0, up, 0.0), [STEEL, OXIDE, SCREEN][_dice.randi() % 3], false)
		up += BELTS_EVERY * _dice.randf_range(0.75, 1.2)


func _terraces(wide: float, from: float, to: float, part: float) -> void:
	var up := maxf(_glare + 40.0, from + 30.0)
	while up < to - 24.0:
		_terrace(wide * part, up)
		up += TERRACES_EVERY


func _terrace(wide: float, up: float) -> void:
	var out := wide + TERRACE_OUT * 2.0
	_box(Vector3(out, 1.8, out), Vector3(0.0, up, 0.0), PLAIN)
	for q in 4:
		var turn := Basis(Vector3.UP, q * PI * 0.5)
		_box((turn * Vector3(out, 0.0, 0.4)).abs() + Vector3.UP * 1.2, turn * Vector3(0.0, 0.0, out * 0.5 - 0.2) + Vector3.UP * (up + 1.5), PLAIN, false, true)


func _steps(size: Vector2, from: float, count: int) -> void:
	var up := from
	for i in count:
		var high := 40.0 - i * 9.0
		_box(Vector3(size.x, high, size.y), Vector3(0.0, up + high * 0.5, 0.0), WALL if i < count - 1 else PLAIN)
		_box(Vector3(size.x + 2.4, 1.4, size.y + 2.4), Vector3(0.0, up + high - 0.7, 0.0), PLAIN, false)
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				_box(Vector3(2.2, high + 7.0, 2.2), Vector3(x * size.x, up + (high + 7.0) * 0.5, z * size.y), PLAIN, false, true)
		up += high
		size *= 0.66
	_mast(Vector3(0.0, up, 0.0), 58.0)


func _mast(foot: Vector3, high: float) -> void:
	_box(Vector3(2.8, high * 0.4, 2.8), foot + Vector3.UP * high * 0.2, PLAIN)
	_box(Vector3(0.9, high, 0.9), foot + Vector3.UP * high * 0.5, PLAIN, false)
