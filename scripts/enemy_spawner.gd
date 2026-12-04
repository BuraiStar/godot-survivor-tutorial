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
## Distance from the player (screen is 640x360, so ~370 is just off-screen).
@export var spawn_radius: float = 380.0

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


func _physics_process(delta: float) -> void:
	elapsed += delta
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


## A random spot about spawn_radius from the player that isn't inside a wall
## (Vector2.INF if none was found this time).
func find_spawn_point(around: Vector2) -> Vector2:
	for attempt in 24:
		var distance := spawn_radius * randf_range(0.8, 1.3)
		var at := around + Vector2.RIGHT.rotated(randf() * TAU) * distance
		if Arena.current == null or Arena.current.is_walkable(at, 8.0):
			return at
	return Vector2.INF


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
