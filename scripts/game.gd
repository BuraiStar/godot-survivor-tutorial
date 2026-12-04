extends Node2D
## One room of the run. What you have to do depends on the room type:
##   Monster - survive MapNode.MONSTER_TIME seconds
##   Elite   - survive MapNode.ELITE_TIME seconds; many magic and rare enemies
##   Boss    - kill the boss
## Which enemies spawn is set on the room (MapNode) when the map is made.
## Then it's back to the map (or the victory screen after the boss).
const GRID_SIZE := 32
const GRID_EXTENT := 2048

var player: BaseCharacter
var room_type: MapNode.RoomType
var spawner: EnemySpawner
var ui: GameUI
var boss: Enemy

var _time_left := 0.0
var _room_done := false


func _ready() -> void:
	if not RunState.is_running():
		# Launched game.tscn directly from the editor: start a quick test run.
		RunState.start_run(1)
		RunState.enter_node(RunState.map[1][0])
	var room := RunState.current_node
	room_type = room.type

	# The ground sits below everything, so pickups (z_index -1) still show over it.
	var ground := Node2D.new()
	ground.name = "Ground"
	ground.z_index = -10
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground)

	player = RunState.player
	player.position = Vector2.ZERO
	player.velocity = Vector2.ZERO
	add_child(player)

	spawner = EnemySpawner.new()
	spawner.name = "EnemySpawner"
	spawner.difficulty = RunState.difficulty
	spawner.floor_number = room.get_floor()
	spawner.health_multiplier = room.get_floor_health_multiplier()
	spawner.magic_chance = room.get_magic_chance(RunState.difficulty)
	spawner.rare_chance = room.get_rare_chance(RunState.difficulty)
	if room.has_enemies():
		spawner.spawn_table = room.spawn_table
	add_child(spawner)

	# Items that didn't fit in the inventory on the map land next to you.
	for item in player.overflow_items:
		player.drop_item.call_deferred(item)
	player.overflow_items.clear()

	ui = GameUI.new()
	add_child(ui)
	ui.setup(player)

	match room_type:
		MapNode.RoomType.ELITE:
			_time_left = MapNode.ELITE_TIME
		MapNode.RoomType.BOSS:
			boss = spawner.spawn(room.boss_script, Vector2(0, -200), Enemy.EnemyType.BOSS)
			boss.character_name = room.boss_name
			boss.died.connect(_complete_room)
		_:
			_time_left = MapNode.MONSTER_TIME


func _physics_process(delta: float) -> void:
	if _room_done or player.health <= 0.0:
		return
	if room_type == MapNode.RoomType.BOSS:
		ui.set_objective("Defeat the %s" % boss.character_name if is_instance_valid(boss) else "")
		return
	_time_left -= delta
	ui.set_objective("Survive %d" % ceili(maxf(_time_left, 0.0)))
	if _time_left <= 0.0:
		_complete_room()


func _complete_room() -> void:
	if _room_done or player.health <= 0.0:
		return
	_room_done = true
	spawner.queue_free()
	for enemy in get_tree().get_nodes_in_group("enemy"):
		enemy.queue_free()
	for projectile in find_children("*", "Projectile", false, false):
		projectile.queue_free()
	# Gold left on the ground is collected for you; items too (or kept for
	# the next room if your inventory is still full).
	for pickup in get_tree().get_nodes_in_group("gold_pickup"):
		pickup.collect(player)
	for pickup in get_tree().get_nodes_in_group("item_pickup"):
		if not player.inventory.add_item(pickup.item):
			player.overflow_items.append(pickup.item)
		pickup.queue_free()
	ui.set_objective("")

	# Only the boss on the last floor wins the run (codes can put bosses earlier).
	if room_type == MapNode.RoomType.BOSS and RunState.current_node.layer == RunState.map.size() - 1:
		ui.show_banner("The %s is dead!" % boss.character_name)
		await get_tree().create_timer(1.5).timeout
		ui.show_end_screen(true)
		return

	ui.show_banner("Room cleared!")
	await get_tree().create_timer(1.5).timeout
	# Take the player out before this scene is freed, so it survives to the next room.
	SceneTransition.change_scene(RunState.MAP_SCENE, func(): remove_child(player))


## Placeholder ground: a grid, so you can see yourself move.
func _draw_ground(ground: Node2D) -> void:
	ground.draw_rect(Rect2(-GRID_EXTENT, -GRID_EXTENT, GRID_EXTENT * 2, GRID_EXTENT * 2), Color(0.16, 0.14, 0.17))
	var line_color := Color(1, 1, 1, 0.05)
	for i in range(-GRID_EXTENT, GRID_EXTENT + 1, GRID_SIZE):
		ground.draw_line(Vector2(i, -GRID_EXTENT), Vector2(i, GRID_EXTENT), line_color)
		ground.draw_line(Vector2(-GRID_EXTENT, i), Vector2(GRID_EXTENT, i), line_color)
