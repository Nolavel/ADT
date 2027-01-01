# =============================================================================
# air_notice.gd — AirNotice: what the city shows of somebody, and what it pays for them
# (docs/NPC_REACTIONS.md, 5).
#
# It is the picture ONE witness took (VotiveCamera) and not who that was. There is no name in it and no actor
# id, and two of them are never laid side by side: the city does not guess that they mean the
# same man. That would be Attribution (docs/attribution.md, 5). Whoever meets him compares
# with their own eyes, and can only compare what they can make out from there.
# =============================================================================
extends RefCounted
class_name AirNotice

## Hours of the city for which it is shown, by how good the look was.
const LASTS: Dictionary[WitnessReport.ObservationLevel, float] = {
	WitnessReport.ObservationLevel.SILHOUETTE: 8.0,
	WitnessReport.ObservationLevel.EQUIPMENT: 16.0,
	WitnessReport.ObservationLevel.FACE: 48.0,
}

## What one can know him by, and it says so beside the picture. By SOMEBODY nobody finds anybody.
enum Known { SOMEBODY, THING, CARBINE, FACE }
## And what part of the price that is worth.
const WORTH: Dictionary[Known, float] = {Known.SOMEBODY: 0.2, Known.THING: 0.5, Known.CARBINE: 0.5, Known.FACE: 1.0}
const CARBINE: StringName = &"carbine"

var deed: Incident.Kind = Incident.Kind.ASSAULT
var level: WitnessReport.ObservationLevel = WitnessReport.ObservationLevel.SILHOUETTE
var seen: AppearanceSignature = null
## For the deed, if they had his face.
var price: int = 0
var picture: Image = null:
	set(value):
		picture = value
		_texture = ImageTexture.create_from_image(value) if value != null else null
## Hour of the city the report came in, and how high up that was.
var made: float = 0.0
var stratum: WorldSystems.Stratum = WorldSystems.Stratum.DOGGERLAND
## The deed: several may have seen the same one.
var done_at: float = 0.0
var place: Vector3 = Vector3.ZERO
## The player has seen it on his own Votive (VotiveNews).
var is_told: bool = false

var _texture: ImageTexture = null


func get_texture() -> Texture2D:
	return _texture


func get_known() -> Known:
	if level >= WitnessReport.ObservationLevel.FACE:
		return Known.FACE
	if seen == null or seen.drawn == &"":
		return Known.SOMEBODY
	return Known.CARBINE if seen.drawn == CARBINE else Known.THING


## What is paid by now. It melts away with the notice itself.
func get_price(now: float) -> int:
	return roundi(price * WORTH[get_known()] * clampf(1.0 - (now - made) / LASTS[level], 0.0, 1.0))


func get_hours_left(now: float) -> float:
	return LASTS[level] - (now - made)


func is_over(now: float) -> bool:
	return now - made >= LASTS[level]


func is_about(incident: Incident) -> bool:
	return is_equal_approx(done_at, incident.timestamp) and place.is_equal_approx(incident.position)


## Whether somebody who looks like that could be the one, for an eye that makes out as much as
## `makes_out`. A face is a face. Without one it is the thing in the hand that gives him away:
## a dark jacket is half the street.
func fits(looks: AppearanceSignature, makes_out: WitnessReport.ObservationLevel) -> bool:
	if looks == null or seen == null or makes_out < level:
		return false
	match level:
		WitnessReport.ObservationLevel.SILHOUETTE:
			return seen.drawn != &"" and seen.same_drawn(looks) and seen.same_worn(looks)
		WitnessReport.ObservationLevel.EQUIPMENT:
			return seen.drawn != &"" and seen.same_drawn(looks)
	return seen.same_face(looks)


func to_save_data() -> Dictionary:
	return {
		"deed": int(deed), "level": int(level), "seen": seen.to_save_data(), "price": price, "made": made, "stratum": int(stratum),
		"done_at": done_at, "place": [place.x, place.y, place.z], "is_told": is_told,
		"picture": Marshalls.raw_to_base64(picture.save_webp_to_buffer(true, 0.7)) if picture != null else "",
	}


static func from_save_data(data: Dictionary) -> AirNotice:
	var notice := AirNotice.new()
	notice.deed = int(data.get("deed", Incident.Kind.ASSAULT)) as Incident.Kind
	notice.level = int(data.get("level", WitnessReport.ObservationLevel.SILHOUETTE)) as WitnessReport.ObservationLevel
	notice.seen = AppearanceSignature.from_save_data(data.get("seen", {}) as Dictionary)
	notice.price = int(data.get("price", 0))
	notice.made = float(data.get("made", 0.0))
	notice.stratum = int(data.get("stratum", 0)) as WorldSystems.Stratum
	notice.done_at = float(data.get("done_at", 0.0))
	var at: Array = data.get("place", [0.0, 0.0, 0.0])
	notice.place = Vector3(float(at[0]), float(at[1]), float(at[2]))
	var packed := String(data.get("picture", ""))
	if not packed.is_empty():
		var image := Image.new()
		if image.load_webp_from_buffer(Marshalls.base64_to_raw(packed)) == OK:
			notice.picture = image
	notice.is_told = bool(data.get("is_told", false))
	return notice
