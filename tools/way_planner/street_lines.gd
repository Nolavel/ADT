# =============================================================================
# street_lines.gd — StreetLines: the main streets of the island, as they are meant to be.
#
# Stan, 2026-12-26: the whole island gets built up, and what holds it together are main streets
# for people on foot that join each other and go through the wall of the caldera in tunnels.
# A ring round Maruyama, four streets out from it, a street round the island on the slope
# outside. Each has a colour, and a line of light of that colour leads along it (GuidingLine).
#
# What is built says STREETS, the map is docs/island_streets_plan.md. A new quarter goes where one of
# them is or is going to be.
# =============================================================================
extends RefCounted
class_name StreetLines

const RING: Color = Color("ffe2b8")
const EAST: Color = Color("ff8a4a")
const SOUTH: Color = Color("5fd0c4")
const WEST: Color = Color("c79bff")
const NORTH: Color = Color("9fd76a")
const OUTER: Color = Color("ffd24a")

## Of the streets out from the ring: from the ring, the mouth inside, the mouth outside, where it
## comes to the decks over the ice (x and z), and whether it is there.
const STREETS: Dictionary[String, Array] = {
	"EAST STREET": [Vector2(287.0, -163.0), Vector2(508.0, -170.0), Vector2(1159.5, -132.0), Vector2(1244.0, -100.0), true],
	"SOUTH STREET": [Vector2(-64.0, 385.0), Vector2(-48.0, 556.0), Vector2(-51.0, 956.0), Vector2(-80.0, 1640.0), false],
	"WEST STREET": [Vector2(-372.0, -190.0), Vector2(-492.0, -191.0), Vector2(-1000.0, -330.0), Vector2(-1640.0, -20.0), false],
	"NORTH STREET": [Vector2(40.0, -318.0), Vector2(105.0, -573.0), Vector2(330.0, -1160.0), Vector2(790.0, -1420.0), false],
}
