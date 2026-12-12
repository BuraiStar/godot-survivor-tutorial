extends Node2D
class_name EnemySpawner
## Spawns enemies just outside the screen around the player, faster over time.

## Seconds between spawns at the start.
@export var start_interval: float = 2.0
## Fastest it can get.
@export var min_interval: float = 0.25
## How much the interval shrinks per minute of play.
@export var interval_drop_per_minute: float = 0.4
## Stops spawning above this many enemies (performance).
@export var max_enemies: int = 200
## Enemies appear just outside the camera's view (a band this many
## pixels wide past the screen's edges), never on screen.
const SCREEN_HALF := Vector2(320, 180)
const SPAWN_MARGIN := Vector2(70, 70)
## Share of spawns from the left/right of the screen in a vertical corridor
## (they come in from its wide sides), and from top/bottom in a horizontal one.
const CORRIDOR_SIDE_SHARE := 0.75
## Normal and magic enemies left further than this behind are moved to a
## fresh spot just off-screen (checked every RECYCLE_TIME seconds), so a
## long corridor keeps its crowd around you instead of trailing behind.
const RECYCLE_DISTANCE := 760.0
const RECYCLE_TIME := 1.0
var _recycle_left := RECYCLE_TIME

## [enemy script, weight]. Higher weight = spawns more often.
var spawn_table: Array = [
	[Zombie, 7],
	[Skeleton, 3],
]

## Chance for each spawn to be magic / rare instead of normal.
@export_range(0, 1) var magic_chance: float = 0.0
@export_range(0, 1) var rare_chance: float = 0.0
## Multiplies enemy health (goes up with the floor).
@export var health_multiplier: float = 1.0
## Floor of the room: the tier and rarity of gear enemies drop.
@export var floor_number: int = 1
## Run difficulty: multiplies enemy health, damage, speed, exp and spawn rate.
@export var difficulty: Difficulty.Level = Difficulty.Level.NORMAL

var elapsed: float = 0.0
var _time_to_next: float = 0.0
## When set, the stage plan (waves, elites, events) decides what spawns
## instead of spawn_table and the plain interval.
var stage_waves: StageWaves


## Switches this spawner to the timed stage plan (see StageWaves).
func use_stage_waves() -> void:
	stage_waves = StageWaves.new(self)
	max_enemies = 250


func _physics_process(delta: float) -> void:
	elapsed += delta
	_recycle_left -= delta
	if _recycle_left <= 0.0:
		_recycle_left = RECYCLE_TIME
		_recycle_stragglers()
	if stage_waves != null:
		var hero := get_tree().get_first_node_in_group("player") as BaseCharacter
		if hero != null and hero.health > 0.0:
			stage_waves.update(delta, hero)
		return
	_time_to_next -= delta
	if _time_to_next > 0.0:
		return
	_time_to_next = get_spawn_interval()

	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player == null or player.health <= 0.0:
		return
	if get_tree().get_nodes_in_group("enemy").size() >= max_enemies:
		return
	var at := find_spawn_point(player.global_position)
	if at != Vector2.INF:
		spawn(_pick_enemy(), at, _roll_type())


## A random spot just outside the screen (in the band SPAWN_MARGIN wide
## around it) that isn't inside a wall; Vector2.INF if none was found
## this time. around: the player; the camera's view is used when there is
## one (it lags the player a little).
func find_spawn_point(around: Vector2) -> Vector2:
	var centre := around
	var camera := get_viewport().get_camera_2d() if is_inside_tree() else null
	if camera != null:
		centre = camera.get_screen_center_position()
	for attempt in 32:
		var at := centre + _point_in_band()
		if Arena.current == null or Arena.current.is_walkable(at, 8.0):
			return at
	return Vector2.INF


## A random offset in the band just outside the screen, picked evenly by
## area (so the long sides get more spawns than the short ones), except in
## corridors (CORRIDOR_SIDE_SHARE).
func _point_in_band() -> Vector2:
	var inner := SCREEN_HALF + SPAWN_MARGIN * 0.25
	var outer := SCREEN_HALF + SPAWN_MARGIN
	# Left/right strips (full height) vs top/bottom strips (inner width).
	var side_area := (outer.x - inner.x) * outer.y * 2.0
	var cap_area := (outer.y - inner.y) * inner.x * 2.0
	var side_share := side_area / (side_area + cap_area)
	if Arena.current != null:
		match Arena.current.layout:
			MapNode.Layout.VERTICAL:
				side_share = CORRIDOR_SIDE_SHARE
			MapNode.Layout.HORIZONTAL:
				side_share = 1.0 - CORRIDOR_SIDE_SHARE
	var sign_ := 1.0 if randf() < 0.5 else -1.0
	if randf() < side_share:
		return Vector2(sign_ * randf_range(inner.x, outer.x), randf_range(-outer.y, outer.y))
	return Vector2(randf_range(-inner.x, inner.x), sign_ * randf_range(inner.y, outer.y))


## Moves ordinary enemies that fell far behind to a new spot just off
## the screen (out of sight both before and after).
func _recycle_stragglers() -> void:
	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player == null or player.health <= 0.0:
		return
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.health <= 0.0 or enemy.leash_radius > 0.0:
			continue
		if enemy.scripted_direction != Vector2.ZERO or enemy.despawn_time >= 0.0:
			continue  # event formations keep their shape
		if enemy.enemy_type != Enemy.EnemyType.NORMAL and enemy.enemy_type != Enemy.EnemyType.MAGIC:
			continue
		if enemy.global_position.distance_to(player.global_position) < RECYCLE_DISTANCE:
			continue
		var at := find_spawn_point(player.global_position)
		if at != Vector2.INF:
			enemy.global_position = at
			enemy.velocity = Vector2.ZERO


func get_spawn_interval() -> float:
	var interval := maxf(start_interval - elapsed / 60.0 * interval_drop_per_minute, min_interval)
	return interval / Difficulty.get_stat(difficulty, "spawn_rate")


func spawn(enemy_script: Script, at: Vector2, type: Enemy.EnemyType = Enemy.EnemyType.NORMAL) -> Enemy:
	var enemy: Enemy = enemy_script.new()
	enemy.enemy_type = type
	enemy.max_health *= health_multiplier * Difficulty.get_stat(difficulty, "health")
	enemy.damage_multiplier *= Difficulty.get_stat(difficulty, "damage")
	enemy.move_speed *= Difficulty.get_stat(difficulty, "move_speed")
	enemy.exp_reward *= Difficulty.get_stat(difficulty, "exp")
	# Deeper floors and harder difficulties drop more gold.
	enemy.gold_multiplier = health_multiplier * Difficulty.get_stat(difficulty, "gold")
	enemy.floor_number = floor_number
	enemy.position = at
	# Added to the spawner's parent (the world), not the spawner itself.
	get_parent().add_child(enemy)
	return enemy


## Gold scaling for chests in this room (floor depth and difficulty).
func gold_multiplier_for_chests() -> float:
	return health_multiplier * Difficulty.get_stat(difficulty, "gold")


func _roll_type() -> Enemy.EnemyType:
	var roll := randf()
	if roll < rare_chance:
		return Enemy.EnemyType.RARE
	if roll < rare_chance + magic_chance:
		return Enemy.EnemyType.MAGIC
	return Enemy.EnemyType.NORMAL


func _pick_enemy() -> Script:
	var total := 0
	for entry in spawn_table:
		total += entry[1]
	var roll := randi_range(1, total)
	for entry in spawn_table:
		roll -= entry[1]
		if roll <= 0:
			return entry[0]
	return spawn_table[0][0]
