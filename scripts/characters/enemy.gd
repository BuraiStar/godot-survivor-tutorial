extends BaseCharacter
class_name Enemy
## Base class for all enemies. Chases the player, gives experience on death,
## and gets tougher based on enemy_type (normal -> boss).
## Magic enemies roll 1 modifier and rare ones 2-3 (see MonsterModifier),
## which also decide their name: "Zombie of Frost", "Glacial Stalker", ...

enum EnemyType { NORMAL, MAGIC, RARE, UNIQUE, BOSS }

## Chance to drop gold, and the gold amount multiplier, per type.
const GOLD_DROP_CHANCE := {
	EnemyType.NORMAL: 0.2, EnemyType.MAGIC: 0.2, EnemyType.RARE: 1.0,
	EnemyType.UNIQUE: 1.0, EnemyType.BOSS: 1.0,
}
const GOLD_TYPE_MULTIPLIER := {
	EnemyType.NORMAL: 1.0, EnemyType.MAGIC: 3.0, EnemyType.RARE: 8.0,
	EnemyType.UNIQUE: 15.0, EnemyType.BOSS: 40.0,
}
## Gold dropped by a normal enemy on floor 1, Normal difficulty.
const BASE_GOLD := Vector2i(1, 4)

## Per type: [health multiplier, damage multiplier, experience multiplier, colour tint, size]
const TYPE_STATS := {
	EnemyType.NORMAL: [1.0, 1.0, 1.0, Color.WHITE, 1.0],
	EnemyType.MAGIC: [2.0, 1.2, 3.0, Color(0.6, 0.7, 1.0), 1.0],
	EnemyType.RARE: [4.0, 1.5, 8.0, Color(1.0, 0.9, 0.4), 1.25],
	EnemyType.UNIQUE: [8.0, 2.0, 20.0, Color(1.0, 0.6, 0.25), 1.5],
	EnemyType.BOSS: [25.0, 2.5, 60.0, Color(1.0, 0.4, 0.4), 2.0],
}

@export var enemy_type: EnemyType = EnemyType.NORMAL
## Experience given to the player on death (before the enemy_type multiplier).
@export var exp_reward: float = 5.0
## 0 = walk right up to the player. Above 0 = keep about this far away (archers).
@export var preferred_distance: float = 0.0
## Sprite image; a Sprite2D and collision shape are created from it automatically.
@export var texture: Texture2D

## Scales the gold this enemy drops (set by the spawner from floor and difficulty).
var gold_multiplier := 1.0

## Rolled in _ready() for magic and rare enemies. Set it before adding the
## enemy to the scene to choose them yourself.
var modifiers: Array[MonsterModifier] = []
## Rare enemies only: their generated name.
var rare_name := ""

var _player: BaseCharacter
var _size := 1.0
var _flash_tween: Tween


func _init() -> void:
	is_enemy_type = true
	mana_regen = 0.0
	max_mana = 0.0


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 1 << 2  # "Enemy" layer
	collision_mask = 1 << 0   # only walls; enemies walk through each other and the player

	var stats: Array = TYPE_STATS[enemy_type]
	max_health *= stats[0]
	damage_multiplier *= stats[1]
	exp_reward *= stats[2]
	_size = stats[4]
	_roll_modifiers()

	if sprite == null and texture != null:
		sprite = Sprite2D.new()
		sprite.texture = texture
		add_child(sprite)
	if sprite != null:
		sprite.modulate = stats[3]
		sprite.scale = Vector2.ONE * _size
	if not get_children().any(func(child): return child is CollisionShape2D):
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 5.0 * _size
		collision.shape = circle
		add_child(collision)

	super()  # sets health to max_health, equips the starting weapon


func _roll_modifiers() -> void:
	if modifiers.is_empty():
		match enemy_type:
			EnemyType.MAGIC:
				modifiers = MonsterModifier.roll(1)
			EnemyType.RARE:
				modifiers = MonsterModifier.roll(randi_range(2, 3))
	if enemy_type == EnemyType.RARE and rare_name == "" and not modifiers.is_empty():
		rare_name = MonsterModifier.make_rare_name(modifiers)
	for modifier in modifiers:
		max_health *= modifier.get_stat("health")
		damage_multiplier *= modifier.get_stat("damage")
		move_speed *= modifier.get_stat("move_speed")
		attack_speed_multiplier *= modifier.get_stat("attack_speed")
		_size *= modifier.get_stat("size")


## "Zombie", "Zombie of Frost" (magic) or e.g. "Glacial Stalker" (rare).
func get_display_name() -> String:
	if enemy_type == EnemyType.MAGIC and not modifiers.is_empty():
		return "%s of %s" % [character_name, modifiers[0].get_suffix()]
	if enemy_type == EnemyType.RARE and rare_name != "":
		return rare_name
	return character_name


## Colour for the name: white, blue (magic), yellow (rare), orange, red.
func get_rarity_colour() -> Color:
	match enemy_type:
		EnemyType.MAGIC:
			return Color(0.55, 0.65, 1.0)
		EnemyType.RARE:
			return Color(1.0, 0.9, 0.4)
		EnemyType.UNIQUE:
			return Color(1.0, 0.6, 0.25)
		EnemyType.BOSS:
			return Color(1.0, 0.4, 0.4)
	return Color.WHITE


## How close the mouse must be (in pixels) to count as hovering this enemy.
func get_hover_radius() -> float:
	return 8.0 * _size


func on_hit(target: BaseCharacter, damage: float) -> void:
	for modifier in modifiers:
		modifier.on_hit(self, target, damage)


func character_update(delta: float) -> void:
	for modifier in modifiers:
		modifier.update(self, delta)


func get_player() -> BaseCharacter:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as BaseCharacter
	return _player


func get_move_direction() -> Vector2:
	var player := get_player()
	if player == null or player.health <= 0.0:
		return Vector2.ZERO

	var to_player := player.global_position - global_position
	var distance := to_player.length()
	if preferred_distance > 0.0:
		if distance < preferred_distance * 0.8:
			return -to_player.normalized()  # too close: back off
		if distance <= preferred_distance:
			return Vector2.ZERO  # in the sweet spot: stand and shoot
	elif distance < 8.0:
		return Vector2.ZERO  # on top of the player: stop jittering
	return to_player.normalized()


func take_damage(amount: float) -> void:
	super(amount)
	if not is_damage_over_time:
		_flash()


func die() -> void:
	var player := get_player()
	if player != null and player.health > 0.0:
		player.gain_exp(exp_reward)
	for modifier in modifiers:
		modifier.on_death(self)
	_drop_gold()
	super()


func _drop_gold() -> void:
	if get_parent() == null or randf() >= GOLD_DROP_CHANCE[enemy_type]:
		return
	var pickup := GoldPickup.new()
	var base := randi_range(BASE_GOLD.x, BASE_GOLD.y)
	pickup.amount = maxi(roundi(base * GOLD_TYPE_MULTIPLIER[enemy_type] * gold_multiplier), 1)
	pickup.position = position
	get_parent().add_child.call_deferred(pickup)


## Quick white flash when hit.
func _flash() -> void:
	if sprite == null or health <= 0.0:
		return
	if _flash_tween != null:
		_flash_tween.kill()
	var base_colour: Color = TYPE_STATS[enemy_type][3]
	sprite.modulate = Color(3, 3, 3)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", base_colour, 0.15)
