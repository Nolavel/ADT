# =============================================================================
# save_system.gd — SaveSystem, a WORLD_SYSTEM_SCRIPTS entry (world.gd),
# created via .new() like every other Node-system.
#
# Walks the other systems and moves dictionaries between them and disk. That
# is the entire job — it knows nothing about lodging, sleeping, or any
# in-fiction reason a save happens. Something else (today: LodgingRoom, once
# it exists) decides WHEN to call save_to_slot(); this file only decides HOW.
#
# The save/load contract is three optional methods, checked by has_method()
# exactly like WORLD_SYSTEM_SCRIPTS' existing on_world_ready(context) hook —
# a system opts in by implementing all three, and is skipped silently if it
# implements none:
#
#   get_save_key() -> StringName   — a key that outlives the system's own
#                                     class name (see below)
#   get_save_data() -> Dictionary  — primitives/arrays/dictionaries only
#   load_save_data(data: Dictionary) -> void
#
# get_save_key() exists so the payload's top-level keys are NOT class names:
# renaming a script (and its class_name with it) must not orphan a save
# file, so the key is a value the system states explicitly, independent of
# whatever its script happens to be called this week. GameClockSystem and
# IncidentRegistry are the two systems that implement this today, proving
# the lifecycle on a trivial payload and a hard one respectively — see
# docs/scope_horizon.md, H1.
#
# Payload shape on disk:
#   {
#     "version": 1,
#     "meta": {"saved_unix": <int>, "slot": <int>},   # optional, backward-compatible
#     "systems": {"<save_key>": {...system's own dict...}, ...}
#   }
#
# Atomic writes & backup recovery:
#   save_to_slot() writes to slot_<n>.json.tmp, flushes and validates the JSON
#   before touching the live file, rotates any healthy existing slot_<n>.json
#   to slot_<n>.json.bak (never overwriting a healthy backup with a corrupt
#   primary), then atomically renames .tmp into slot_<n>.json.
#   load_from_slot() tries slot_<n>.json first and automatically falls back to
#   slot_<n>.json.bak with a push_warning if the primary is missing, corrupt,
#   or carries an incompatible version.
#
# "version" is written from the very first save this project ever produces.
# A save file with a version this code does not recognise is refused outright
# (push_warning, no partial apply) rather than half-loaded — a save format
# with no version field is a migration problem that can never be fixed after
# the fact, so it does not get the chance to happen here.
#
# No Node references, no Object instances, no scene-instance resource paths
# leave a system's get_save_data() — dictionaries/arrays/primitives only. If
# a system cannot express its state that way, that system has a defect;
# SaveSystem does not widen the contract to accommodate it (see
# IncidentRegistry's own history: it used to hold a Node3D perpetrator
# reference and had to grow a stable id specifically to become saveable).
# =============================================================================
extends Node
class_name SaveSystem

## Emitted right after a slot file is flushed to disk so quiet UI indicators
## (such as the corner brass AutosaveSeal) can react without coupling SaveSystem to UI.
signal saved(slot: int)

## Directory saves live under, one JSON file (+ .bak) per slot.
const SAVE_DIRECTORY: String = "user://saves"
## Player-facing save slots (0..SLOT_COUNT - 1). Isolated slots outside this
## range (such as CI test slot 99) remain usable without changing active_slot.
const SLOT_COUNT: int = 3
## Written into every save's "version" field. Bump only alongside a migration
## path for old saves — there is none today, so an old version is refused,
## not upgraded.
const SAVE_FORMAT_VERSION: int = 1
## Lookup group for consumers that can't reach this through WorldContext —
## same reasoning as IncidentRegistry.GROUP_INCIDENT_REGISTRY: LodgingRoom
## (world/lodging/) is a static scene instance placed directly in a
## streamed block, not a WORLD_SYSTEM_SCRIPTS/3D_ENTITY_SCENES/UI_SCENES
## entry, so it never receives on_world_ready(). Resolved via
## get_tree().get_first_node_in_group().
const GROUP_SAVE_SYSTEM: StringName = &"save_system"

