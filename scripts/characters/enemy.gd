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

## Freeze: cold hits on a chilled enemy fill a hidden meter (freeze_buildup,
## 0..1): FREEZE_PER_HIT each, plus FREEZE_PER_DAMAGE x the hit's share of
## its max life. Full = frozen for FREEZE_TIME (shorter for tougher enemies),
## then FREEZE_IMMUNE_TIME seconds in which it can't be chilled or frozen
## (the meter stays empty). The meter drains while it isn't chilled.
const FREEZE_PER_HIT := 0.12
const FREEZE_PER_DAMAGE := 1.5
const FREEZE_DRAIN := 0.2
const FREEZE_IMMUNE_TIME := 4.0
const FREEZE_TIME := {
	EnemyType.NORMAL: 2.0, EnemyType.MAGIC: 1.6, EnemyType.RARE: 1.2,
	EnemyType.UNIQUE: 0.9, EnemyType.BOSS: 0.6,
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
## false: no corpse is left (bosses play their own death animation instead).
var leaves_corpse := true
var leash_centre := Vector2.ZERO
var leash_radius := 0.0
## Flies over walls and rocks (bats, wisps): no wall collision, no pathing.
var flies := false
## Weaves from side to side as it comes (bats): up to this many radians.
var wobble := 0.0
## Stage events (see StageWaves): walks this way instead of chasing,
## keeping its place in the formation (no crowd pushing). ZERO = chase.
var scripted_direction := Vector2.ZERO
## Seconds until it fades away by itself (event enemies); below 0 = never.
var despawn_time := -1.0
## Above or equal 0: replaces the rarity's knockback chance (rooted plants: 0).
var knockback_chance_override := -1.0
var _wobble_phase := randf() * TAU
var _age := 0.0

var _player: BaseCharacter
var freeze_buildup := 0.0
## Seconds left in which chill and freeze don't take (after a freeze).
var freeze_immune_time := 0.0
var _size := 1.0
## Hit flash: seconds left of the white flash fading back (no tween per hit).
var _flash_left := 0.0
const FLASH_TIME := 0.15


func _init() -> void:
	is_enemy_type = true
	mana_regen = 0.0
	max_mana = 0.0


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 1 << 2  # "Enemy" layer
	collision_mask = 1 << 0   # only walls; enemies walk through each other and the player
	if flies:
		collision_mask = 0  # over walls and rocks

	var stats: Array = TYPE_STATS[enemy_type]
	max_health *= stats[0]
	damage_multiplier *= stats[1]
	exp_reward *= stats[2]
	_size = stats[4]
	knockback_chance = KNOCKBACK_CHANCE[enemy_type]
	if knockback_chance_override >= 0.0:
		knockback_chance = knockback_chance_override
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


func on_hit(target: BaseCharacter, damage: float, _skill: Weapon = null, _crit: bool = false) -> void:
	for modifier in modifiers:
		modifier.on_hit(self, target, damage)


## Enraged (the Zombie Lord's roar): faster moving and attacking for a
## while, tinted red with a pulsing red glow at its feet. Enraging again
## while enraged only refreshes the time. duration INF = for good.
const ENRAGE_TINT := Color(1.5, 0.55, 0.45)
var _enrage_left := 0.0
var _enrage_speed := 1.0
var _enrage_attack := 1.0
var _enrage_mark: Node2D


func enrage(duration: float, speed_multiplier: float = 1.5, attack_multiplier: float = 1.5) -> void:
	if health <= 0.0:
		return
	if _enrage_left <= 0.0:
		_enrage_speed = speed_multiplier
		_enrage_attack = attack_multiplier
		move_speed *= _enrage_speed
		attack_speed_multiplier *= _enrage_attack
		if sprite != null:
			sprite.self_modulate = ENRAGE_TINT
		_enrage_mark = EnrageMark.new()
		_enrage_mark.radius = get_space_radius() * 1.2
		add_child(_enrage_mark)
	_enrage_left = maxf(_enrage_left, duration)


func is_enraged() -> bool:
	return _enrage_left > 0.0


func _update_enrage(delta: float) -> void:
	if _enrage_left <= 0.0:
		return
	_enrage_left -= delta
	if _enrage_left <= 0.0:
		move_speed /= _enrage_speed
		attack_speed_multiplier /= _enrage_attack
		if sprite != null:
			sprite.self_modulate = Color.WHITE
		if is_instance_valid(_enrage_mark):
			_enrage_mark.queue_free()


func character_update(delta: float) -> void:
	_age += delta
	_update_flash(delta)
	if despawn_time >= 0.0:
		despawn_time -= delta
		if sprite != null:
			sprite.modulate.a = clampf(despawn_time / 0.6, 0.0, 1.0)
		if despawn_time <= 0.0:
			# Fades away: no loot, no experience.
			health = 0.0
			invalidate_living(true)
			queue_free()
			return
	_update_enrage(delta)
	freeze_immune_time = maxf(freeze_immune_time - delta, 0.0)
	if chill_time <= 0.0:
		freeze_buildup = maxf(freeze_buildup - FREEZE_DRAIN * delta, 0.0)
	# Runs after moving, so a leashed enemy never ends a frame outside.
	if leash_radius > 0.0:
		var offset := global_position - leash_centre
		if offset.length() > leash_radius:
			global_position = leash_centre + offset.limit_length(leash_radius)
	_show_dot_numbers(delta)
	for modifier in modifiers:
		modifier.update(self, delta)


## Stuns are shorter on tougher enemies.
const STUN_MULTIPLIER := {
	EnemyType.NORMAL: 1.0, EnemyType.MAGIC: 0.85, EnemyType.RARE: 0.65,
	EnemyType.UNIQUE: 0.45, EnemyType.BOSS: 0.25,
}


func get_stun_multiplier() -> float:
	return STUN_MULTIPLIER.get(enemy_type, 1.0)


func apply_chill(amount: float, duration: float) -> void:
	if freeze_immune_time > 0.0 or is_frozen():
		return  # just broke out of the ice: chill doesn't take for a while
	super(amount, duration)


func add_freeze_buildup(damage: float) -> void:
	if freeze_immune_time > 0.0 or is_frozen() or health <= 0.0:
		return
	freeze_buildup += FREEZE_PER_HIT + FREEZE_PER_DAMAGE * damage / maxf(max_health, 1.0)
	if freeze_buildup >= 1.0:
		freeze_buildup = 0.0
		freeze(FREEZE_TIME.get(enemy_type, 2.0))


func on_thaw() -> void:
	freeze_buildup = 0.0
	freeze_immune_time = FREEZE_IMMUNE_TIME
	chill_time = 0.0
	chill_amount = 0.0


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
	# Asked several times a frame (walking, crowding, bosses' attacks):
	# worked out once per frame unless that target dies meanwhile.
	var frame := Engine.get_physics_frames()
	if frame == _chase_frame and is_instance_valid(_chase) and _chase.health > 0.0:
		return _chase
	_chase_frame = frame
	_chase = _find_chase_target()
	return _chase


var _chase: BaseCharacter
var _chase_frame := -1


func _find_chase_target() -> BaseCharacter:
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


## Enemies keep their own space: each has a round "body" of
## SPACE_RADIUS x its size, and two enemies that overlap are moved apart
## a bit every frame (like solid bodies, but without the jams of real
## physics collisions), so a crowd stays a crowd of separate monsters
## instead of piling into one spot. Neighbours come from a grid of all
## enemies built once per physics frame and shared. Each cell holds
## [enemy, position, space radius] triples, read once when it's built.
const SPACE_RADIUS := 8.0
## The one it's chasing (you, a clone, a minion) counts as a body this big
## too, so you never vanish under a crowd. (Claws reach 16, so 8 + 7 still
## lets melee enemies hit you.) You still walk through them: they shuffle aside.
const TARGET_SPACE_RADIUS := 7.0
## Share of an overlap undone each frame (gentle, so a packed crowd settles
## instead of shimmering), and how much overlap is fine.
const CORRECTION := 0.2
const SLACK := 1.0
## Fastest an enemy is shoved aside, in move speeds.
const MAX_SEPARATION_SPEED := 4.0
const GRID_CELL := 16.0
static var _grid := {}
static var _grid_frame := -1
## Sum of directions away from the enemies it touches (this frame).
var _crowd_normal := Vector2.ZERO


func get_space_radius() -> float:
	return SPACE_RADIUS * _size


static func _build_grid(tree: SceneTree) -> void:
	_grid.clear()
	for node in tree.get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.health <= 0.0:
			continue
		var at := enemy.global_position
		var cell := Vector2i((at / GRID_CELL).floor())
		var entry = _grid.get(cell)
		if entry == null:
			entry = []
			_grid[cell] = entry
		entry.append(enemy)
		entry.append(at)
		entry.append(enemy.get_space_radius())


## Walking into the crowd: the part of the walk that pushes into the
## enemies it overlaps is dropped (it only slides along them), then it's
## shoved out of the overlap. Without the first step, a crowd pressing
## towards the player would step in and get pushed out every frame (jitter).
func apply_separation(walk: Vector2) -> Vector2:
	if scripted_direction != Vector2.ZERO:
		return walk  # holds its place in the line / ring
	var push := _separation_velocity()
	if _crowd_normal != Vector2.ZERO:
		var out := _crowd_normal.normalized()
		var into := walk.dot(out)
		if into < 0.0:
			walk -= out * into
	return walk + push


func _separation_velocity() -> Vector2:
	var frame := Engine.get_physics_frames()
	if frame != _grid_frame:
		_grid_frame = frame
		_build_grid(get_tree())
	var radius := get_space_radius()
	var position_now := global_position
	var cell := Vector2i((position_now / GRID_CELL).floor())
	# Bigger enemies (bosses) can overlap cells further away.
	var reach := ceili(radius * 2.0 / GRID_CELL)
	var push := Vector2.ZERO
	_crowd_normal = Vector2.ZERO
	for x in range(cell.x - reach, cell.x + reach + 1):
		for y in range(cell.y - reach, cell.y + reach + 1):
			var others = _grid.get(Vector2i(x, y))
			if others == null:
				continue
			for i in range(0, others.size(), 3):
				if others[i] == self:
					continue
				var apart: Vector2 = position_now - others[i + 1]
				var needed: float = radius + others[i + 2]
				var distance_sq := apart.length_squared()
				if distance_sq >= needed * needed:
					continue
				var distance := sqrt(distance_sq)
				# Exactly on top of each other: split in a random direction.
				var away := apart / distance if distance > 0.01 else Vector2.RIGHT.rotated(randf() * TAU)
				_crowd_normal += away  # touching: don't walk into it
				# Overlaps under SLACK pixels are left alone (no endless nudging).
				if distance >= needed - SLACK:
					continue
				push += away * (needed - SLACK - distance) * CORRECTION  # pixels to move this frame
	var target := get_chase_target()
	if target != null:
		var apart := position_now - target.global_position
		var needed := radius + TARGET_SPACE_RADIUS
		var distance := apart.length()
		if distance < needed:
			var away := apart / distance if distance > 0.01 else Vector2.RIGHT.rotated(randf() * TAU)
			_crowd_normal += away
			if distance < needed - SLACK:
				push += away * (needed - SLACK - distance) * CORRECTION * 2.0
	var delta := get_physics_process_delta_time()
	return (push / delta).limit_length(move_speed * MAX_SEPARATION_SPEED)


func get_move_direction() -> Vector2:
	if scripted_direction != Vector2.ZERO:
		return scripted_direction
	var direction := _chase_direction()
	if wobble > 0.0 and direction != Vector2.ZERO:
		direction = direction.rotated(sin(_age * 5.0 + _wobble_phase) * wobble)
	return direction


func _chase_direction() -> Vector2:
	var player := get_chase_target()
	if player == null:
		return Vector2.ZERO

	# Something in the way: follow the arena's path around it.
	var arena := Arena.current
	if arena != null and not flies:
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
	Sfx.hit(self, damage_type, crit)


func _show_dot_numbers(delta: float) -> void:
	_dot_timer += delta
	if _dot_timer >= DOT_NUMBER_INTERVAL:
		_dot_timer = 0.0
		if _dot_total >= 0.5 and get_parent() != null:
			DamageNumber.spawn(get_parent(), global_position, _dot_total, _dot_type, false)
		_dot_total = 0.0


func die() -> void:
	match enemy_type:
		EnemyType.BOSS:
			Sfx.play("boss_die")
		EnemyType.RARE, EnemyType.UNIQUE:
			Sfx.play_at("elite_die", global_position, -3.0)
		_:
			Sfx.play_at("enemy_die", global_position, -10.0, 0.12, 0.05)
	var player := get_player()
	if player != null and player.health > 0.0:
		player.gain_exp(exp_reward)
		load("res://scripts/items/potion.gd").on_kill(player, enemy_type)  # kills refill the potions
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
	if leaves_corpse:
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
	sprite.modulate = Color(3, 3, 3)
	_flash_left = FLASH_TIME


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0 or sprite == null:
		return
	_flash_left = maxf(_flash_left - delta, 0.0)
	var base_colour: Color = TYPE_STATS[enemy_type][3]
	sprite.modulate = base_colour.lerp(Color(3, 3, 3), _flash_left / FLASH_TIME)
