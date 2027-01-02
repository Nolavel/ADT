extends RigidBody3D
class_name InteractableObject

## ВАЖНО !!! для этих объектов их обнаружения используем для area группу "interactables"
## а также слой 10 (бит 9, значение 512 = Interactables) 

## BUTTON: излучается при активации. Двери/лифты/терминалы подписываются
## на этот сигнал — сам объект не знает, кто на него реагирует.
signal activated(by: Node)

enum InteractionType {
	BUTTON,              ## просто кнопка/терминал
	CARRY_ONLY,          ## можно поднять и нести, но не класть в инвентарь
	INVENTORY_ONLY,      ## сразу в инвентарь, без переноса в руках
	CARRY_AND_INVENTORY, ## можно и нести, и положить в инвентарь
	VEHICLE
}

## ОСНОВНЫЕ ПАРАМЕТРЫ
@export_group("Настройки взаимодействия")
@export var name_interactable_object: String = "Box"
@export var interaction_type: InteractionType = InteractionType.BUTTON
@export var can_throw: bool = false        ## можно ли бросать
@export var can_use_in_hands: bool = false ## например, включать фонарик, сканер и т.п.


## Данные предмета для инвентаря (data/items/*.tres).
## Обязателен для INVENTORY_ONLY и CARRY_AND_INVENTORY, для остальных — null.
@export var item: ItemResource = null
## ВИЗУАЛЬНАЯ ИНДИКАЦИЯ
@export_group("Визуальная индикация")
@export var enable_visual_indicator: bool = true ## Показывать ли спрайт над объектом

## ВНУТРЕННИЕ ПЕРЕМЕННЫЕ
var is_being_carried: bool = false ## Находится ли объект в руках у игрока
var is_detected: bool = false      ## Обнаружен ли ShapeCast'ом



## Ссылка на дочернюю зону обнаружения
@onready var interaction_area: Area3D = $Area

## Ссылка на визуальный индикатор
@onready var visual_indicator: Node3D = $InteractiveVisualIndicator

## What can be picked up is written down by LooseThings.
const LOOSE: StringName = &"loose_things"

func _ready() -> void:
	if item != null:
		add_to_group(LOOSE)
	## 1. Настройка физики RigidBody
	collision_layer = CollisionLayers.PHYSICS_OBJECTS
	collision_mask = CollisionLayers.INTERACTION ## floor + PhysicsObjects — see that constant's own comment on the missing wall bit
	contact_monitor = false
	max_contacts_reported = 0

	## 2. Настройка зоны взаимодействия (Area3D)
	if interaction_area:
		interaction_area.collision_layer = CollisionLayers.INTERACTABLES
		interaction_area.collision_mask = 0

## ============================================================================
## ПУБЛИЧНЫЕ МЕТОДЫ ДЛЯ INTERACT MANAGER
## ============================================================================

## Вызывается когда InteractManager обнаруживает объект через ShapeCast
func on_detected_by_player() -> void:
	is_detected = true
	
	## Уведомляем визуальный индикатор
	if visual_indicator and not is_being_carried and enable_visual_indicator:
		visual_indicator.on_object_detected()

## Вызывается когда объект выходит из фокуса ShapeCast
func on_lost_by_player() -> void:
	is_detected = false
	
	## Уведомляем визуальный индикатор
	if visual_indicator and not is_being_carried and enable_visual_indicator:
		visual_indicator.on_object_lost()

## THE THIRD EVENT, and the one the affordance was missing. "Detected" and
## "lost" both fire on a change of TARGET, so walking up to something you are
## already looking at is neither — which is why the tick used to hang there
## while the F badge came up through it.
##
## Reach is not detection: is_detected stays exactly as it was, because the
## object IS still detected, only nearer. What changes is which half of the
## affordance speaks. Far, the tick floats and knocks — "there is something
## here". In reach it lifts away and HoldPrompt's badge rises out of the
## ground decal in its place — "and F acts on it now". One statement at a
## time, which is the whole point of the sequence.
##
## Reuses the indicator's own two entrances rather than adding a third: the
## lift-and-fade it already plays when focus is lost is the same departure,
## and the bounce-in it already plays on detection is the same return.
func on_reach_changed(in_reach: bool) -> void:
	if not visual_indicator or is_being_carried or not enable_visual_indicator:
		return
	if in_reach:
		if visual_indicator.has_method(&"on_handoff_to_prompt"):
			visual_indicator.on_handoff_to_prompt()
		else:
			visual_indicator.on_object_lost()
	else:
		visual_indicator.on_object_detected()


## Вызывается когда объект подбирается игроком
func on_picked_up() -> void:
	is_being_carried = true
	is_detected = false
	
	## Уведомляем визуальный индикатор
	if visual_indicator and enable_visual_indicator:
		visual_indicator.on_object_picked_up()

## Вызывается когда объект выброшен из рук
func on_dropped() -> void:
	is_being_carried = false
	
	## Уведомляем визуальный индикатор
	if visual_indicator and enable_visual_indicator:
		visual_indicator.on_object_dropped()

