extends RefCounted
class_name StageWaves
## A timed stage plan for ordinary monster and elite rooms, used by the
## EnemySpawner instead of its plain interval spawning:
##
## - Waves: the room is cut into WAVE_TIME-second waves. Each wave has its
##   own enemy types, a minimum crowd and a spawn interval. Every interval,
##   if fewer ordinary enemies than the minimum are alive, the shortfall
##   is spawned at once (up to MAX_BURST); otherwise one of each of the
##   wave's types joins in. Kill fast and the crowd refills fast.
## - Elites: a big unique version of a stage enemy at set times.
## - Events: scripted formations that ignore the usual chase -
##   a bat swarm crossing the screen, two walls of lanterns closing in from
##   the left and right, a ring of snapvines tightening round you. Event
##   enemies fade away by themselves after a while (no loot when they do).

const WAVE_TIME := 20.0
const MAX_BURST := 30

## [types, minimum alive, seconds between spawns]
var waves: Array = [
	[[GloomBat, Zombie], 12, 1.0],
	[[Zombie, Skeleton], 20, 0.9],
	[[GloomBat, MireLump], 30, 0.8],
	[[LanternWisp, Zombie], 40, 0.7],
	[[ThornStalker, Skeleton], 50, 0.6],
	[[MireLump, ThornStalker, GloomBat], 60, 0.5],
	[[Ravager, Zombie], 70, 0.45],
	[[Ravager, LanternWisp, ThornStalker], 85, 0.4],
	[[GloomBat, Zombie, Skeleton, MireLump, LanternWisp, ThornStalker, Ravager], 100, 0.3],
]

## [time, enemy script, name]
var elites: Array = [
	[60.0, GloomBat, "Giant Gloom Bat"],
	[120.0, ThornStalker, "Elder Thorn Stalker"],
	[165.0, Ravager, "Alpha Ravager"],
]

## [time, event name]
var events: Array = [
	[35.0, "bat_swarm"],
	[80.0, "lantern_walls"],
	[100.0, "vine_ring"],
	[140.0, "bat_swarm"],
	[150.0, "lantern_walls"],
	[172.0, "vine_ring"],
]

const SWARM_COUNT := 20
const SWARM_SPEED := 110.0
const SWARM_TIME := 7.0
const WALL_SPACING := 22.0
const WALL_SPEED := 30.0
const WALL_TIME := 13.0
const RING_COUNT := 28
const RING_RADIUS := 230.0
const RING_SPEED := 9.0
const RING_TIME := 16.0

var spawner: EnemySpawner
var _next_elite := 0
var _next_event := 0
var _time_to_next := 0.0


func _init(owner: EnemySpawner) -> void:
	spawner = owner


func get_wave_index(elapsed: float) -> int:
	return clampi(int(elapsed / WAVE_TIME), 0, waves.size() - 1)


## Called every physics frame by the spawner (after elapsed is updated).
func update(delta: float, player: BaseCharacter) -> void:
	var elapsed := spawner.elapsed
	while _next_elite < elites.size() and elapsed >= elites[_next_elite][0]:
		_spawn_elite(elites[_next_elite], player)
		_next_elite += 1
	while _next_event < events.size() and elapsed >= events[_next_event][0]:
		start_event(events[_next_event][1], player)
		_next_event += 1

	_time_to_next -= delta
	if _time_to_next > 0.0:
		return
	var wave: Array = waves[get_wave_index(elapsed)]
	_time_to_next = wave[2] / Difficulty.get_stat(spawner.difficulty, "spawn_rate")
	var room := spawner.max_enemies - spawner.get_tree().get_nodes_in_group("enemy").size()
	if room <= 0:
		return
	var types: Array = wave[0]
	var deficit: int = wave[1] - count_regular()
	var count := mini(deficit, MAX_BURST) if deficit > 0 else types.size()
	count = mini(count, room)
	for i in count:
		var script: Script = types[i % types.size()] if deficit <= 0 else types.pick_random()
		var at := spawner.find_spawn_point(player.global_position)
		if at != Vector2.INF:
			spawner.spawn(script, at, spawner._roll_type())


