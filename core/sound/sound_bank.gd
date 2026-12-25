# =============================================================================
# sound_bank.gd — SoundBank: every SoundDef there is. One of them, data/sound_bank.tres.
#
# The same shape as ComicEffectCatalog. The two share the names of events and nothing
# else: a drawn THUD and a heard one are two statements (docs/visual_language.md §5).
# =============================================================================
extends Resource
class_name SoundBank

@export var sounds: Array[SoundDef] = []
