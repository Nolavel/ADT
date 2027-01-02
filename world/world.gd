# =============================================================================
# World.gd
#
# СТРУКТУРА ДЕРЕВА (world.tscn):
#   World (Node3D)  ← этот скрипт
#   └── StreamContainer  (Node3D)  ← весь стримимый контент от StreamingSystems
#                                    (силуэты и контент плит земли и кварталов)
#
# =============================================================================
#
# МЕХАНИЗМ ИНИЦИАЛИЗАЦИИ — читай перед тем как добавлять что-то новое.
#
# Три РАЗНЫЕ категории вещей, которые world.gd поднимает при старте — они
# намеренно НЕ объединены в одну абстракцию, потому что у них разная
# природа (как создаются) и разный родитель в дереве сцены:
#
#   1) WORLD_SYSTEM_SCRIPTS — Node-классы (TPSMovementSystem, MenuSystem,
#      ...), создаются через .new(), родитель — World (self). Обычно без
#      визуального представления, чистая логика/оркестрация.
#
#   2) WORLD_3D_ENTITY_SCENES — самостоятельные 3D-сцены (.tscn),
#      создаются через load()+instantiate(), родитель — stream_container
#      (3D-пространство). Пример: HUDComponent (декаль кандидата
#      взаимодействия — это Node3D, не screen-UI!). Сюда же в будущем —
#      NPC/агенты, "голый" 3D-инвентарь без иконок и т.п.
#
#   3) WORLD_UI_SCENES — screen-space UI сцены (.tscn с Control в корне),
#      создаются через load()+instantiate(), родитель — отдельный общий
#      CanvasLayer (не stream_container, не World).
#
# Все три категории поддерживают один и тот же необязательный интерфейс:
# если у ноды/сцены есть метод on_world_ready(context: WorldContext),
# он будет вызван один раз после того как player/camera заспавнены и все
# WORLD_SYSTEM_SCRIPTS уже созданы (см. world_context.gd — там же
# context.get_system(SomeClass), если сцене нужна конкретная система,
# а не только player/camera/stream_container).
#
# Добавление нового элемента в любую из трёх категорий = ОДНА строка в
# соответствующем списке ниже + (опционально) один метод on_world_ready()
# в самом скрипте/сцене. _init_world() НЕ растёт с каждым новым элементом
# — весь код ниже это фиксированные циклы.
#
# ВАЖНО — что все три категории НЕ делают: они не про КОНТЕНТ мира (плиты
# земли, кварталы, их силуэты и страт-слои). Контентом занимается
# StreamingSystems (autoload, core/world/streaming_systems.gd) — конвейер
# стриминга, полностью независимый от этого механизма. Всё, что описано
# здесь — исключительно про жизненный цикл ИГРОВЫХ СИСТЕМ и связанных с
# игроком сцен (инпут/движение/меню/HUD/UI), а не про то, какие ячейки
# сейчас заспавнены в StreamContainer.
# =============================================================================

extends Node3D

