extends CharacterBody2D
class_name BaseCharacter
## Parent class for every character in the game (players and enemies).
## Subclasses (Witch, Ranger, Barbarian, ...) set their own defaults in _init().

signal health_changed(current_health: float, max_health: float)
signal mana_changed(current_mana: float, max_mana: float)
signal energy_shield_changed(current_energy_shield: float, max_energy_shield: float)
signal shield_changed(current_shield: float)
signal died
signal leveled_up(new_level: int)
signal skill_slots_changed(slot_count: int)

const BASE_SKILL_SLOTS := 2
const MAX_SKILL_SLOTS := 4
const LEVELS_PER_SKILL_SLOT := 5

@export var character_name: String = "Character"
@export var is_enemy_type: bool = false

@export_group("Stats")
@export var max_health: float = 100.0
@export var max_mana: float = 50.0
@export var max_energy_shield: float = 0.0
## Mana regained per second.
@export var mana_regen: float = 1.0
@export var strength: int = 10
@export var intelligence: int = 10
@export var dexterity: int = 10

@export_group("Defences")
## Base values; equipped items add on top (see get_defence() etc.).
## How they reduce damage is not decided yet, so take_damage() ignores them for now.
@export var defence: float = 0.0
@export var evasion: float = 0.0
## Chance (in %) to block spell damage.
@export var spell_block: float = 0.0

@export_group("Multipliers")
## These scale every weapon the character holds. 1.0 = no change.
## Later the skill tree will raise them (e.g. 1.2 = +20%).
@export var damage_multiplier: float = 1.0
@export var attack_range_multiplier: float = 1.0
@export var attack_size_multiplier: float = 1.0

@export_group("Progression")
@export var level: int = 1
@export var exp: float = 0.0
@export var max_exp: float = 100.0

# Current values. They start full in _ready().
var health: float
var mana: float
var energy_shield: float
## Temporary extra protection (e.g. from a skill or potion). Has no maximum and
## does not recharge; it is used up before energy shield and health.
var shield: float = 0.0

var equipment := Equipment.new()
## Players only (null for enemies).
var inventory: Inventory
## Players only. One entry per unlocked skill slot; null = empty.
## Skills don't exist yet, so this is untyped for now.
var skill_slots: Array = []

var _weapon_nodes := {}  # Equipment.Slot -> Weapon spawned for that slot


func _ready() -> void:
	health = max_health
	mana = max_mana
	energy_shield = max_energy_shield

	equipment.item_equipped.connect(_on_item_equipped)
	equipment.item_unequipped.connect(_on_item_unequipped)

	if not is_enemy_type:
		inventory = Inventory.new()
		_update_skill_slots()

	# Give the class its starting weapon, unless the scene already has one.
	var has_weapon := get_children().any(func(child): return child is Weapon)
	if not has_weapon and equipment.get_item(Equipment.Slot.MAIN_HAND) == null:
		var item := create_starting_item()
		if item != null:
			equip_item(item, Equipment.Slot.MAIN_HAND)


## Override in subclasses to return the class's starting weapon item.
func create_starting_item() -> Item:
	return null


# --- Defences (base + equipped items) ---------------------------------------

func get_defence() -> float:
	return defence + equipment.get_total("defence")


func get_evasion() -> float:
	return evasion + equipment.get_total("evasion")


func get_spell_block() -> float:
	return spell_block + equipment.get_total("spell_block")


# --- Equipment ---------------------------------------------------------------

## Equips an item that is not in the inventory (e.g. a starting item or a pickup).
## Whatever was in the slot goes to the inventory. Returns false if the item
## can't go in that slot, or the old item has nowhere to go.
func equip_item(item: Item, slot: Equipment.Slot) -> bool:
	if not Equipment.can_go_in_slot(item, slot):
		return false
	var old := equipment.get_item(slot)
	if old != null and inventory != null and inventory.is_full():
		return false
	equipment.set_item(slot, item)
	if old != null and inventory != null:
		inventory.add_item(old)
	return true


