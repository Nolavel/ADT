# =============================================================================
# voice_line.gd — VoiceLine: something said, and by whom.
#
# The text is what the subtitles show. Both come out of tools/sound_kit/voice_lines.py, and
# so does data/voice_bank.tres: change them there, or the voice will say something else.
# =============================================================================
extends Resource
class_name VoiceLine

@export var id: StringName = &""
@export var speaker: String = ""
@export var text: String = ""
@export var stream: AudioStream = null


## As a title stands in the names of the lines about it: OUTER ICE, outer_ice.
static func slug(title: String) -> String:
	return title.to_lower().replace(" ", "_").replace("-", "_").replace("'", "")
