# =============================================================================
# make_moves.gd — the movements of people.json, on the bones of this game.
#
#   godot --headless --script res://tools/people_kit/make_moves.gd -- <sources> <which>
#
# <which> is man, woman or common; <sources> is what fetch.py has filled. Writes
# assets/people/moves/<which>.res. The three can run at the same time.
#
# Where a body goes as a whole, and how far it turns, is on the bone Root and nothing
# else is: whoever plays the clip takes it from there (AnimationMixer.root_motion_track)
# or leaves it. Hips are measured in their own height, so that short and long legs both
# reach the ground.
# =============================================================================
extends SceneTree

const LIST: String = "res://tools/people_kit/people.json"
const OUT: String = "res://assets/people/moves/%s.res"
const FPS: float = 30.0
const RIG: String = "%%GeneralSkeleton:%s"
## The ends of a clip that goes round are no farther apart than this, degrees.
const ROUND: float = 9.0
## A body that has gone or turned less than this in a clip has stayed.
const GONE: float = 0.25
const TURNED: float = 0.5
## Longer than this nobody watches: the clip goes round where it is most like its
## beginning, and the last of it leans over into that, seconds.
const LONG: float = 24.0
const SOONEST: float = 12.0
const LEANS: float = 0.8
## How far a joint may be from where it was in the source, degrees, and the hips, metres.
## Nobody counts fingers.
const OFF: float = 0.35
const OFF_FINGERS: float = 1.2
const OFF_HIPS: float = 0.0015
## A foot this near the lowest it gets stands on the ground, metres.
const STANDS: float = 0.025

var _bones := Humanoid.new()
var _hips: int = _bones.find("Hips")


## A clip as read: how every bone of the profile lies in every frame, where the hips
## are and which way they face.
class Take:
	var poses: Array = []
	var hips: PackedVector3Array = []
	var yaw: PackedFloat32Array = []
	var knows: PackedByteArray = []

	func get_last() -> int:
		return poses.size() - 1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sources := args[0]
	var which := args[1]
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var library := AnimationLibrary.new()
	if which == "common":
		var rest := _measure(sources.path_join("common/model.glb"), Humanoid.get_mannequin())
		for clip: String in list.common:
			## "name<" is that one from its end to its beginning.
			var from: String = list.common[clip]
			library.add_animation(clip, _make(clip, sources.path_join("common/%s.glb" % from.trim_suffix("<")),
					rest, clip in list.loops, from.ends_with("<")))
	else:
		var of: String = list.frames[which]
		var rest := _measure(sources.path_join("avatars/%s.fbx" % of.get_file()), Humanoid.get_biped())
		for clip: String in list.moves:
			var from: String = list.moves[clip][0 if which == "man" else 1]
			library.add_animation(clip, _make(clip, sources.path_join("moves/%s.fbx" % from), rest, false))
	var out := OUT % which
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var error := ResourceSaver.save(library, out, ResourceSaver.FLAG_COMPRESS)
	print("[make_moves] %s: %d movements, %.1f MB, error %d" % [out, library.get_animation_list().size(),
			FileAccess.open(out, FileAccess.READ).get_length() / 1e6, error])


func _process(_delta: float) -> bool:
	return true


func _measure(path: String, map: Dictionary[String, String]) -> Humanoid.Rest:
	var scene := Humanoid.open(path)
	var rest := _bones.measure(Humanoid.get_skeleton(scene), map)
	scene.free()
	return rest


func _make(called: String, path: String, rest: Humanoid.Rest, is_missing_its_end: bool,
		is_reversed: bool = false) -> Animation:
	var take := _read(path, rest)
	if is_reversed:
		take.poses.reverse()
		take.hips.reverse()
		take.yaw.reverse()
	if is_missing_its_end and _get_gap(take) > 0.3:
		## Made without the last frame, which is the first again.
		take.poses.append(take.poses[0])
		take.hips.append(take.hips[0])
		take.yaw.append(take.yaw[0])
	if take.get_last() > LONG * FPS and _get_gap(take) < ROUND:
		_cut_short(take)
	var last := take.get_last()
	var gone := take.hips[last] - take.hips[0]
	gone.y = 0.0
	var turned := take.yaw[last] - take.yaw[0]
	var is_round := _get_gap(take) < ROUND and absf(turned) < TURNED
	var move := Animation.new()
	move.length = last / FPS
	move.step = 1.0 / FPS
	move.loop_mode = Animation.LOOP_LINEAR if is_round else Animation.LOOP_NONE
	move.set_meta(PersonMoves.PACE, gone.length() / move.length if gone.length() > GONE
			else _get_pace(take, rest) if is_round else 0.0)
	_write(move, take, _get_way(take, gone if gone.length() > GONE else Vector3.ZERO, is_round),
			_get_turning(take, turned if absf(turned) > TURNED else 0.0))
	print("[make_moves] %-18s %5.2f s %s  %.2f m/s, goes %.2f m, turns %d" % [called, move.length,
			"round" if is_round else "once ", move.get_meta(PersonMoves.PACE) * rest.hips,
			gone.length() * rest.hips, rad_to_deg(turned)])
	return move