## 1) Node-системы — .new(), родитель = World (self).
var WORLD_SYSTEM_SCRIPTS: Array[GDScript] = [
	GameClockSystem,             # ← время: единственный источник истины
	EnvironmentLightingSystem,   # ← свет/небо/туман: подписчик часов
	WeatherSystem,               # ← altitude-driven weather: cold snow below, draughts in Manifold, warm clear Glare above
	TPSMovementSystem,
	MenuSystem,
	WorldBorderDebugSystem,
	WorldBorderGuardSystem,
	IncidentRegistry,            # ← what the city has on record; actors report, don't remember
	ActorMemoryRegistry,         # ← what one actor personally remembers; NOT the city's record, different lifetime
	Respite,                     # ← not everything at once: what befalls him by chance asks here first
	Yesterday,                   # ← what he has done where, for as long as the street there has something of it; before the crowd that asks it
	LooseThings,                 # ← what lies about and can be picked up, so that it lies there tomorrow as well
	OnAir,                       # ← whom the city shows, and what it pays for him; people decide the rest
	IrisRecords,                 # ← what the city holds an eye to be good for: credit, debts
	Pattern,                     # ← how he goes about it: what neither another face nor another name changes
	EyeLog,                      # ← where and when an eye was read, and whose name that gives away
	LodgingSystem,                # ← durable per-room record; survives block unloading like IncidentRegistry
	WorldNavigationSystem,       # ← navmesh chunks around the player; what NPCs walk by
	PlayerPersistenceSystem,     # ← the route the player's own components take into a save; SaveSystem never walks the scene tree
	SaveSystem,                  # ← walks the systems above and moves dictionaries to/from disk; last on purpose
	ComicEffectSystem,           # ← floating reaction words; pure visual, resolved by group like IncidentRegistry
	ShotEffectSystem,            # ← muzzle flash + tracer; same group-lookup scheme, same "decoration over an event that already happened"
	IrisScanEffectSystem,        # ← 1.0 s optical eye-scanner beam from IrisAccess lenses to PersonRig EyeAnchor (player + NPCs)
	WaySystem,                   # ← paths, decks over the ice, docks; cuts the ground, so it stands before everyone who asks how high that is
	IslandStreets,               # ← the streets of the island as one sees them: houses, their lights, the air between them
	LowerDoggerland,             # ← the poorest quarter, on the slope by the first station: houses, lifts to their roofs
	ShaftSystem,                 # ← the lifts between the strata, and the deck at Maruyama
	TubeSystem,                  # ← what sucks people in and carries them along a stratum
	HoverMetroSystem,            # ← 3 levitating public transit HoverMetro lines (Ice Ring, Axis Express, Manifold Ring)
	AirTraffic,                  # ← flying buses B1 and B2 and everybody else between the towers
	ArteryTraffic,               # ← two thousand hovers from tower to tower through all three strata, by timetable
	CrowdSystem,                 # ← passers-by and passengers: pictures far off, bodies from a pool near the player
	Rooms,                       # ← a room behind every door of the city, one at a time; after the crowd, some of whom live there
	Tips,                        # ← who tells him of a door and what there is behind it; after the rooms they are about
	FirstEvening,                # ← what he sees at the first stall he comes to, once in a game; after the crowd and the rooms it takes place in
	Gusts,                       # ← who comes over the street too low, and what the wind behind them takes; after the crowd it takes it from
	Precinct,                    # ← where one comes to who fell asleep in the Glare; after the crowd, two of whom stand there
	CityTrafficAndPatrolSystem,  # ← stratified BRPD air patrols
	RoofBeacons,                 # ← a light on every tower by night, one MultiMesh
	ShopCounters,                # ← which shop fronts of the Manifold sell something; before the signs that name them
	Lenders,                     # ← what becomes of him who is late with a loan: advertisements out of his own Votive
	NeonSigns,                   # ← what the walls of the Manifold say, and to whom; four MultiMeshes
	RoofSmoke,                   # ← what the towers below the smog burn, one MultiMesh
	BreathSystem,                # ← in the cold one sees everybody breathe, one MultiMesh
	Watchers,                    # ← where the city has eyes of its own; after everything they hang on
	BrpdRadio,                   # ← what the police know, on the air as it happens
	SoundscapeSystem,            # ← what all of the above sounds like from here; after them, it asks them
]

## 2) Самостоятельные 3D-сцены — instantiate(), родитель = stream_container.
var WORLD_3D_ENTITY_SCENES: Array[PackedScene] = [
	preload("res://vfx/hud_component/hud_component.tscn"),
	## Moved out of WORLD_UI_SCENES on 2026-09-02: the F prompt is a sign
	## standing next to the object now, not a label pinned to the glass — a
	## Control drawing into a SubViewport carried by a billboard. See
	## ui/widgets/hold_prompt/hold_prompt.gd.
	preload("res://ui/widgets/hold_prompt/hold_prompt.tscn"),
	preload("res://world/strata_fog/strata_fog_decks.tscn"),
]

## 3) Screen-space UI сцены — instantiate(), родитель = общий CanvasLayer.
var WORLD_UI_SCENES: Array[PackedScene] = [
	## FIRST on purpose. Canvas children are added in array order, so this draws
	## before every widget below it — its SCREEN_TEXTURE holds the 3D world and
	## nothing else, and the HUD stays crisp on top of the grain.
	preload("res://vfx/grain_effect/grain_effect.tscn"),
	preload("res://ui/hud/damage_vignette/damage_vignette.tscn"),
	#preload("res://ui/debug/stream_debug_panel.tscn"),
	preload("res://ui/debug/perception_debug_panel.tscn"),
	preload("res://ui/hud/aim_reticle/aim_reticle.tscn"),
	preload("res://ui/hud/player_hud/player_hud.tscn"),
	preload("res://ui/inventory/inventory_sheet.tscn"),
	preload("res://ui/quick_wheel/quick_wheel.tscn"),
	preload("res://ui/strata_map/strata_map_atlas.tscn"),
	preload("res://ui/hud/subtitles/subtitles.tscn"),
	preload("res://ui/hud/event_feed/event_feed.tscn"),
	preload("res://ui/hud/autosave_seal/autosave_seal.tscn"),
	preload("res://ui/death_screen/death_screen.tscn"),
]

const UI_CANVAS_LAYER_INDEX: int = 40

## Player lift above the spawn point. Convention: spawn_point in data is a
## point ON THE FLOOR — on the island that is the terrain height under it, not
## y = 0 as it was on the flat city; this clearance keeps the capsule from
## intersecting floor collision on the first physics tick. Player origin
## sits at the feet, so this clearance is literally the fall height at
## spawn, with no correction needed.
const SPAWN_CLEARANCE: float = 1.0

@onready var stream_container: Node3D = $StreamContainer

