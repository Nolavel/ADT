# =============================================================================
# item_resource.gd — Resource-описание предмета.
#
# Один предмет = один .tres в data/items/ (напр. data/items/medkit.tres).
# На него ссылаются: InteractableObject (предмет в мире), InventoryComponent
# (запись в инвентаре), позже — оружейная система (оружие = предмет инвентаря,
# общая модель данных с tier-2 стрельбой).
#
# Namыренно минимален для октябрьского кора. Поля добавляются по мере
# надобности; иконки/меши для UI инвентаря — следующим проходом.
# =============================================================================

extends Resource
class_name ItemResource

@export_group("Identity")
## Уникальный id ("medkit", "pistol_m9"). По нему сравниваем и стакаем;
## имя файла .tres договорились держать равным id.
##
## StringName, not String — this is an identity, the same kind
## ActorBase.actor_id already is, and it is what ItemCatalog keys on.
## (BlockBase.id is still a plain String; that predates this and is not
## being changed here.) An existing .tres storing a plain string still
## loads: Godot converts on read and rewrites it as &"..." on the next save.
@export var id: StringName = &""
@export var display_name: String = "Item"

@export_group("Inventory")
## Антропоморфный инвентарь: вес — основной лимитирующий параметр
## ("нельзя взять больше, чем унесёшь").
@export var weight: float = 1.0
## Максимум штук в одном стеке (1 = нестакуемый).
@export var max_stack: int = 1

@export_group("Capabilities")
@export var can_throw: bool = false
@export var can_use_in_hands: bool = false

@export_group("Consumable")
## Non-empty verb ("EAT", "DRINK", "CHEW") marks this item as consumable from
## a VendingMachine or directly from InventorySheet [I].
@export var consume_verb: String = ""
## Hours of hunger relieved via NeedsComponent.eat().
@export var food_restore_hours: float = 0.0
## Hours of fatigue/sleepiness relieved via NeedsComponent.rest().
@export var rest_restore_hours: float = 0.0
## Flat stamina points restored via StaminaComponent.restore_stamina().
@export var stamina_restore: float = 0.0
## Optional light HP restored via HealthComponent.heal().
@export var health_restore: float = 0.0
## Stratum-tiered EYE prices for automated 30th-century VendingMachines.
@export var vending_price_dogger: int = 0
@export var vending_price_manifold: int = 0
@export var vending_price_glare: int = 0
## Short factual product note shown in the vending / inventory hint line.
@export var vending_tagline: String = ""

@export_group("Equipment")
## Does this fit a given socket — see ItemTraits.SizeClass.
@export var size_class: ItemTraits.SizeClass = ItemTraits.SizeClass.POCKET
## How this reads to someone looking at the player — see
## ItemTraits.Readability. THREATENING is refused by any slot that would put
## it on open display.
@export var readability: ItemTraits.Readability = ItemTraits.Readability.ORDINARY
## Set only on wearable items. Null — the ordinary case — means this is not a
## garment, same "unset is a no-op" contract NPCBase.archetype uses.
@export var garment: GarmentData = null
## The mesh shown in the hand while this item is drawn. A Mesh resource
## rather than a scene, so holding something costs one field instead of a
## .tscn per item. Null means the drawn STATE is still correct and nothing
## appears on screen — which is the honest position for every item until
## someone models it.
@export var held_mesh: Mesh = null
## How that mesh sits in the hand — see HeldFit. Null means it hangs at the
## grip pivot's own origin, which is the honest default for an item nobody
## has fitted yet. Authored by addons/item_fitter/, not by hand.
@export var held_fit: HeldFit = null

@export_group("Ranged")
## Damage one shot deals, and by being non-zero, the fact that this item is
## a firearm at all. Zero means it is not — which is why there is no
## separate is_a_weapon bool: the number is the thing that differs between a
## pistol and a scrap pipe, and a flag beside it could disagree with it.
##
## readability cannot answer this question. A scrap pipe is THREATENING and
## can_use_in_hands too, and the equipment contract's "no invented is-a-
## weapon flag was needed" was about DRAWING, which genuinely needed none.
## Firing does.
##
## Range is deliberately NOT here: how far a character can reach is tuned on
## the character (player.gd's shot_range, next to punch_reach), the same way
## the punch's reach already is.
@export var ranged_damage: float = 0.0

## Rounds one full magazine holds, and by being non-zero, the fact that this
## weapon feeds from one at all. Zero is "not a magazine weapon" — the same
## shape ranged_damage above already uses for "not a firearm", and for the
## same reason: a count and a flag beside it could disagree.
##
## The COUNT is not here. This is the item, and an ItemResource is shared —
## every carbine in the game is this one .tres, so a live round count on it
## would be a round count for all of them. WeaponComponent holds the running
## number, per weapon id, on the character carrying it.
##
## Reserve ammunition is deliberately absent: today the magazine is the only
## number the player manages and a reload always refills it (see
## WeaponComponent.reload()). A reserve pool is a second number and a second
## place to run out, and it is not wanted yet.
@export var magazine_size: int = 0

## Rounds carried behind the magazine. Zero means none — a weapon that
## reloads from nothing, which is what this was until it had a number.
##
## Finite on purpose, and nothing in the world restores it: when it is gone
## the weapon is spent. That is a real consequence rather than an oversight,
## and the fix when it starts to bite is an ammunition pickup, not a bigger
## number here.
##
## Like magazine_size, the CAPACITY is on the item and the running count is
## on WeaponComponent — a resource is shared, so a live count on it would be
## one count for every carbine in the game.
@export var reserve_capacity: int = 0

## Where the barrel ends, in the held mesh's own local space, metres.
##
## DATA on the item, not a node in a scene, for the same reason held_fit is:
## EquipmentVisualsComponent builds the held item as a bare MeshInstance3D
## from held_mesh, so nothing authored in a .tscn — a Marker3D included —
## ever reaches the hand. HeldFit already answered the identical question the
## identical way, and its own header records the rejected alternative.
##
## A POSITION and not a transform. The direction a shot travels is muzzle to
## target, resolved at the moment of firing, so a stored forward axis would
## be a second source of truth about where a shot goes and free to disagree
## with the first. Where the barrel POINTS is still recoverable when
## something needs it: the held instance's basis carries it, and on the
## carbine it is local +X (measured — see the architecture document).
##
## Zero means "the muzzle is at the mesh origin", the same "unset is a no-op"
## shape held_fit and garment use. It is wrong-looking rather than broken:
## the flash appears at the mesh's own pivot until someone measures the real
## number.
##
## DERIVED, NOT AUTHORED, where a pickup scene marks its own muzzle. The
## carbine's number is its `Muzzle` marker in carbine.tscn converted into mesh
## space — see docs/architecture/items_and_equipment.md. Move the marker and
## this is recomputed; do not tune the two apart.
##
## Scaling is not applied here. The offset is read in the held instance's
## local space, and that instance already carries HeldFit.scale, so the
## muzzle shrinks with the weapon without this field knowing about it.
@export var muzzle_offset: Vector3 = Vector3.ZERO
