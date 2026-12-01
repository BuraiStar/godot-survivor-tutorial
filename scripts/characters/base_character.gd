extends CharacterBody2D
class_name BaseCharacter
## Parent class for every character in the game (players and enemies).
## Subclasses (Witch, Ranger, Barbarian, ...) set their own defaults in _init().

signal health_changed(current_health: float)
signal died
signal leveled_up(new_level: int)

enum AttackType { MELEE, RANGED, AOE, SPELL }

@export var character_name: String = "Character"
@export var is_enemy_type: bool = false
@export var attack_type: AttackType = AttackType.MELEE

@export_group("Stats")
@export var health: float = 100.0
@export var damage: float = 10.0
@export var mana: float = 50.0
@export var strength: int = 10
@export var intelligence: int = 10
@export var dexterity: int = 10
@export var attack_range: float = 50.0

@export_group("Progression")
@export var level: int = 1
@export var exp: float = 0.0
@export var max_exp: float = 100.0


func take_damage(amount: float) -> void:
	health = max(health - amount, 0.0)
	health_changed.emit(health)
	if health <= 0.0:
		die()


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


## Override in subclasses to give each class its own attack.
func attack(_target: Node2D) -> void:
	pass
