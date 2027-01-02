# =============================================================================
# StreamingSystems.gd — Autoload (singleton)
#
# Конвейер стриминга мира. Единственный владелец стримимого контента:
# всё инстанцирует в StreamContainer, world.gd о ячейках не знает.
#
# ЧТО ОН ТЕПЕРЬ ДЕЛАЕТ (переезд на остров, 2026-08-25). Раньше он делал
# управляемым мир на 9,6 км — радиусы были 1000/1200 именно поэтому. Остров
# в 3,5 км в поперечнике целиком помещается в памяти, и смысл конвейера
# сменился: он управляет ПОДМЕНОЙ ПУСТЫШКИ НА ЖИВОЙ КОНТЕНТ, а не размером
# мира. Отсюда и радиусы 400/500: они выбраны от числа башен, которые должны
# быть живыми вокруг игрока, а не от того, сколько мира влезает.
#
# ДВА КОЛЬЦА:
#   Ring 0 (силуэты) — создаются один раз в initialize() и живут до reset():
#     силуэт на квартал, своя сцена.
#   Ring 1 (контент) — ячейки конвейера (кварталы), грузятся и выгружаются
#     по XZ-радиусу от игрока.
#
# ПЛИТ ЗЕМЛИ БОЛЬШЕ НЕТ (переезд на остров, 2026-08-25). Сетка 3×3 плит по
# 2200 м держала пол города и была вторым типом ячейки со своей кольцевой
# метрикой. Земля теперь одна — рельеф острова, статический меш с
# HeightMapShape3D в world.tscn, который никто не стримит. Остался один тип
# ячейки и одна метрика.
#
# ЖИЗНЕННЫЙ ЦИКЛ ЯЧЕЙКИ:
#   UNLOADED ─(вошла в зону загрузки своей метрики)→ QUEUED
#   QUEUED   ─(взята конвейером, load_threaded_request)→ LOADING
#   LOADING  ─(THREAD_LOAD_LOADED)→ READY
#   READY    ─(кадровый бюджет инстансов)→ ACTIVE
#   ACTIVE   ─(вышла за зону выгрузки)→ UNLOADED (queue_free контента)
#   Откат: QUEUED/READY при выходе за зону выгрузки возвращаются в UNLOADED
#   без инстанцирования (кэш threaded-загрузки остаётся тёплым).
#
# ПРАВИЛА:
#   • Одна метрика дистанции: радиусная в XZ
#     (BLOCK_STREAM_RADIUS / BLOCK_UNLOAD_RADIUS). Кварталы — сквозные колонны
#     на всю высоту, вертикальный фильтр для них бессмыслен.
#   • Пока контент ячейки ACTIVE — корень её силуэта скрыт (visible=false).
#     Видимость в Godot НЕ отключает физику: коллизия силуэта живёт всегда.
#   • Скан — не чаще, чем раз в STREAM_CHECK_DISTANCE пройденного пути;
#     прокачка загрузок/инстансов (_pump) — каждый кадр.
#
# СТРАТ-СЛОЁВ БОЛЬШЕ НЕТ (переезд на остров, 2026-08-25). Квартал приходит
# из своей контент-сцены целиком; контракта имён "Layer" + страта, его
# InstancePlaceholder-конвейера и посегментного гашения силуэта не существует.
# Вертикальная детализация на острове задаётся рельефом, а не тремя полосами.
# =============================================================================

extends Node

# ── Настройки конвейера ───────────────────────────────────────────────────────

## true — все ячейки грузятся при initialize() без учёта радиуса.
## Отладочный режим; для демо стриминга ДОЛЖЕН быть false.
const DEBUG_LOAD_ALL := false

## Консольная трассировка переходов ячеек и слоёв — для сверки прогонов
## демо. Шумно; выключить после стабилизации стриминга.
const DEBUG_LOG_TRANSITIONS := true