func _read(path: String, rest: Humanoid.Rest) -> Take:
	var scene := Humanoid.open(path)
	var skeleton := Humanoid.get_skeleton(scene)
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	var source := player.get_animation(player.get_animation_list()[0])
	var count := skeleton.get_bone_count()
	var places := PackedInt32Array()
	var turns := PackedInt32Array()
	places.resize(count)
	places.fill(-1)
	turns.resize(count)
	turns.fill(-1)
	for track in source.get_track_count():
		var bone := skeleton.find_bone(String(source.track_get_path(track)).get_slice(":", 1))
		if bone >= 0 and source.track_get_type(track) == Animation.TYPE_POSITION_3D:
			places[bone] = track
		elif bone >= 0 and source.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turns[bone] = track
	var take := Take.new()
	var theirs := PackedInt32Array()
	var back: Array[Basis] = []
	for i in _bones.names.size():
		theirs.append(skeleton.find_bone(rest.bones[i]) if rest.bones[i] != "" else -1)
		take.knows.append(1 if theirs[i] >= 0 else 0)
		back.append(rest.from[i].basis.inverse() * _bones.get_built(rest, i).basis)
	var at: Array[Transform3D] = []
	at.resize(count)
	for frame in maxi(roundi(source.length * FPS), 1) + 1:
		var now := minf(frame / FPS, source.length)
		for bone in count:
			var local := skeleton.get_bone_rest(bone).orthonormalized()
			if places[bone] >= 0:
				local.origin = source.position_track_interpolate(places[bone], now)
			if turns[bone] >= 0:
				local.basis = Basis(source.rotation_track_interpolate(turns[bone], now))
			var up := skeleton.get_bone_parent(bone)
			at[bone] = local if up < 0 else at[up] * local
		var pose: Array[Basis] = []
		for i in _bones.names.size():
			var up := _bones.parents[i]
			if theirs[i] >= 0:
				pose.append((at[theirs[i]].basis * back[i]).orthonormalized())
			else:
				pose.append(pose[up] * _bones.stand[up].inverse() * _bones.stand[i] if up >= 0 else Basis())
		take.poses.append(pose)
		take.hips.append(at[theirs[_hips]].origin / rest.hips)
		var facing := atan2(pose[_hips].z.x, pose[_hips].z.z)
		take.yaw.append(facing if frame == 0 else take.yaw[-1] + wrapf(facing - take.yaw[-1], -PI, PI))
	scene.free()
	return take


## Ends a long clip where the body stands most like it did at first.
func _cut_short(take: Take) -> void:
	var best := take.get_last()
	var least := INF
	for frame in range(int(SOONEST * FPS), int(LONG * FPS)):
		var off := (take.hips[frame] - take.hips[0]).length() * 4.0
		for i in range(_hips, _bones.names.size()):
			if not Humanoid.is_finger(_bones.names[i]):
				off += (take.poses[frame][i] as Basis).get_rotation_quaternion().angle_to(
						(take.poses[0][i] as Basis).get_rotation_quaternion())
		if off < least:
			least = off
			best = frame
	var leans := int(LEANS * FPS)
	var last_hips := take.hips[best]
	for k in leans + 1:
		var frame := best - leans + k
		var share := smoothstep(0.0, 1.0, float(k) / leans)
		## What the end is off by goes away over the last moments.
		take.hips[frame] += (take.hips[0] - last_hips) * share
		for i in range(_hips, _bones.names.size()):
			var over: Basis = (take.poses[0][i] as Basis) * (take.poses[best][i] as Basis).inverse() \
					if frame < best else Basis()
			if frame < best:
				var turn := Quaternion.IDENTITY.slerp(over.get_rotation_quaternion(), share)
				take.poses[frame][i] = Basis(turn) * (take.poses[frame][i] as Basis)
	take.poses.resize(best)
	take.poses.append(take.poses[0])
	take.hips.resize(best)
	take.hips.append(take.hips[0])
	take.yaw.resize(best)
	take.yaw.append(take.yaw[0])


## How far the last frame is from the first, degrees at the worst joint.
func _get_gap(take: Take) -> float:
	var worst := 0.0
	for i in range(_hips, _bones.names.size()):
		var up := _bones.parents[i]
		var first: Basis = (take.poses[0][up] as Basis).inverse() * (take.poses[0][i] as Basis)
		var last: Basis = (take.poses[-1][up] as Basis).inverse() * (take.poses[-1][i] as Basis)
		worst = maxf(worst, first.get_rotation_quaternion().angle_to(last.get_rotation_quaternion()))
	return rad_to_deg(worst)


## Where the body as a whole is in every frame: evenly along a walk, else where the hips
## are when they do not sway.
func _get_way(take: Take, gone: Vector3, is_even: bool) -> PackedVector3Array:
	var way := PackedVector3Array()
	var last := take.get_last()
	for frame in last + 1:
		if is_even or gone == Vector3.ZERO:
			way.append(gone * frame / last)
			continue
		var sum := Vector3.ZERO
		var weights := 0.0
		for k in range(-12, 13):
			var weight := exp(-k * k / 40.0)
			sum += (take.hips[clampi(frame + k, 0, last)] - take.hips[0]) * weight
			weights += weight
		way.append(Vector3(sum.x, 0.0, sum.z) / weights)
	return way


