# =============================================================================
# bake_crowd_moves.gd — what the crowd that has no bodies moves by (CrowdMoves).
#
#   godot --headless --script res://tools/people_kit/bake_crowd_moves.gd
#
# Every movement that a PersonManner of data/people/manners/ names, played on the bones
# of a man and of a woman and written down frame by frame. Run it again when a manner or
# assets/people/moves/ changes. A few seconds.
# =============================================================================
extends SceneTree

const MANNERS: String = "res://data/people/manners"
const FRAMES: Dictionary[String, String] = {
	"res://assets/people/man.res": "res://assets/people/man_crowd.res",
	"res://assets/people/woman.res": "res://assets/people/woman_crowd.res",
}
## Frames a second of a step, and of somebody who stands there. In between the shader
## goes evenly from one to the next.
const STEPS: float = 24.0
const STILL: float = 5.0
const TRACK: String = "%%GeneralSkeleton:%s"

var _bones := Humanoid.new()


func _initialize() -> void:
	var names: Array[StringName] = []
	for file in DirAccess.get_files_at(MANNERS):
		var manner: PersonManner = load(MANNERS.path_join(file))
		for posture: PersonManner.Posture in PersonManner.Posture.values():
			for move in manner.get_moves(posture):
				if not names.has(move):
					names.append(move)
	names.sort()
	for path in FRAMES:
		_bake(load(path), names, FRAMES[path], path)


func _process(_delta: float) -> bool:
	return true


func _bake(frame: PersonFrame, names: Array[StringName], out: String, frame_path: String) -> void:
	var moves := CrowdMoves.new()
	var rows := 0
	for name in names:
		var move := frame.moves.get_animation(name)
		var pace := PersonMoves.get_pace(move) * frame.hips
		var frames := maxi(roundi(move.length * (STEPS if pace > 0.0 else STILL)), 2)
		moves.places[name] = moves.table.size()
		moves.table.append(Vector4(rows, frames, move.length, pace * move.length))
		## The first once more at the end: from the last one on it goes back to it.
		rows += frames + 1
	var width := CrowdMoves.BONES.size() * 3
	var image := Image.create_empty(width, rows, false, Image.FORMAT_RGBAH)
	for name in names:
		var timing := moves.table[moves.places[name]]
		var move := frame.moves.get_animation(name)
		var tracks := PackedInt32Array()
		for bone in _bones.names:
			tracks.append(move.find_track(NodePath(TRACK % bone), Animation.TYPE_ROTATION_3D))
		var hips := move.find_track(NodePath(TRACK % "Hips"), Animation.TYPE_POSITION_3D)
		for k in int(timing.y) + 1:
			_write_row(image, int(timing.x) + k, frame, move, tracks, hips, fposmod(timing.z * k / timing.y, timing.z))
	moves.poses = ImageTexture.create_from_image(image)
	var error := ResourceSaver.save(moves, out, ResourceSaver.FLAG_COMPRESS)
	frame.crowd = load(out)
	ResourceSaver.save(frame, frame_path, ResourceSaver.FLAG_COMPRESS)
	print("[bake_crowd_moves] %s: %d movements, %d rows, %.1f MB, error %d" % [out, names.size(), rows,
			FileAccess.open(out, FileAccess.READ).get_length() / 1e6, error])


func _write_row(image: Image, row: int, frame: PersonFrame, move: Animation, tracks: PackedInt32Array,
		hips: int, now: float) -> void:
	var at: Array[Transform3D] = []
	for bone in _bones.names.size():
		var local := Transform3D(_bones.profile.get_reference_pose(bone).basis, frame.joints[bone])
		## The way of the whole body is not for a picture: it is told where to be.
		if tracks[bone] >= 0 and bone > 0:
			local.basis = Basis(move.rotation_track_interpolate(tracks[bone], now))
		if _bones.names[bone] == &"Hips":
			local.origin = move.position_track_interpolate(hips, now) * frame.hips
		at.append(at[_bones.parents[bone]] * local if bone > 0 else local)
		var place := CrowdMoves.BONES.find(_bones.names[bone])
		if place < 0:
			continue
		var takes := at[bone] * frame.skin.get_bind_pose(bone)
		for axis in 3:
			image.set_pixel(place * 3 + axis, row, Color(
					takes.basis.x[axis], takes.basis.y[axis], takes.basis.z[axis], takes.origin[axis]))