## Радиусная метрика в XZ, метры. Остров ~3,5 км в поперечнике, шаг
## застройки ~100 м в кальдере — 400 м это порядка 25 активных башен вокруг
## игрока. Подбирается глазом: если пустышка подменяется контентом прямо в
## лицо — радиус мал.
const BLOCK_STREAM_RADIUS := 400.0
const BLOCK_UNLOAD_RADIUS := 500.0   # > STREAM: гистерезис границы 25 %

const STREAM_CHECK_DISTANCE := 50.0

## Максимум одновременных фоновых load_threaded_request.
const MAX_CONCURRENT_LOADS := 4

## Максимум instantiate()+add_child за кадр (ячейки и слои суммарно).
## Фоновая загрузка кадр не грузит — дорого именно инстанцирование.
const INSTANTIATION_BUDGET_PER_FRAME := 1

## Temporary debug instrumentation for tracking down streaming-related
## "ripple between blocks at max hover speed" — remove once diagnosed.
const DEBUG_QUEUE_PRINTS: bool = false


# ── Типы ──────────────────────────────────────────────────────────────────────

enum CellState { UNLOADED, QUEUED, LOADING, READY, ACTIVE }


## Одна ячейка конвейера (Ring 1) + ссылка на её силуэт (Ring 0).
class StreamCell:
	var id:              String
	var position:        Vector3      # мировая позиция (низ/пол ячейки)
	var content_path:    String
	var silhouette_path: String
	var state:           CellState = CellState.UNLOADED
	var queued_at:       int = 0     # Time.get_ticks_msec() when enqueued — debug latency tracking
	var failed:          bool = false # битый путь/ресурс — исключена навсегда
	var silhouette_node: Node3D = null
	var content_node:    Node3D = null


# ── Состояние ─────────────────────────────────────────────────────────────────

var _cores: OccluderInstance3D
var _previous_culling: bool
var _world_data:          WorldData
var _cells:               Dictionary = {}   # id: String -> StreamCell
var _queue:               Array[StreamCell] = []

## Кэш загруженных сцен: path -> PackedScene. Обязателен: ячейки ДЕЛЯТ
## контент-сцены (тайлы-шахматка), а load_threaded_get() потребляет задачу —
## без кэша вторая ячейка с тем же путём получила бы INVALID_RESOURCE.
## Бонус: повторный вход в радиус инстанцируется без фоновой загрузки.
## Bounded LRU cap for warm entries: paths referenced by any non-UNLOADED cell
## (QUEUED/LOADING/READY/ACTIVE) are pinned and never evicted.
const MAX_PACKED_CACHE_SIZE: int = 48
var _packed_cache:        Dictionary = {}
var _packed_cache_used:   Dictionary = {}
var _packed_cache_seq:    int = 0
var _loads_in_flight:     int = 0
var _last_check_position: Vector3 = Vector3(INF, INF, INF)
var _stream_container:    Node3D = null
var _player:              Node3D = null
var _initialized:         bool = false


# ── Сигналы ───────────────────────────────────────────────────────────────────

signal initialized(cell_count: int)
signal cell_state_changed(cell_id: String,
		old_state: CellState, new_state: CellState)


# ── Точки входа ───────────────────────────────────────────────────────────────

func _ready() -> void:
	print("[StreamingSystems] 🌐 Ready, waiting for initialization...")
	if DEBUG_LOG_TRANSITIONS:
		cell_state_changed.connect(_log_cell_transition)


## The game is being closed: an autoload leaves the tree for no other reason, whichever way one quits.
## Godot 4.8 never ends if a low-priority task still waits in the WorkerThreadPool at that moment, and the
## renderer compiles its pipelines in such tasks (godotengine/godot#126038). The picture freezes and the
## process has to be killed. They are begun in the order they came, so once a last one is through none of
## them waits any more.
## To be taken out when the engine has mended it.
func _exit_tree() -> void:
	_finish_pending_loads()
	var began := Time.get_ticks_msec()
	WorkerThreadPool.wait_for_task_completion(
			WorkerThreadPool.add_task(func() -> void: pass, false, "Nothing waits behind this"))
	print_verbose("[StreamingSystems] background work was done %d ms after the end"
			% (Time.get_ticks_msec() - began))


