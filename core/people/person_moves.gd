# =============================================================================
# person_moves.gd — PersonMoves: what is known of a movement besides its keys.
#
# tools/people_kit/make_moves.gd measures it and leaves it in the metadata, so that
# whoever plays a walk can go as fast as its feet do.
# =============================================================================
class_name PersonMoves

const PACE: StringName = &"pace"


## Hips a second (PersonFrame.hips), 0 for whoever stays where they are.
static func get_pace(move: Animation) -> float:
	return move.get_meta(PACE, 0.0)
