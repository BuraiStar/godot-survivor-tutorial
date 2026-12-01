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


func _ready() -> void:
	health = max_health
	mana = max_mana
	energy_shield = max_energy_shield

	# Give the class its starting weapon, unless the scene already has one.
	var has_weapon := get_children().any(func(child): return child is Weapon)
	if not has_weapon:
		var weapon := create_starting_weapon()
		if weapon != null:
			add_child(weapon)


## Override in subclasses to return the class's starting weapon.
func create_starting_weapon() -> Weapon:
	return null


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
	leveled_up.emit(level)

