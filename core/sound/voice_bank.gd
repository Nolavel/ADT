# =============================================================================
# voice_bank.gd — VoiceBank: every VoiceLine there is. One of them, data/voice_bank.tres.
#
# How loud a voice is and how far it carries is not here but in the SoundDef of whatever it
# comes out of: a loudspeaker of a train, a radio, a cruiser (Speaker).
# =============================================================================
extends Resource
class_name VoiceBank

@export var lines: Array[VoiceLine] = []