var _systems: Array[Node] = []


func _ready() -> void:
	if Arrival.is_wanted(get_tree()):
		add_child(Arrival.new())
		## It has to be on the screen before the systems take the main thread for themselves.
		await get_tree().process_frame
	await get_tree().process_frame
	_init_world()


func _init_world() -> void:
	# --- 1. Node-системы ---
	for system_script in WORLD_SYSTEM_SCRIPTS:
		var instance: Node = system_script.new()
		add_child(instance)
		_systems.append(instance)

	# --- Точка спавна из данных мира (до создания игрока) ---
	var world_data := _load_world_data()
	if world_data != null and world_data.spawn_point != Vector3.ZERO:
		WorldSystems.spawn_point = world_data.spawn_point

	# --- Игрок ---
	var player_scene := load("res://player/player.tscn") as PackedScene
	var player: Node3D = null
	if player_scene != null:
		player = player_scene.instantiate() as Node3D
		add_child(player)
		player.teleport_to(WorldSystems.spawn_point
				+ Vector3(0.0, SPAWN_CLEARANCE, 0.0))

	# --- Камера ---
	var camera_follow_scene := load("res://camera/camera_follow.tscn") as PackedScene
	var camera: Camera3D = null
	if camera_follow_scene != null:
		camera = camera_follow_scene.instantiate() as Camera3D
		add_child(camera)

	if camera and player:
		camera.set_target_reference(player)
		camera.make_current()
		var lane := stream_container.get_node_or_null("FeederLane") as Node3D
		if lane != null and player.global_position.distance_to(lane.to_global(Vector3(0, 131, 0))) < 3:
			## Out of the lane and down the lit road: there are people, something to eat and the station.
			player.rotation.y = lane.rotation.y + PI
			camera.get_on_foot_component().face_street(lane.rotation.y)
		_set_inspection(false)
		InputSystems.perception_debug_toggled.connect(_toggle_inspection)

	# --- Контекст, общий для всех трёх категорий ---
	var context := WorldContext.new()
	context.player = player
	context.camera = camera
	context.stream_container = stream_container
	context.systems = _systems

	if player != null and player.has_method("on_world_ready"):
		player.on_world_ready(context)

	for system in _systems:
		if system.has_method("on_world_ready"):
			system.on_world_ready(context)

	# --- 2. Самостоятельные 3D-сцены (родитель — stream_container) ---
	for scene in WORLD_3D_ENTITY_SCENES:
		var instance: Node = scene.instantiate()
		stream_container.add_child(instance)
		if instance.has_method("on_world_ready"):
			instance.on_world_ready(context)

	# --- 3. Screen-space UI сцены (родитель — общий CanvasLayer) ---
	if WORLD_UI_SCENES.size() > 0:
		var ui_canvas := CanvasLayer.new()
		ui_canvas.layer = UI_CANVAS_LAYER_INDEX
		get_tree().root.call_deferred("add_child", ui_canvas)

		for scene in WORLD_UI_SCENES:
			var instance: Node = scene.instantiate()
			ui_canvas.call_deferred("add_child", instance)
			if instance.has_method("on_world_ready"):
				instance.on_world_ready(context)

	# --- Контент мира: конвейер стриминга ---
	# Ring 0 (силуэты, включая коллизию пола) создаётся синхронно внутри
	# initialize() — то есть ДО первого тика физики после спавна игрока.
	StreamingSystems.initialize(stream_container, player)

	print("[World] ✅ Initialized %.1f s after the start" % (Time.get_ticks_msec() / 1000.0))


func _load_world_data() -> WorldData:
	# Ресурс также загружает StreamingSystems — второй load() бесплатен
	# (кэш Godot). Здесь он нужен раньше: spawn_point — до создания игрока.
	var path := WorldSystems.world_data_path
	if not ResourceLoader.exists(path):
		push_error("[World] WorldData not found: " + path)
		return null
	return load(path) as WorldData


func _toggle_inspection() -> void:
	_set_inspection(not $StatsDisplay.visible)


func _set_inspection(enabled: bool) -> void:
	# The tower generator shares these two materials across all streaming cells.
	const CONTENT := preload("res://assets/tres/tower_facade_content.tres")
	const SILHOUETTE := preload("res://assets/tres/tower_facade_silhouette.tres")
	CONTENT.set_shader_parameter("show_streaming", enabled)
	SILHOUETTE.set_shader_parameter("show_streaming", enabled)
	get_tree().set_group(&"inspection_readout", &"visible", enabled)
	$StatsDisplay.visible = enabled
	$InputDebugger.visible = enabled
	$ProjectStats_AND_ExitTrigger.visible = enabled
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.has_node("CameraSettings"):
		camera.get_node("CameraSettings").visible = enabled
	for actor in $StreamContainer/DoggerlandCrowdBlock.get_children():
		if actor is NPCBase:
			actor.set_inspection(enabled)
