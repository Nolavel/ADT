# =============================================================================
# bake_lods_cli.gd — pre-bake all startup Copies LODs into a single binary bank.
#
#   godot --headless --path . -s res://tools/render_probe/bake_lods_cli.gd
#   godot --headless --path . -s res://tools/render_probe/bake_lods_cli.gd -- --out=res://data/lod_cache.bin
#
# Boots world.tscn until Ring 0 streaming settles, then compacts the in-memory
# Copies LOD cache into a single ZSTD-compressed bank file so even a first-time
# cold boot skips runtime ImporterMesh.generate_lods() calls.
# =============================================================================
extends SceneTree

const DEFAULT_OUT_PATH: String = "res://data/lod_cache.bin"
const MAX_BOOT_FRAMES: int = 600
const SETTLE_TICKS: int = 60


func _initialize() -> void:
	change_scene_to_file("res://world/world.tscn")
	_run()


func _run() -> void:
	var out_path: String = _parse_out_path()
	var started_ms: int = Time.get_ticks_msec()

	var waited: int = 0
	while get_first_node_in_group(&"incident_registry") == null and waited < MAX_BOOT_FRAMES:
		await process_frame
		waited += 1

	for _tick in SETTLE_TICKS:
		await physics_frame

	Copies.close_cache_writer()
	var written: int = Copies.export_cache_file(out_path)
	var stats: Dictionary = Copies.get_cache_stats()
	var elapsed_s: float = float(Time.get_ticks_msec() - started_ms) / 1000.0

	if written < 0:
		push_error("[BakeLODs] Failed to write LOD cache bank to %s" % out_path)
		quit(1)
		return

	var size_mb: float = 0.0
	var check_file: FileAccess = FileAccess.open(out_path, FileAccess.READ)
	if check_file != null:
		size_mb = float(check_file.get_length()) / (1024.0 * 1024.0)
		check_file.close()

	print("[BakeLODs] wrote %d entries (%.2f MB) to %s (hits=%d misses=%d baked=%d user=%d elapsed=%.2fs)" % [
		written,
		size_mb,
		out_path,
		int(stats.get("hits", 0)),
		int(stats.get("misses", 0)),
		int(stats.get("loaded_baked", 0)),
		int(stats.get("loaded_user", 0)),
		elapsed_s,
	])
	quit(0)


func _parse_out_path() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			var value: String = arg.substr(6).strip_edges()
			if not value.is_empty():
				return value
	return DEFAULT_OUT_PATH
