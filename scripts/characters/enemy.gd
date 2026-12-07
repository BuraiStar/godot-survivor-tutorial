extends BaseCharacter
class_name Enemy
## Base class for all enemies. Chases the player, gives experience on death,
## and gets tougher based on enemy_type (normal -> boss).
## Magic enemies roll 1 modifier and rare ones 2-3 (see MonsterModifier),
## which also decide their name: "Zombie of Frost", "Glacial Stalker", ...

enum EnemyType { NORMAL, MAGIC, RARE, UNIQUE, BOSS }

## Chance (0-1) that a knockback skill (Leap Slam...) moves this enemy.
const KNOCKBACK_CHANCE := {
	EnemyType.NORMAL: 1.0, EnemyType.MAGIC: 0.75, EnemyType.RARE: 0.4,
	EnemyType.UNIQUE: 0.2, EnemyType.BOSS: 0.0,
}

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
## Or an animated sprite sheet (Aseprite-style JSON, see HeroAnimator):
## idle/walk/move loop, attack plays on every attack.
@export var sheet_json: String = ""

## Sheet art is 42x42; drawn at half size (about 19 game pixels tall).
const SHEET_SCALE := 0.5

## Scales the gold this enemy drops (set by the spawner from floor and difficulty).
var gold_multiplier := 1.0
## Floor it spawned on: decides the tier and rarity of the gear it drops.
var floor_number := 1

## Rolled in _ready() for magic and rare enemies. Set it before adding the
## enemy to the scene to choose them yourself.
var modifiers: Array[MonsterModifier] = []
## Rare enemies only: their generated name.
var rare_name := ""
## Kept inside this circle (Breach monsters can't leave the breach).
## leash_radius 0 = free to roam.
var leash_centre := Vector2.ZERO
var leash_radius := 0.0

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
	knockback_chance = KNOCKBACK_CHANCE[enemy_type]
	_roll_modifiers()

	var sheet_scale := 1.0
	if sprite == null and sheet_json != "":
		var sheet := HeroAnimator.load_from(sheet_json)
		if sheet != null:
			sprite = Sprite2D.new()
			add_child(sprite)
			sheet.name = "Animator"
			add_child(sheet)
			animator = sheet
			sheet.attach(sprite)
			sheet_scale = SHEET_SCALE
	if sprite == null and texture != null:
		sprite = Sprite2D.new()
		sprite.texture = texture
		add_child(sprite)
	if sprite != null:
		sprite.modulate = stats[3]
		sprite.scale = Vector2.ONE * _size * sheet_scale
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
	# Runs after moving, so a leashed enemy never ends a frame outside.
	if leash_radius > 0.0:
		var offset := global_position - leash_centre
		if offset.length() > leash_radius:
			global_position = leash_centre + offset.limit_length(leash_radius)
	_show_dot_numbers(delta)
	for modifier in modifiers:
		modifier.update(self, delta)


## Ranged enemies always face the player; others face the way they walk,
## and turn to the player when they stop (to attack).
func get_facing_x() -> float:
	var player := get_player()
	if player != null and (preferred_distance > 0.0 or velocity.length() < 5.0):
		return player.global_position.x - global_position.x
	return velocity.x


func get_player() -> BaseCharacter:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as BaseCharacter
	return _player


## Who to walk towards: the closest of you and your clones (clones taunt).
func get_chase_target() -> BaseCharacter:
	var closest: BaseCharacter = null
	var closest_distance := INF
	for other in get_opponents():
		var distance := global_position.distance_squared_to(other.global_position)
		if distance < closest_distance:
			closest = other
			closest_distance = distance
	return closest


## Line of sight to the target is re-checked this often (seconds).
const SIGHT_CHECK_TIME := 0.2
var _sight_timer := 0.0
var _can_see_target := true


func get_move_direction() -> Vector2:
	var player := get_chase_target()
	if player == null:
		return Vector2.ZERO

	# Something in the way: follow the arena's path around it.
	var arena := Arena.current
	if arena != null:
		_sight_timer -= get_physics_process_delta_time()
		if _sight_timer <= 0.0:
			_sight_timer = SIGHT_CHECK_TIME * randf_range(0.8, 1.2)
			_can_see_target = arena.has_line_of_sight(global_position, player.global_position)
		if not _can_see_target:
			var around := arena.get_flow_direction(global_position)
			if around != Vector2.ZERO:
				return around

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


func take_damage(amount: float, damage_type: int = SkillTags.Tag.PHYSICAL, crit: bool = false) -> void:
	super(amount, damage_type, crit)
	if not is_damage_over_time:
		_flash()


## Burning damage is added up and shown every DOT_NUMBER_INTERVAL seconds,
## instead of a number every frame.
const DOT_NUMBER_INTERVAL := 0.5
var _dot_total := 0.0
var _dot_type := SkillTags.Tag.FIRE
var _dot_timer := 0.0


func _on_damage_taken(amount: float, damage_type: int, crit: bool) -> void:
	if get_parent() == null:
		return
	if is_damage_over_time:
		_dot_total += amount
		_dot_type = damage_type
		return
	DamageNumber.spawn(get_parent(), global_position, amount, damage_type, crit)


func _show_dot_numbers(delta: float) -> void:
	_dot_timer += delta
	if _dot_timer >= DOT_NUMBER_INTERVAL:
		_dot_timer = 0.0
		if _dot_total >= 0.5 and get_parent() != null:
			DamageNumber.spawn(get_parent(), global_position, _dot_total, _dot_type, false)
		_dot_total = 0.0


func die() -> void:
	var player := get_player()
	if player != null and player.health > 0.0:
		player.gain_exp(exp_reward)
	for modifier in modifiers:
		modifier.on_death(self)
	# Rare and unique enemies sometimes drop a chest instead of gold and items.
	if randf() < LootTable.CHEST_DROP_CHANCE.get(enemy_type, 0.0) and get_parent() != null:
		var chest := Chest.new()
		chest.floor_number = floor_number
		chest.gold_multiplier = gold_multiplier
		chest.position = position
		get_parent().add_child.call_deferred(chest)
	else:
		_drop_gold()
		_drop_loot()
	Corpse.spawn_from(self)  # lies there for 20s (skeletons, Corpse Explosion)
	super()


## Gear, gems and orbs (see LootTable), scattered on the floor.
func _drop_loot() -> void:
	if get_parent() == null:
		return
	var items := LootTable.roll(enemy_type, get_player(), floor_number)
	for i in items.size():
		var pickup := ItemPickup.new()
		pickup.item = items[i]
		# Stacked in a column so the names don't overlap.
		pickup.position = position + Vector2(randf_range(-6, 6), (i - (items.size() - 1) / 2.0) * 18.0)
		get_parent().add_child.call_deferred(pickup)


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