## Snapshot of WorldContext.systems, taken once in on_world_ready() — the
## same array world.gd builds from WORLD_SYSTEM_SCRIPTS, in that same order.
## Walked by both save_to_slot() and load_from_slot(); this system does not
## keep its own separate registry.
var _systems: Array[Node] = []

## The main menu has been asked to go on with a saved game: the next world begins with it.
static var continues: bool = false
## Active player slot (0..SLOT_COUNT - 1), chosen in the main menu and used by
## default whenever gameplay callers omit an explicit slot index.
static var active_slot: int = 0


func _ready() -> void:
	add_to_group(GROUP_SAVE_SYSTEM)
	InputSystems.debug_save_pressed.connect(_on_debug_save_pressed)
	InputSystems.debug_load_pressed.connect(_on_debug_load_pressed)


## WORLD_SYSTEM_SCRIPTS' optional lifecycle hook (world.gd) — the only thing
## this system needs from it is the already-built systems list; it has no
## use for player/camera/stream_container.
func on_world_ready(context: WorldContext) -> void:
	_systems = context.systems
	if continues:
		continues = false
		load_from_slot.call_deferred(active_slot)


## Collects every system's get_save_data() under its own get_save_key() and
## writes the result atomically to user://saves/slot_<slot>.json (via a
## verified .tmp file and .bak rotation). When slot < 0, saves to active_slot.
## Returns false (and push_errors the specific reason) on any failure — a
## caller that ignores the return value has no way to know a save silently
## didn't happen.
func save_to_slot(slot: int = -1) -> bool:
	var target_slot: int = active_slot if slot < 0 else slot
	if target_slot >= 0 and target_slot < SLOT_COUNT:
		active_slot = target_slot

	var systems_payload: Dictionary = {}
	for system in _systems:
		if not implements_save_contract(system):
			continue
		var key := String(system.call(&"get_save_key"))
		if key.is_empty():
			push_error("[SaveSystem] %s.get_save_key() returned an empty key — save aborted" % system.name)
			return false
		if systems_payload.has(key):
			push_error("[SaveSystem] duplicate save key '%s' (from %s) — save aborted" % [key, system.name])
			return false
		systems_payload[key] = system.call(&"get_save_data")

	var make_dir_err := DirAccess.make_dir_recursive_absolute(SAVE_DIRECTORY)
	if make_dir_err != OK and make_dir_err != ERR_ALREADY_EXISTS:
		push_error("[SaveSystem] could not create %s: %s" % [SAVE_DIRECTORY, error_string(make_dir_err)])
		return false

	var path := slot_path(target_slot)
	var bak_path := backup_path(target_slot)
	var tmp_path := temp_path(target_slot)

	var payload := {
		"version": SAVE_FORMAT_VERSION,
		"meta": {
			"saved_unix": int(Time.get_unix_time_from_system()),
			"slot": target_slot,
		},
		"systems": systems_payload,
	}
	var serialized: String = JSON.stringify(payload)

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("[SaveSystem] could not open %s for writing: %s" % [tmp_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(serialized)
	file.flush()
	file.close()

	# Verify the freshly written .tmp before rotating or replacing live data.
	var check := _read_and_validate_file(tmp_path)
	if not bool(check.get("ok", false)):
		push_error("[SaveSystem] atomic write verification failed for %s (%s) — live save preserved" % [tmp_path, check.get("error", "unknown")])
		_remove_file_if_exists(tmp_path)
		return false

	# Rotate existing primary to .bak only if the primary itself is valid so a
	# corrupt primary never overwrites a healthy backup.
	if FileAccess.file_exists(path):
		var prev_check := _read_and_validate_file(path)
		if bool(prev_check.get("ok", false)):
			var rot_err := _replace_file(path, bak_path)
			if rot_err != OK:
				push_warning("[SaveSystem] could not rotate %s to %s (%s)" % [path, bak_path, error_string(rot_err)])
		else:
			_remove_file_if_exists(path)

	var commit_err := _replace_file(tmp_path, path)
	if commit_err != OK:
		push_error("[SaveSystem] could not commit %s to %s: %s" % [tmp_path, path, error_string(commit_err)])
		_remove_file_if_exists(tmp_path)
		return false

	_capture_slot_thumbnail(target_slot)
	saved.emit(target_slot)
	return true


## Reads user://saves/slot_<slot>.json (falling back to slot_<slot>.json.bak if
## the primary file is missing, corrupt, or has an unrecognised version) and
## hands each system its own slice via load_save_data(). When slot < 0, loads
## active_slot. Refuses the whole slot (no partial apply) if neither primary
## nor backup is valid.
func load_from_slot(slot: int = -1) -> bool:
	var target_slot: int = active_slot if slot < 0 else slot
	if target_slot >= 0 and target_slot < SLOT_COUNT:
		active_slot = target_slot

	var res := read_slot_payload(target_slot)
	if not bool(res.get("ok", false)):
		if bool(res.get("exists", false)):
			push_warning(
				"[SaveSystem] slot %d is unusable (%s) — refusing to load"
				% [target_slot, res.get("error", "unknown")]
			)
		else:
			push_error("[SaveSystem] no save file at %s" % slot_path(target_slot))
		return false

	if bool(res.get("from_backup", false)):
		push_warning(
			"[SaveSystem] slot %d primary file was missing or corrupt; recovered from %s"
			% [target_slot, backup_path(target_slot)]
		)

	var payload: Dictionary = res.get("payload", {})
	var systems_payload: Dictionary = payload.get("systems", {})
	for system in _systems:
		if not implements_save_contract(system):
			continue
		var key := String(system.call(&"get_save_key"))
		if systems_payload.has(key):
			system.call(&"load_save_data", systems_payload[key])
		elif system.has_method(&"load_missing_save_data"):
			# Opt-in only: a live slot change may predate this system entirely.
			system.call(&"load_missing_save_data")
	return true


func _on_debug_save_pressed() -> void:
	if save_to_slot():
		print("[SaveSystem] saved to slot %d" % active_slot)
		_print_payload_summary()


func _on_debug_load_pressed() -> void:
	if load_from_slot():
		print("[SaveSystem] loaded from slot %d" % active_slot)
		_print_payload_summary()


## Debug-only: re-reads each system's CURRENT get_save_data() purely to log
## what it holds, one line per system — save_to_slot()/load_from_slot()
## themselves stay silent when called from game logic, which is why this
## lives here and not inside either of them. Safe to call immediately after
## a save or load, synchronously, no frame boundary crossed: get_save_data()
## is a pure read of current state (the save contract already requires
## this), so re-invoking it here cannot change what was written, and after a
## load it reports the ACTUAL post-load state (including anything
## load_save_data() itself pruned), not the raw file contents — which is
## precisely the distinction that would have made the pruning-on-load bug
## (see incident_registry.gd's own header) visible in the log instead of
## costing a manual save-file inspection to find.
func _print_payload_summary() -> void:
	for system in _systems:
		if not implements_save_contract(system):
			continue
		var key := String(system.call(&"get_save_key"))
		var data: Dictionary = system.call(&"get_save_data")
		print("[SaveSystem]   %s: %s" % [key, _summarize_payload(data)])


## One line per top-level field: arrays/dictionaries are reported by size
## (today's systems each hold their state as exactly one — "incidents",
## "rooms" — so this is "volume", not just "it printed something"), floats
## rounded for readability, anything else printed as-is rather than guessed
## at.
func _summarize_payload(data: Dictionary) -> String:
	if data.is_empty():
		return "(empty)"
	var parts: Array[String] = []
	for key in data:
		var value: Variant = data[key]
		if value is Array:
			parts.append("%s: %d entries" % [key, (value as Array).size()])
		elif value is Dictionary:
			parts.append("%s: %d entries" % [key, (value as Dictionary).size()])
		elif value is float:
			parts.append("%s: %.3f" % [key, value])
		else:
			parts.append("%s: %s" % [key, value])
	return ", ".join(parts)


## A node opts into the save contract by implementing all three methods
## together — get_save_key() alone (or get_save_data() alone) is treated as
## not opting in, rather than guessing at a partial contract.
##
## Static and public because this file is no longer the only place that asks
## the question: PlayerPersistenceSystem asks it of the player's own
## components, which SaveSystem never sees. Stating the contract twice is how
## two definitions of it start to drift.
static func implements_save_contract(node: Node) -> bool:
	return node.has_method(&"get_save_key") \
			and node.has_method(&"get_save_data") \
			and node.has_method(&"load_save_data")


## Display numeral for UI labels ("I", "II", "III", or 1-based digits beyond SLOT_COUNT).
static func slot_label(slot: int) -> String:
	match slot:
		0:
			return "I"
		1:
			return "II"
		2:
			return "III"
		_:
			return str(slot + 1)


const THUMB_WIDTH: int = 320
const THUMB_HEIGHT: int = 180
const THUMB_JPG_QUALITY: float = 0.82


static func slot_path(slot: int) -> String:
	return SAVE_DIRECTORY + "/slot_%d.json" % slot


static func backup_path(slot: int) -> String:
	return SAVE_DIRECTORY + "/slot_%d.json.bak" % slot


static func temp_path(slot: int) -> String:
	return SAVE_DIRECTORY + "/slot_%d.json.tmp" % slot


static func thumb_path(slot: int) -> String:
	return SAVE_DIRECTORY + "/slot_%d.jpg" % slot


static func thumb_backup_path(slot: int) -> String:
	return SAVE_DIRECTORY + "/slot_%d_bak.jpg" % slot


static func thumb_temp_path(slot: int) -> String:
	return SAVE_DIRECTORY + "/slot_%d_tmp.jpg" % slot


## Loads the saved 16:9 sleep screenshot for a slot as an ImageTexture, or null
## when absent/unreadable (e.g. legacy save or headless test save).
static func load_slot_thumbnail(slot: int, prefer_backup: bool = false) -> ImageTexture:
	var candidates: Array[String] = []
	if prefer_backup:
		candidates.append(thumb_backup_path(slot))
		candidates.append(thumb_path(slot))
	else:
		candidates.append(thumb_path(slot))
		candidates.append(thumb_backup_path(slot))
	for candidate: String in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var img := Image.new()
		var err := img.load(ProjectSettings.globalize_path(candidate))
		if err == OK and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


## Extracts player-facing dossier metadata from a validated slot payload
## (day/clock, stratum, active IrisRecords holder name/credit/shut state,
## pocket coupons, incidents, and OnAir status) without booting a world.
static func summarize_slot_payload(payload: Dictionary) -> Dictionary:
	var systems: Dictionary = payload.get("systems", {}) if payload.get("systems", null) is Dictionary else {}
	var clock_dict: Dictionary = systems.get("game_clock", {}) if systems.get("game_clock", null) is Dictionary else {}
	var hours: float = float(clock_dict.get("total_game_hours", GameClockSystem.START_HOUR))
	var day: int = maxi(1, int(hours / 24.0) + 1)
	var hour_of_day: float = fposmod(hours, 24.0)
	var hh: int = int(floor(hour_of_day)) % 24
	var mm: int = int(floor((hour_of_day - floor(hour_of_day)) * 60.0)) % 60

	var stratum: String = "DOGGERLAND"
	var pc_variant: Variant = systems.get("player_components", null)
	var coupons: int = 0
	if pc_variant is Dictionary:
		var pc := pc_variant as Dictionary
		var stands: Variant = pc.get("stands", null)
		if stands is Array and (stands as Array).size() >= 2:
			var y: float = float((stands as Array)[1])
			if y >= 2500.0:
				stratum = "GLARE"
			elif y >= 1000.0:
				stratum = "MANIFOLD"
		var comps: Variant = pc.get("components", null)
		if comps is Dictionary:
			var inv: Variant = (comps as Dictionary).get("inventory", null)
			if inv is Dictionary:
				var stacks: Variant = (inv as Dictionary).get("stacks", null)
				if stacks is Array:
					var coupon_id: String = String(FareGates.COUPON)
					for entry: Variant in (stacks as Array):
						if entry is Dictionary and String((entry as Dictionary).get("id", "")) == coupon_id:
							coupons += int((entry as Dictionary).get("count", 0))

	var holder: String = IrisRecords.FARES.first_holder
	var credit: int = IrisRecords.FARES.start_credit
	var eye_shut: bool = false
	var iris_variant: Variant = systems.get("iris_records", null)
	if iris_variant is Dictionary:
		var iris := iris_variant as Dictionary
		var worn: Dictionary = iris.get("worn", {}) if iris.get("worn", null) is Dictionary else {}
		var accounts: Dictionary = iris.get("accounts", {}) if iris.get("accounts", null) is Dictionary else {}
		var player_id: String = "player" # Matches player.gd's ACTOR_ID = &"player"
		var eye_key: String = String(worn.get(player_id, player_id))
		var acct: Variant = accounts.get(eye_key, null)
		if acct is Dictionary:
			var a := acct as Dictionary
			holder = String(a.get("holder", holder))
			credit = int(a.get("credit", credit))
			eye_shut = bool(a.get("is_shut", false)) and bool(a.get("has_been_refused", false))

	var inc_dict: Dictionary = systems.get("incident_registry", {}) if systems.get("incident_registry", null) is Dictionary else {}
	var inc_arr: Array = inc_dict.get("incidents", []) if inc_dict.get("incidents", null) is Array else []
	var on_air_dict: Dictionary = systems.get("on_air", {}) if systems.get("on_air", null) is Dictionary else {}
	var notices: Array = on_air_dict.get("notices", []) if on_air_dict.get("notices", null) is Array else []

	return {
		"day": day,
		"hour": hh,
		"minute": mm,
		"stratum": stratum,
		"holder": holder,
		"credit": credit,
		"coupons": coupons,
		"incidents": inc_arr.size(),
		"on_air": not notices.is_empty(),
		"eye_shut": eye_shut,
	}


## Reads and validates a slot without needing a running world. Tries primary
## slot_<n>.json first, then slot_<n>.json.bak on failure. Returns:
##   {ok: bool, exists: bool, payload: Dictionary, from_backup: bool,
##    primary_corrupt: bool, error: String}
static func read_slot_payload(slot: int) -> Dictionary:
	var primary := _read_and_validate_file(slot_path(slot))
	if bool(primary.get("ok", false)):
		return {
			"ok": true,
			"exists": true,
			"payload": primary.get("payload", {}),
			"from_backup": false,
			"primary_corrupt": false,
			"error": "",
		}
	var backup := _read_and_validate_file(backup_path(slot))
	if bool(backup.get("ok", false)):
		return {
			"ok": true,
			"exists": true,
			"payload": backup.get("payload", {}),
			"from_backup": true,
			"primary_corrupt": bool(primary.get("exists", false)),
			"error": "",
		}
	var any_exists: bool = bool(primary.get("exists", false)) or bool(backup.get("exists", false))
	var err_msg: String = String(primary.get("error", "")) if bool(primary.get("exists", false)) else String(backup.get("error", "missing"))
	return {
		"ok": false,
		"exists": any_exists,
		"payload": {},
		"from_backup": false,
		"primary_corrupt": any_exists,
		"error": err_msg,
	}


static func has_slot(slot: int) -> bool:
	return bool(read_slot_payload(slot).get("ok", false))


static func has_any_save() -> bool:
	for i: int in range(SLOT_COUNT):
		if has_slot(i):
			return true
	return false


## Returns the player-facing slot (0..SLOT_COUNT - 1) written most recently,
## falling back to file modification time for legacy v1 saves without "meta",
## or 0 when all slots are empty.
static func get_most_recent_slot() -> int:
	var best_slot: int = 0
	var best_ts: int = -1
	for i: int in range(SLOT_COUNT):
		var res := read_slot_payload(i)
		if not bool(res.get("ok", false)):
			continue
		var payload: Dictionary = res.get("payload", {})
		var meta: Dictionary = payload.get("meta", {}) if payload.get("meta", null) is Dictionary else {}
		var ts: int = int(meta.get("saved_unix", 0))
		if ts <= 0:
			var src_path: String = backup_path(i) if bool(res.get("from_backup", false)) else slot_path(i)
			ts = int(FileAccess.get_modified_time(src_path))
		if ts > best_ts:
			best_ts = ts
			best_slot = i
	return best_slot


## Removes primary, backup, stray temp files, and thumbnails for the given slot.
static func delete_slot(slot: int) -> bool:
	_remove_file_if_exists(slot_path(slot))
	_remove_file_if_exists(backup_path(slot))
	_remove_file_if_exists(temp_path(slot))
	_remove_file_if_exists(thumb_path(slot))
	_remove_file_if_exists(thumb_backup_path(slot))
	_remove_file_if_exists(thumb_temp_path(slot))
	return not FileAccess.file_exists(slot_path(slot)) \
			and not FileAccess.file_exists(backup_path(slot)) \
			and not FileAccess.file_exists(temp_path(slot))


func _capture_slot_thumbnail(target_slot: int) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	if img.get_width() != THUMB_WIDTH or img.get_height() != THUMB_HEIGHT:
		img.resize(THUMB_WIDTH, THUMB_HEIGHT, Image.INTERPOLATE_BILINEAR)
	var tmp_jpg := thumb_temp_path(target_slot)
	var save_err := img.save_jpg(ProjectSettings.globalize_path(tmp_jpg), THUMB_JPG_QUALITY)
	if save_err != OK:
		_remove_file_if_exists(tmp_jpg)
		return
	var live_jpg := thumb_path(target_slot)
	if FileAccess.file_exists(live_jpg):
		_replace_file(live_jpg, thumb_backup_path(target_slot))
	_replace_file(tmp_jpg, live_jpg)


static func _read_and_validate_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "exists": false, "payload": {}, "error": "missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {
			"ok": false,
			"exists": true,
			"payload": {},
			"error": "unreadable (%s)" % error_string(FileAccess.get_open_error()),
		}
	var raw_text := file.get_as_text()
	file.close()
	if raw_text.is_empty():
		return {"ok": false, "exists": true, "payload": {}, "error": "empty file"}

	var json := JSON.new()
	var parse_err := json.parse(raw_text)
	if parse_err != OK or not (json.data is Dictionary):
		return {"ok": false, "exists": true, "payload": {}, "error": "invalid JSON object"}
	var payload: Dictionary = json.data

	var version := int(payload.get("version", -1))
	if version != SAVE_FORMAT_VERSION:
		return {
			"ok": false,
			"exists": true,
			"payload": {},
			"error": "version %d, expected %d" % [version, SAVE_FORMAT_VERSION],
		}
	if not (payload.get("systems", null) is Dictionary):
		return {"ok": false, "exists": true, "payload": {}, "error": "missing systems dictionary"}

	return {"ok": true, "exists": true, "payload": payload, "error": ""}


static func _remove_file_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _replace_file(src_path: String, dst_path: String) -> Error:
	var abs_src := ProjectSettings.globalize_path(src_path)
	var abs_dst := ProjectSettings.globalize_path(dst_path)
	# Remove destination first so rename succeeds on Windows as well as POSIX.
	if FileAccess.file_exists(dst_path):
		var rm_err := DirAccess.remove_absolute(abs_dst)
		if rm_err != OK:
			return rm_err
	return DirAccess.rename_absolute(abs_src, abs_dst)
