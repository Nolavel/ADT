# =============================================================================
# hub_deck.gd — HubDeck: the deck at the foot of Maruyama where one changes.
#
# The tube from CALDERA and from the ice ends here, and the lift to the Manifold and the
# Glare goes up from here. It starts level with the ridge beside the tower and reaches out
# over the slope to where the shaft stands. Built like every deck (DeckBuilder).
# =============================================================================
extends Node3D
class_name HubDeck

const LEVEL: float = 213.0
const AREA: Rect2 = Rect2(44.0, 31.0, 22.0, 33.0)
## Where one steps over from the ridge, along the edge at the back.
const WAY_ON: Vector2 = Vector2(49.0, 57.0)
const PILES: Vector2i = Vector2i(3, 4)


func _ready() -> void:
	name = "HubDeck"
	var plates := DeckPlates.new()
	var middle := AREA.get_center()
	plates.add(DeckPlates.Kind.SQUARE, Transform3D(Basis.IDENTITY, Vector3(middle.x, LEVEL, middle.y)), AREA.size)
	var back := AREA.position
	var front := AREA.end
	for line: Array in [
			[Vector2(back.x, back.y), Vector2(WAY_ON.x, back.y)], [Vector2(WAY_ON.y, back.y), Vector2(front.x, back.y)],
			[Vector2(front.x, back.y), front], [front, Vector2(back.x, front.y)], [Vector2(back.x, front.y), back]]:
		plates.rails.append(Vector3(line[0].x, LEVEL, line[0].y))
		plates.rails.append(Vector3(line[1].x, LEVEL, line[1].y))
	for i in PILES.x:
		for k in PILES.y:
			var part := (Vector2(i, k) + Vector2.ONE * 0.5) / Vector2(PILES)
			var at := AREA.position + AREA.size * part
			plates.piles.append(Vector3(at.x, LEVEL - 0.6, at.y))
	DeckBuilder.new(plates).build(self, WaySystem.make_material(true))
