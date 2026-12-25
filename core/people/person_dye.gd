# =============================================================================
# person_dye.gd — PersonDye: what colours somebody wears.
#
# The cloth itself is grey in the picture, so one body can be dressed in any of these
# and a new one is three colours in the inspector. Skin, hair, boots and leather keep
# the colour they were painted in.
# =============================================================================
extends Resource
class_name PersonDye

@export var upper: Color = Color("6a6b6d")
@export var lower: Color = Color("3c3f45")
## The shirt under a jacket, a hard hat, an apron.
@export var accent: Color = Color("c9c2b4")