func _log_cell_transition(cell_id: String,
		old_state: CellState, new_state: CellState) -> void:
	print("[Stream %8.2f] %-14s %s -> %s" % [Time.get_ticks_msec() * 0.001,
			cell_id, CellState.keys()[old_state], CellState.keys()[new_state]])


func initialize(container: Node3D, player: Node3D) -> void:
	if player == null:
		push_error("[StreamingSystems] initialize() requires a player node")
		return

	_stream_container = container
	_player           = player

	if not _load_world_data(WorldSystems.world_data_path):
		push_error("[StreamingSystems] Failed to load world data")
		return

	_build_cells()
	_spawn_ring0()

	_initialized = true
	initialized.emit(_cells.size())
	print("[StreamingSystems] Cells: %d blocks" % _cells.size())

	if DEBUG_LOAD_ALL:
		push_warning("[StreamingSystems] DEBUG_LOAD_ALL is ON — no streaming")
		for cell: StreamCell in _cells.values():
			_activate_immediately(cell)


func _process(_delta: float) -> void:
	if not _initialized or not is_instance_valid(_player):
		return

	# Якорь стриминга: пешком — игрок; в ховере — сам ховер (капсула игрока
	# на борту выключена и неподвижна, следить за ней бессмысленно).
	var anchor: Node3D = _player
	if is_instance_valid(PlayerState.current_hover):
		anchor = PlayerState.current_hover
	var player_pos: Vector3 = anchor.global_position

	if DEBUG_LOAD_ALL:
		return

	# Скан радиусов — дросселирован по пройденному пути.
	if player_pos.distance_to(_last_check_position) >= STREAM_CHECK_DISTANCE:
		_last_check_position = player_pos
		_scan(player_pos)

	# Прокачка конвейера — каждый кадр (фоновые загрузки идут и когда
	# игрок стоит на месте).
	_pump(player_pos)


## How many blocks round the player do not stand yet, below zero before it has looked for the first time.
func get_waiting() -> int:
	if not _initialized or not _last_check_position.is_finite():
		return -1
	return _cells.values().filter(func(cell: StreamCell) -> bool:
			return cell.state in [CellState.QUEUED, CellState.LOADING, CellState.READY]).size()


func force_update() -> void:
	if _initialized and is_instance_valid(_player):
		_last_check_position = Vector3(INF, INF, INF)