## Alive enemies from the waves (not event formations, elites or bosses).
func count_regular() -> int:
	var count := 0
	for node in spawner.get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.health <= 0.0:
			continue
		if enemy.scripted_direction != Vector2.ZERO or enemy.despawn_time >= 0.0:
			continue
		if enemy.enemy_type == Enemy.EnemyType.UNIQUE or enemy.enemy_type == Enemy.EnemyType.BOSS:
			continue
		count += 1
	return count


func _spawn_elite(entry: Array, player: BaseCharacter) -> void:
	var at := spawner.find_spawn_point(player.global_position)
	if at == Vector2.INF:
		return
	var enemy := spawner.spawn(entry[1], at, Enemy.EnemyType.UNIQUE)
	enemy.character_name = entry[2]


func _view_centre(player: BaseCharacter) -> Vector2:
	var camera := spawner.get_viewport().get_camera_2d()
	if camera != null:
		return camera.get_screen_center_position()
	return player.global_position


func start_event(event: String, player: BaseCharacter) -> void:
	match event:
		"bat_swarm":
			_bat_swarm(player)
		"lantern_walls":
			_lantern_walls(player)
		"vine_ring":
			_vine_ring(player)


## A tight flock bursts in from one side and streaks across the screen
## (aimed at where you are now), then scatters away.
func _bat_swarm(player: BaseCharacter) -> void:
	var centre := _view_centre(player)
	var side := Vector2.LEFT.rotated(randf() * TAU)
	var start := centre + side * Vector2(EnemySpawner.SCREEN_HALF.x + 40, EnemySpawner.SCREEN_HALF.y + 40).length()
	var direction := (player.global_position - start).normalized()
	for i in SWARM_COUNT:
		var offset := Vector2(randf_range(-30, 30), randf_range(-30, 30))
		var bat := _event_enemy(GloomBat, start + offset - direction * randf_range(0, 50), direction, SWARM_SPEED, SWARM_TIME)
		if bat != null:
			bat.wobble = 0.0


## Two long walls of lantern wisps, one at each side of the screen,
## drift slowly towards the middle (over walls), pass each other, and
## fade out.
func _lantern_walls(player: BaseCharacter) -> void:
	var centre := _view_centre(player)
	var half := EnemySpawner.SCREEN_HALF
	for side in [-1.0, 1.0]:
		var x: float = centre.x + side * (half.x + 16.0)
		var y := centre.y - half.y + 8.0
		while y <= centre.y + half.y - 8.0:
			_event_enemy(LanternWisp, Vector2(x, y), Vector2(-side, 0), WALL_SPEED, WALL_TIME)
			y += WALL_SPACING


## A ring of snapvines sprouts around you and slowly tightens; step out
## through a gap or cut your way through before it closes. They wither
## after RING_TIME.
func _vine_ring(player: BaseCharacter) -> void:
	var centre := player.global_position
	for i in RING_COUNT:
		var angle := TAU * i / RING_COUNT
		var at := centre + Vector2.RIGHT.rotated(angle) * RING_RADIUS
		if Arena.current != null and not Arena.current.is_walkable(at, 8.0):
			continue
		_event_enemy(Snapvine, at, (centre - at).normalized(), RING_SPEED, RING_TIME)


func _event_enemy(script: Script, at: Vector2, direction: Vector2, speed: float, lifetime: float) -> Enemy:
	if spawner.get_tree().get_nodes_in_group("enemy").size() >= spawner.max_enemies + 60:
		return null  # formations may go a little over the cap, not far
	var enemy := spawner.spawn(script, at, Enemy.EnemyType.NORMAL)
	enemy.scripted_direction = direction
	enemy.move_speed = speed * Difficulty.get_stat(spawner.difficulty, "move_speed")
	enemy.despawn_time = lifetime
	return enemy
