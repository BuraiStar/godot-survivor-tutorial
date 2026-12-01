extends BaseCharacter
class_name Enemy
## Base class for all enemies. Chases the player, gives experience on death,
## and gets tougher based on enemy_type (normal -> boss).

enum EnemyType { NORMAL, MAGIC, RARE, UNIQUE, BOSS }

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

var _player: BaseCharacter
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

	if sprite == null and texture != null:
		sprite = Sprite2D.new()
		sprite.texture = texture
		add_child(sprite)
	if sprite != null:
		sprite.modulate = stats[3]
		sprite.scale = Vector2.ONE * stats[4]
	if not get_children().any(func(child): return child is CollisionShape2D):
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 5.0 * stats[4]
		collision.shape = circle
		add_child(collision)

	super()  # sets health to max_health, equips the starting weapon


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
	_flash()


func die() -> void:
	var player := get_player()
	if player != null and player.health > 0.0:
		player.gain_exp(exp_reward)
	super()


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