## The player may disappear between a request and the next streaming tick.
## Pair each outstanding request with get, even for shared paths. Only wait
## at teardown, and never instantiate the returned block in a closing world.
func _finish_pending_loads() -> void:
	if _loads_in_flight == 0:
		return
	for cell: StreamCell in _cells.values():
		if cell.state == CellState.LOADING and ResourceLoader.load_threaded_get_status(
				cell.content_path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(cell.content_path)
	_loads_in_flight = 0


func reset() -> void:
	_finish_pending_loads()
	if is_instance_valid(_cores):
		_cores.queue_free()
	if _initialized:
		get_viewport().use_occlusion_culling = _previous_culling
	for cell: StreamCell in _cells.values():
		_unload_content(cell)
		if is_instance_valid(cell.silhouette_node):
			cell.silhouette_node.queue_free()

	_cells.clear()
	_queue.clear()
	_packed_cache.clear()
	_packed_cache_used.clear()
	_packed_cache_seq    = 0
	_loads_in_flight     = 0
	_world_data          = null
	_player              = null
	_stream_container    = null
	_initialized         = false
	_last_check_position = Vector3(INF, INF, INF)
	print("[StreamingSystems] Reset")


func get_packed_cache_size() -> int:
	return _packed_cache.size()


## Снимок состояния для дебаг-панели. Только чтение.
func get_cells_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for cell: StreamCell in _cells.values():
		result.append({
			"id":     cell.id,
			"state":  cell.state,
		})
	return result


# ── Данные и построение ячеек ─────────────────────────────────────────────────

func _load_world_data(path: String) -> bool:
	if not ResourceLoader.exists(path):
		push_error("[StreamingSystems] World data not found: " + path)
		return false

	_world_data = load(path) as WorldData
	if _world_data == null:
		push_error("[StreamingSystems] WorldData cast failed")
		return false

	print("[StreamingSystems] Data: %d blocks" % _world_data.blocks.size())
	return true


func _build_cells() -> void:
	for bd: BlockData in _world_data.blocks:
		var cell := StreamCell.new()
		cell.id              = bd.id
		cell.position        = bd.position
		cell.content_path    = bd.content_scene_path
		cell.silhouette_path = bd.silhouette_scene_path
		_register_cell(cell)


func _register_cell(cell: StreamCell) -> void:
	if _cells.has(cell.id):
		push_warning("[StreamingSystems] Duplicate cell id: " + cell.id)
		return
	if not ResourceLoader.exists(cell.content_path):
		push_warning("[StreamingSystems] Content scene not found for %s: %s"
				% [cell.id, cell.content_path])
		cell.failed = true
	_cells[cell.id] = cell


## Ring 0: силуэты создаются синхронно один раз и живут до reset().
func _spawn_ring0() -> void:
	var shells := preload("res://world/city_lights/tower_shell.gd").new()
	for cell: StreamCell in _cells.values():
		var packed := _load_silhouette(cell)
		if packed == null:
			continue
		var sil := packed.instantiate() as Node3D
		sil.name = cell.id + "_silhouette"
		shells.fit(sil, cell.id, cell.position.y)
		_stream_container.add_child(sil)
		sil.global_position  = cell.position
		# Just added, then moved: without this the silhouette spends its first
		# frame interpolating in from the origin (physics interpolation is on
		# project-wide). Same reason on the content path in _add_content().
		sil.reset_physics_interpolation()
		cell.silhouette_node = sil
	_previous_culling = get_viewport().use_occlusion_culling
	_cores = shells.make_occluder(_stream_container)
	if _cores != null:
		get_viewport().use_occlusion_culling = true


## Силуэт берётся из пути, уже лежащего в ячейке. До снятия плит земли
## кварталы искали свой силуэт линейным проходом по _world_data.blocks, потому
## что путь не копировался в ячейку — плиты его копировали, кварталы нет.
func _load_silhouette(cell: StreamCell) -> PackedScene:
	if cell.silhouette_path.is_empty():
		push_warning("[StreamingSystems] %s has no silhouette" % cell.id)
		return null
	var packed := load(cell.silhouette_path) as PackedScene
	if packed == null:
		push_error("[StreamingSystems] Silhouette not found: " + cell.silhouette_path)
	return packed


# ── Скан (по метрике типа ячейки) ─────────────────────────────────────────────

func _scan(player_pos: Vector3) -> void:
	var newly_queued := 0
	var unloaded_any := false
	for cell: StreamCell in _cells.values():
		if cell.failed:
			continue
		if _is_in_load_range(cell, player_pos):
			if cell.state == CellState.UNLOADED:
				cell.queued_at = Time.get_ticks_msec()
				_queue.append(cell)
				_set_state(cell, CellState.QUEUED)
				newly_queued += 1
		elif _is_out_of_range(cell, player_pos):
			match cell.state:
				CellState.QUEUED:
					_queue.erase(cell)
					_set_state(cell, CellState.UNLOADED)
				CellState.ACTIVE:
					_unload_content(cell)
					unloaded_any = true

	if unloaded_any:
		_evict_packed_cache_if_needed()

	# Ближайшее — в голову очереди.
	_queue.sort_custom(func(a: StreamCell, b: StreamCell) -> bool:
		return _dist_xz(player_pos, a.position) < _dist_xz(player_pos, b.position))

	if DEBUG_QUEUE_PRINTS and newly_queued > 0:
		print("[StreamingSystems][DEBUG] scan queued=%d queue_size=%d loads_in_flight=%d anchor_speed=%.2f"
				% [newly_queued, _queue.size(), _loads_in_flight, _get_anchor_speed()])


func _is_in_load_range(cell: StreamCell, player_pos: Vector3) -> bool:
	return _dist_xz(player_pos, cell.position) <= BLOCK_STREAM_RADIUS


## Между load- и unload-порогом — зона гистерезиса: уже загруженное живёт,
## ещё не загруженное не стартует.
func _is_out_of_range(cell: StreamCell, player_pos: Vector3) -> bool:
	return _dist_xz(player_pos, cell.position) > BLOCK_UNLOAD_RADIUS


# ── Прокачка конвейера (каждый кадр) ─────────────────────────────────────────

func _pump(player_pos: Vector3) -> void:
	if DEBUG_QUEUE_PRINTS and not _queue.is_empty() and _loads_in_flight >= MAX_CONCURRENT_LOADS:
		print("[StreamingSystems][DEBUG] SATURATED queue_size=%d" % _queue.size())

	# 1. Старт фоновых загрузок из очереди (кэш-хит идёт сразу в READY).
	while not _queue.is_empty() and _loads_in_flight < MAX_CONCURRENT_LOADS:
		var cell: StreamCell = _queue.pop_front()
		if _packed_cache.has(cell.content_path):
			_touch_packed_cache(cell.content_path)
			_set_state(cell, CellState.READY)
			continue
		ResourceLoader.load_threaded_request(cell.content_path)
		_loads_in_flight += 1
		_set_state(cell, CellState.LOADING)

	var budget := INSTANTIATION_BUDGET_PER_FRAME

	# 2. Опрос фоновых загрузок + инстанцирование готовых.
	for cell: StreamCell in _cells.values():
		match cell.state:
			CellState.LOADING:
				match ResourceLoader.load_threaded_get_status(cell.content_path):
					ResourceLoader.THREAD_LOAD_LOADED:
						_loads_in_flight -= 1
						_packed_cache[cell.content_path] = \
								ResourceLoader.load_threaded_get(cell.content_path)
						_touch_packed_cache(cell.content_path)
						_set_state(cell, CellState.READY)
						_evict_packed_cache_if_needed()
					ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
						# Задачу уже потребила другая ячейка с тем же путём.
						_loads_in_flight -= 1
						if _packed_cache.has(cell.content_path):
							_touch_packed_cache(cell.content_path)
							_set_state(cell, CellState.READY)
						else:
							cell.failed = true
							push_warning("[StreamingSystems] Load failed: "
									+ cell.content_path)
							_set_state(cell, CellState.UNLOADED)
					ResourceLoader.THREAD_LOAD_FAILED:
						_loads_in_flight -= 1
						cell.failed = true
						push_warning("[StreamingSystems] Load failed: "
								+ cell.content_path)
						_set_state(cell, CellState.UNLOADED)
			CellState.READY:
				if _is_out_of_range(cell, player_pos):
					# Игрок уже ушёл — не инстанцируем (кэш остался тёплым).
					_set_state(cell, CellState.UNLOADED)
					_evict_packed_cache_if_needed()
				elif budget > 0:
					budget -= 1
					_activate(cell)


func _activate(cell: StreamCell) -> void:
	var packed: PackedScene = _packed_cache.get(cell.content_path)
	if packed == null:
		cell.failed = true
		push_warning("[StreamingSystems] Packed cache miss: " + cell.content_path)
		_set_state(cell, CellState.UNLOADED)
		return
	_touch_packed_cache(cell.content_path)
	_add_content(cell, packed)


## Путь DEBUG_LOAD_ALL: синхронная загрузка в обход конвейера.
func _activate_immediately(cell: StreamCell) -> void:
	if cell.failed:
		return
	var packed := load(cell.content_path) as PackedScene
	if packed != null:
		_add_content(cell, packed)


func _add_content(cell: StreamCell, packed: PackedScene) -> void:
	var instance := packed.instantiate() as Node3D
	instance.name = cell.id
	# Both sides of this streaming boundary carry exactly the same outline.
	# Only share geometry, so the diagnostic materials stay independent.
	if instance.get_meta(&"gbx_kind", "") == "content" and is_instance_valid(cell.silhouette_node):
		var shell := cell.silhouette_node.get_node_or_null("Mesh") as MeshInstance3D
		var front := instance.get_node_or_null("Shared/Mesh") as MeshInstance3D
		if shell != null and front != null and shell.has_meta(&"fitted_skin"):
			front.mesh = shell.mesh
	_stream_container.add_child(instance)
	instance.global_position = cell.position
	instance.reset_physics_interpolation()   # see _spawn_ring0() for why
	cell.content_node = instance

	# Силуэт гасится для плит И кварталов одинаково. До переезда на остров
	# квартал вместо этого гасил силуэт посегментно, по одному сегменту на
	# материализованный страт-слой; слоёв больше нет, гасить нечего — контент
	# приходит целиком, значит и силуэт уходит целиком.
	if is_instance_valid(cell.silhouette_node):
		cell.silhouette_node.visible = false   # физика силуэта продолжает жить

	_set_state(cell, CellState.ACTIVE)

	if DEBUG_QUEUE_PRINTS and cell.queued_at > 0:
		print("[StreamingSystems][DEBUG] activated %-14s latency=%dms queue_size=%d"
				% [cell.id, Time.get_ticks_msec() - cell.queued_at, _queue.size()])


func _unload_content(cell: StreamCell) -> void:
	if is_instance_valid(cell.content_node):
		cell.content_node.queue_free()
	cell.content_node = null

	if is_instance_valid(cell.silhouette_node):
		cell.silhouette_node.visible = true

	if _packed_cache.has(cell.content_path):
		_touch_packed_cache(cell.content_path)

	if cell.state != CellState.UNLOADED:
		_set_state(cell, CellState.UNLOADED)


func _touch_packed_cache(path: String) -> void:
	_packed_cache_seq += 1
	_packed_cache_used[path] = _packed_cache_seq


## Evicts least-recently-used warm PackedScene entries above MAX_PACKED_CACHE_SIZE.
## Any path referenced by a QUEUED, LOADING, READY, or ACTIVE cell is pinned and
## skipped so shared-path threaded loads can never lose their cached scene.
func _evict_packed_cache_if_needed() -> void:
	if _packed_cache.size() <= MAX_PACKED_CACHE_SIZE:
		return

	var pinned: Dictionary = {}
	for cell: StreamCell in _cells.values():
		if cell.state != CellState.UNLOADED:
			pinned[cell.content_path] = true

	var candidates: Array[String] = []
	for path_key: Variant in _packed_cache.keys():
		var path: String = String(path_key)
		if not pinned.has(path):
			candidates.append(path)

	if candidates.is_empty():
		return

	candidates.sort_custom(func(a: String, b: String) -> bool:
		return int(_packed_cache_used.get(a, 0)) < int(_packed_cache_used.get(b, 0)))

	var to_drop: int = _packed_cache.size() - MAX_PACKED_CACHE_SIZE
	for i: int in range(mini(to_drop, candidates.size())):
		var victim: String = candidates[i]
		_packed_cache.erase(victim)
		_packed_cache_used.erase(victim)


# ── Утилиты ───────────────────────────────────────────────────────────────────

func _set_state(cell: StreamCell, new_state: CellState) -> void:
	var old := cell.state
	cell.state = new_state
	cell_state_changed.emit(cell.id, old, new_state)


func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


## Debug-only: current speed of the streaming anchor (player or hover, same
## resolution as _process()). Returns 0.0 if the anchor exposes no velocity.
func _get_anchor_speed() -> float:
	var anchor: Node3D = _player
	if is_instance_valid(PlayerState.current_hover):
		anchor = PlayerState.current_hover
	if anchor is CharacterBody3D:
		return (anchor as CharacterBody3D).velocity.length()
	return 0.0