## Equips the item at an inventory index; the old item (if any) takes its place.
func equip_from_inventory(index: int, slot: Equipment.Slot) -> bool:
	if inventory == null:
		return false
	var item := inventory.get_item(index)
	if not Equipment.can_go_in_slot(item, slot):
		return false
	var old := equipment.set_item(slot, item)
	inventory.set_item(index, old)
	return true


## Moves an equipped item into the inventory. Returns false if the slot is
## empty or the inventory is full.
func unequip_to_inventory(slot: Equipment.Slot) -> bool:
	if inventory == null or inventory.is_full() or equipment.get_item(slot) == null:
		return false
	inventory.add_item(equipment.set_item(slot, null))
	return true


func _on_item_equipped(slot: Equipment.Slot, item: Item) -> void:
	if item.weapon_script != null:
		var weapon: Weapon = item.weapon_script.new()
		weapon.name = item.item_name.to_pascal_case()
		_weapon_nodes[slot] = weapon
		add_child(weapon)


func _on_item_unequipped(slot: Equipment.Slot, _item: Item) -> void:
	if _weapon_nodes.has(slot):
		_weapon_nodes[slot].queue_free()
		_weapon_nodes.erase(slot)


# --- Skill slots ---------------------------------------------------------------

## 2 at level 1, +1 every 5 levels (level 5 -> 3, level 10 -> 4), max 4.
func get_skill_slot_count() -> int:
	return mini(BASE_SKILL_SLOTS + level / LEVELS_PER_SKILL_SLOT, MAX_SKILL_SLOTS)


func _update_skill_slots() -> void:
	var count := get_skill_slot_count()
	if skill_slots.size() != count:
		skill_slots.resize(count)  # keeps existing skills, new slots are null
		skill_slots_changed.emit(count)


## Main loop, runs every physics frame (60 times a second by default).
## delta = seconds since the last frame, so multiply anything time-based by it.
func _physics_process(delta: float) -> void:
	if health <= 0.0:
		return
	if mana < max_mana and mana_regen > 0.0:
		restore_mana(mana_regen * delta)
	character_update(delta)
	# The character drives its weapons, so if it is stunned/dead later on,
	# skipping this loop stops all of its attacks at once.
	for child in get_children():
		if child is Weapon:
			child.tick(delta)


## Override in subclasses for per-frame logic (movement, AI, regen, ...).
func character_update(_delta: float) -> void:
	pass


## Damage goes to shield first, then energy shield, then health.
func take_damage(amount: float) -> void:
	if amount <= 0.0:
		return

	if shield > 0.0:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
		shield_changed.emit(shield)

	if amount > 0.0 and energy_shield > 0.0:
		var absorbed := minf(energy_shield, amount)
		energy_shield -= absorbed
		amount -= absorbed
		energy_shield_changed.emit(energy_shield, max_energy_shield)

	if amount > 0.0:
		health = maxf(health - amount, 0.0)
		health_changed.emit(health, max_health)
		if health <= 0.0:
			die()


func heal(amount: float) -> void:
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func restore_mana(amount: float) -> void:
	mana = minf(mana + amount, max_mana)
	mana_changed.emit(mana, max_mana)


## Returns false (and spends nothing) if there is not enough mana.
func spend_mana(amount: float) -> bool:
	if mana < amount:
		return false
	mana -= amount
	mana_changed.emit(mana, max_mana)
	return true


func recharge_energy_shield(amount: float) -> void:
	energy_shield = minf(energy_shield + amount, max_energy_shield)
	energy_shield_changed.emit(energy_shield, max_energy_shield)


func add_shield(amount: float) -> void:
	shield += amount
	shield_changed.emit(shield)


func die() -> void:
	died.emit()
	queue_free()


func gain_exp(amount: float) -> void:
	exp += amount
	# while-loop so one big XP gain can give several levels, keeping the leftover XP
	while exp >= max_exp:
		exp -= max_exp
		level_up()


func level_up() -> void:
	level += 1
	max_exp *= 1.2
	if not is_enemy_type:
		_update_skill_slots()
	leveled_up.emit(level)

