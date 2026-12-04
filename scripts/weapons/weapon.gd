extends Node2D
class_name Weapon
## Base class for weapons and attack skills.
## Add it as a direct child of a BaseCharacter; the character calls tick() every frame.
## Subclasses override attack() for their own behaviour (projectiles, AoE, ...).

# AOE is reserved for later; no weapon uses it yet.
enum AttackType { MELEE, RANGED, AOE, SPELL }

@export var weapon_name: String = "Weapon"
@export var attack_type: AttackType = AttackType.MELEE
## What this skill/weapon is (melee, fire, aura...). Support gems check these.
@export var tags: Array[SkillTags.Tag] = []
## Each hit rolls a random damage between min and max.
@export var min_damage: float = 8.0
@export var max_damage: float = 12.0
## How far away a target can be (in pixels).
@export var attack_range: float = 50.0
## Size of the attack itself: AoE radius, projectile scale, swing arc, ...
## Not used by the default instant hit; subclasses use get_attack_size().
@export var attack_size: float = 1.0
## How many attacks per second. 2.0 = one attack every 0.5 seconds.
@export var attacks_per_second: float = 1.0
## Mana spent per attack. 0 = free.
@export var mana_cost: float = 0.0
## Projectiles fired per attack (bows, spells). Melee weapons ignore it.
@export var projectile_count: int = 1

@export_group("Skill")
## Skills only: the skill needs one of these weapons equipped. Empty = no need.
@export var required_weapon_types: Array[Item.WeaponType] = []
## Attack skills: take damage and attack speed from the equipped weapon
## (one of required_weapon_types) instead of min/max_damage/attacks_per_second.
@export var uses_weapon_damage: bool = false
## Attack skills: share of the weapon's damage dealt (1.6 = 160%).
@export var damage_effectiveness: float = 1.0
## Attack skills: share of the weapon's attack speed (0.75 = 75%).
@export var weapon_speed_multiplier: float = 1.0

## Weapons only: what kind of weapon this is (set from the item).
var weapon_type: Item.WeaponType = Item.WeaponType.NONE

## Support gems linked to this weapon (only for skills from skill gems).
var support_gems: Array[SupportGem] = []

var _cooldown_left: float = 0.0


func get_wielder() -> BaseCharacter:
	return get_parent() as BaseCharacter


## Called by the wielder every physics frame.
func tick(delta: float) -> void:
	_cooldown_left -= delta
	if _cooldown_left > 0.0:
		return

	var target := find_target()
	if target == null:
		# Stay ready, so we attack the moment a target comes into range.
		_cooldown_left = 0.0
		return

	var cost := get_mana_cost()
	if cost > 0.0 and not get_wielder().spend_mana(cost):
		_cooldown_left = 0.0
		return

	attack(target)
	# += (not =) keeps leftover time, so the attack rate stays accurate.
	_cooldown_left = maxf(_cooldown_left + 1.0 / get_attacks_per_second(), 0.0)


# Final values = weapon's base value * wielder's multiplier * support gems.
## Rolls a new random value every call, so call it once per hit.
func get_damage() -> float:
	var base := _base_damage()
	return randf_range(base.x, base.y) * get_wielder().damage_multiplier \
		* _support_product("damage_multiplier")


## Attack skills: the equipped weapon they use, or null.
func get_source_weapon() -> Weapon:
	if not uses_weapon_damage or get_wielder() == null:
		return null
	return get_wielder().find_attack_weapon(required_weapon_types)


## (min, max) before multipliers: the skill's own, or the weapon's for attack skills.
func _base_damage() -> Vector2:
	var source := get_source_weapon()
	if source != null:
		return Vector2(source.min_damage, source.max_damage) * damage_effectiveness
	return Vector2(min_damage, max_damage)


func get_attack_range() -> float:
	return attack_range * get_wielder().attack_range_multiplier


func get_attack_size() -> float:
	return attack_size * get_wielder().attack_size_multiplier \
		* _support_product("attack_size_multiplier")


## Final (min, max) damage after all multipliers, for showing in the UI.
func get_damage_range() -> Vector2:
	var multiplier := get_wielder().damage_multiplier * _support_product("damage_multiplier")
	return _base_damage() * multiplier


func get_attacks_per_second() -> float:
	var base := attacks_per_second
	var source := get_source_weapon()
	if source != null:
		base = source.attacks_per_second * weapon_speed_multiplier
	var wielder := get_wielder()
	if wielder != null:
		base *= wielder.attack_speed_multiplier
	return base * _support_product("attack_speed_multiplier")


func get_mana_cost() -> float:
	return mana_cost * _support_product("mana_cost_multiplier")


func get_projectile_count() -> int:
	var count := projectile_count
	for gem in support_gems:
		count += gem.added_projectiles
	return count


func _support_product(property: StringName) -> float:
	var result := 1.0
	for gem in support_gems:
		result *= gem.get(property)
	return result


## Nearest opponent inside this weapon's range, or null.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null:
		return null

	var target_group := "player" if wielder.is_enemy_type else "enemy"
	var max_range := get_attack_range()
	var max_distance_sq := max_range * max_range
	var closest: BaseCharacter = null
	var closest_distance_sq := INF

	for node in get_tree().get_nodes_in_group(target_group):
		var other := node as BaseCharacter
		if other == null or other.health <= 0.0:
			continue
		var distance_sq := wielder.global_position.distance_squared_to(other.global_position)
		if distance_sq <= max_distance_sq and distance_sq < closest_distance_sq:
			closest = other
			closest_distance_sq = distance_sq

	return closest


## Default: instant hit on the target. Override for projectiles, AoE, etc.
func attack(target: BaseCharacter) -> void:
	hit(target, get_damage())


## Damages target and lets the wielder react (on-hit effects like chill).
## Use this instead of calling take_damage() directly.
func hit(target: BaseCharacter, damage: float) -> void:
	target.take_damage(damage)
	var wielder := get_wielder()
	if wielder != null:
		wielder.on_hit(target, damage)