## ============================================================================
## СИСТЕМА БРОСАНИЯ
## ============================================================================

## Функция броска (вызывается менеджером)
func throw_self(velocity: Vector3, angular_vel: Vector3) -> void:
	## Отключаем зону подбора
	if interaction_area:
		interaction_area.monitorable = false
		interaction_area.monitoring = false
	
	## Включаем физику
	freeze = false
	sleeping = false
	linear_velocity = velocity
	angular_velocity = angular_vel
	
	## Включаем детектор удара
	contact_monitor = true
	max_contacts_reported = 1
	
	if not body_entered.is_connected(_on_ground_hit):
		body_entered.connect(_on_ground_hit)

## Обработка удара (об пол или другой объект)
func _on_ground_hit(_body: Node) -> void:
	## Возвращаем возможность подбора
	if interaction_area:
		interaction_area.set_deferred("monitorable", true)
		interaction_area.set_deferred("monitoring", true)
	
	## Отключаем мониторинг для оптимизации
	set_deferred("contact_monitor", false)
	
	if body_entered.is_connected(_on_ground_hit):
		body_entered.disconnect(_on_ground_hit)


## Spawns a physical pickable InteractableObject in the world for a dropped
## ItemResource (from InventorySheet or QuickWheel). Uses held_mesh when present,
## otherwise builds a compact stylized parcel/canister so every dropped item can
## be seen and picked right back up via InteractComponent.
static func spawn_dropped(
		item_res: ItemResource,
		drop_origin: Vector3,
		forward_dir: Vector3,
		parent: Node
) -> InteractableObject:
	if item_res == null or parent == null:
		return null
	var obj := InteractableObject.new()
	obj.name = "Dropped_%s" % String(item_res.id)
	obj.name_interactable_object = item_res.display_name
	obj.interaction_type = InteractionType.INVENTORY_ONLY
	obj.can_use_in_hands = item_res.can_use_in_hands
	obj.can_throw = item_res.can_throw
	obj.item = item_res
	obj.mass = clampf(item_res.weight, 0.25, 8.0)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "Mesh"
	var body_size := Vector3(0.16, 0.14, 0.16)
	if item_res.held_mesh != null:
		mesh_inst.mesh = item_res.held_mesh
		var aabb: AABB = item_res.held_mesh.get_aabb()
		body_size = Vector3(
			maxf(aabb.size.x, 0.10),
			maxf(aabb.size.y, 0.10),
			maxf(aabb.size.z, 0.10)
		)
	else:
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.65
		var verb: String = item_res.consume_verb.to_upper()
		if verb == "DRINK":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.045
			cyl.bottom_radius = 0.045
			cyl.height = 0.16
			mesh_inst.mesh = cyl
			body_size = Vector3(0.10, 0.16, 0.10)
			mat.albedo_color = Color(0.68, 0.24, 0.18) if item_res.id == &"vermilion_syrup" else Color(0.24, 0.36, 0.42)
			mat.metallic = 0.45
		elif verb == "EAT" or verb == "CHEW":
			var box := BoxMesh.new()
			box.size = Vector3(0.15, 0.11, 0.15)
			mesh_inst.mesh = box
			body_size = box.size
			mat.albedo_color = Color(0.84, 0.77, 0.62)
		else:
			var puck := BoxMesh.new()
			puck.size = Vector3(0.14, 0.06, 0.14)
			mesh_inst.mesh = puck
			body_size = puck.size
			mat.albedo_color = Color(0.72, 0.58, 0.32)
			mat.metallic = 0.55
		mesh_inst.material_override = mat
	obj.add_child(mesh_inst)

	var body_col := CollisionShape3D.new()
	body_col.name = "CollisionShape3D"
	var body_shape := BoxShape3D.new()
	body_shape.size = body_size
	body_col.shape = body_shape
	obj.add_child(body_col)

	var area := Area3D.new()
	area.name = "Area"
	area.add_to_group("interactables")
	var area_col := CollisionShape3D.new()
	var area_shape := BoxShape3D.new()
	area_shape.size = Vector3(0.9, 1.8, 0.9)
	area_col.shape = area_shape
	area_col.position = Vector3(0.0, 0.8, 0.0)
	area.add_child(area_col)
	obj.add_child(area)

	var ind_script := load("res://world/interactables/interactive_visual_indicator.gd") as Script
	if ind_script != null:
		var ind := Node3D.new()
		ind.name = "InteractiveVisualIndicator"
		ind.set_script(ind_script)
		var tex := load("res://assets/icons/icon_interactive.png") as Texture2D
		if tex != null:
			ind.set(&"indicator_sprite_texture", tex)
		ind.set(&"base_height_offset", 0.38)
		ind.set(&"sprite_pixel_size", 0.004)
		obj.add_child(ind)

	parent.add_child(obj)
	var fwd: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	obj.global_position = drop_origin + fwd * 0.65 + Vector3.UP * 0.85
	obj.linear_velocity = fwd * 1.4 + Vector3.UP * 0.45
	return obj