func _get_turning(take: Take, turned: float) -> PackedFloat32Array:
	var turning := PackedFloat32Array()
	var last := take.get_last()
	for frame in last + 1:
		var sum := 0.0
		var weights := 0.0
		for k in range(-12, 13):
			var weight := exp(-k * k / 40.0)
			sum += (take.yaw[clampi(frame + k, 0, last)] - take.yaw[0]) * weight
			weights += weight
		turning.append(sum / weights if turned != 0.0 else 0.0)
	return turning


## Hips a second somebody walks who stays on the spot: as fast as the foot that stands
## slides from under them.
func _get_pace(take: Take, rest: Humanoid.Rest) -> float:
	var toes: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var lowest := INF
	for frame in take.poses.size():
		for side in 2:
			var at := take.hips[frame] * rest.hips
			var up := _hips
			for part: String in ["UpperLeg", "LowerLeg", "Foot", "Toes"]:
				var bone := _bones.find(["Left", "Right"][side] + part)
				at += (take.poses[frame][up] as Basis) * _bones.get_joint(rest, bone)
				up = bone
			toes[side].append(at)
			lowest = minf(lowest, at.y)
	var over_x: Array[float] = []
	var over_z: Array[float] = []
	for frame in take.get_last():
		for side in 2:
			if maxf(toes[side][frame].y, toes[side][frame + 1].y) < lowest + STANDS:
				var slides := (toes[side][frame + 1] - toes[side][frame]) * FPS
				over_x.append(slides.x)
				over_z.append(slides.z)
	if over_x.is_empty():
		return 0.0
	over_x.sort()
	over_z.sort()
	@warning_ignore("integer_division")
	var middle := over_x.size() / 2
	var pace := Vector2(over_x[middle], over_z[middle]).length() / rest.hips
	return pace if pace > 0.2 else 0.0


func _write(move: Animation, take: Take, way: PackedVector3Array, turning: PackedFloat32Array) -> void:
	if way[-1] != Vector3.ZERO or turning[-1] != 0.0:
		var goes := move.add_track(Animation.TYPE_POSITION_3D)
		move.track_set_path(goes, RIG % "Root")
		var turns := move.add_track(Animation.TYPE_ROTATION_3D)
		move.track_set_path(turns, RIG % "Root")
		for frame in way.size():
			move.position_track_insert_key(goes, frame / FPS, way[frame])
			move.rotation_track_insert_key(turns, frame / FPS, Quaternion(Vector3.UP, turning[frame]))
	var from := Vector3(take.hips[0].x, 0.0, take.hips[0].z)
	var sways := PackedVector3Array()
	for frame in way.size():
		sways.append(Basis(Vector3.UP, -turning[frame]) * (take.hips[frame] - from - way[frame]))
	var hips := move.add_track(Animation.TYPE_POSITION_3D)
	move.track_set_path(hips, RIG % "Hips")
	for frame in _get_keys(sways.size(), func(a: int, b: int, k: int) -> bool:
			return sways[a].lerp(sways[b], float(k - a) / (b - a)).distance_to(sways[k]) < OFF_HIPS):
		move.position_track_insert_key(hips, frame / FPS, sways[frame])
	for i in range(_hips, _bones.names.size()):
		if take.knows[i] == 0:
			continue
		var turns: Array[Quaternion] = []
		for frame in way.size():
			var over: Basis = Basis(Vector3.UP, turning[frame]) if i == _hips \
					else take.poses[frame][_bones.parents[i]]
			var turn := (over.inverse() * (take.poses[frame][i] as Basis)).get_rotation_quaternion()
			turns.append(-turn if frame > 0 and turn.dot(turns[-1]) < 0.0 else turn)
		var off := deg_to_rad(OFF_FINGERS if Humanoid.is_finger(_bones.names[i]) else OFF)
		var track := move.add_track(Animation.TYPE_ROTATION_3D)
		move.track_set_path(track, RIG % _bones.names[i])
		for frame in _get_keys(turns.size(), func(a: int, b: int, k: int) -> bool:
				return turns[a].slerp(turns[b], float(k - a) / (b - a)).angle_to(turns[k]) < off):
			move.rotation_track_insert_key(track, frame / FPS, turns[frame])


## The frames worth keeping: between two of them every other one is where a straight way
## from the first to the second puts it.
func _get_keys(count: int, is_near: Callable) -> PackedInt32Array:
	var keys := PackedInt32Array([0])
	var from := 0
	while from < count - 1:
		var to := from + 1
		while to + 1 < count and to - from < 45:
			var fits := true
			for k in range(from + 1, to + 1):
				if not is_near.call(from, to + 1, k):
					fits = false
					break
			if not fits:
				break
			to += 1
		keys.append(to)
		from = to
	return keys
