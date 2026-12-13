extends Node2D
## One room of the run. What you have to do depends on the room type:
##   Monster - survive MapNode.MONSTER_TIME seconds
##   Elite   - survive MapNode.ELITE_TIME seconds; many magic and rare enemies
##   Boss    - kill the boss
## Which enemies spawn is set on the room (MapNode) when the map is made.
## Once cleared, portals open to the next rooms on the map (walk into one),
## or the victory screen after the last boss. Items left on the floor stay behind.
const GRID_SIZE := 32
const GRID_EXTENT := 2048
## Chests per fight room: [count, weight].
const CHEST_COUNTS := [[0, 40], [1, 45], [2, 15]]
## Where chests can be (pixels from the start).
const CHEST_DISTANCE := Vector2(150, 650)
## Chests only appear this many seconds into the room.
const CHEST_DELAY := 120.0
## Where a room's event (Breach, Abyss, Challenge Statue) can be.
const ENCOUNTER_DISTANCE := Vector2(220, 450)
## How far above you the portals open.
const PORTAL_DISTANCE := 80.0

var player: BaseCharacter
var room_type: MapNode.RoomType
var spawner: EnemySpawner
var ui: GameUI
var boss: Enemy
var arena: Arena

var encounter: Encounter

var _time_left := 0.0
var _elapsed := 0.0
var _room_done := false
## Where this room's chests will appear once CHEST_DELAY has passed.
var _pending_chests: Array[Vector2] = []


## Y Sort is on for this node (game.tscn): everything added straight to the
## game world (characters, minions, pillars, projectiles...) is drawn by its
## y position, so whoever stands lower on the screen is drawn in front.
## Things that set their own z_index (floor -5, corpses/traps -1, effects 5+)
## stay on their layer.
func _ready() -> void:
	if not RunState.is_running():
		# Launched game.tscn directly from the editor: start a quick test run.
		RunState.start_run(0)
		RunState.enter_node(RunState.map[1][0])
	var room := RunState.current_node
	room_type = room.type
	# Same seed = same rocks, chests, event and first spawns in this room.
	RunState.reseed_room(room, "room")

	# The ground sits below everything, so pickups (z_index -1) still show over it.
	var ground := Node2D.new()
	ground.name = "Ground"
	ground.z_index = -10
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground)

	# Walls, rocks and the room's layout (see Arena).
	arena = Arena.new(room.layout)
	arena.name = "Arena"
	add_child(arena)
	arena.place_torches()
	Lighting.add_ambient(self)

	player = RunState.player
	player.position = Vector2.ZERO
	player.velocity = Vector2.ZERO
	add_child(player)
	_step_out_of_portal()
	Lighting.attach_player_light(player)

	spawner = EnemySpawner.new()
	spawner.name = "EnemySpawner"
	spawner.difficulty = RunState.difficulty
	spawner.floor_number = room.get_floor()
	spawner.health_multiplier = room.get_floor_health_multiplier()
	spawner.magic_chance = room.get_magic_chance(RunState.difficulty)
	spawner.rare_chance = room.get_rare_chance(RunState.difficulty)
	if not room.spawn_table.is_empty():
		spawner.spawn_table = room.spawn_table
	elif room_type == MapNode.RoomType.BOSS:
		spawner.max_enemies = 0  # a duel: only what the boss summons
	if room.stage_waves and room_type in [MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE]:
		spawner.use_stage_waves()  # waves, elites and events (StageWaves)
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
			boss = spawner.spawn(room.boss_script, arena.find_open_spot(Vector2(0, -200), 12.0), Enemy.EnemyType.BOSS)
			boss.character_name = room.boss_name
			boss.died.connect(_complete_room)
		_:
			_time_left = MapNode.MONSTER_TIME
	_plan_chests()
	_place_encounter(room)
	if room.layout != MapNode.Layout.OPEN:
		ui.show_banner(room.get_layout_name(), 2.0)


## Play the dash (slide) when the hero enters a room. Off by default.
const DASH_OUT_OF_PORTAL := false


## Once the room has faded in, she steps out of the portal: the dash
## animation, skidding a little to a stop (only if DASH_OUT_OF_PORTAL).
func _step_out_of_portal() -> void:
	if not DASH_OUT_OF_PORTAL:
		return
	if SceneTransition.is_busy():
		await SceneTransition.finished
	if is_instance_valid(player) and player.health > 0.0:
		player.play_dash_animation(player.get_facing_direction())


## Picks where the chests go now (so the seed decides it); they appear later.
func _plan_chests() -> void:
	var total := 0
	for entry in CHEST_COUNTS:
		total += entry[1]
	var roll := randi_range(1, total)
	var count := 0
	for entry in CHEST_COUNTS:
		roll -= entry[1]
		if roll <= 0:
			count = entry[0]
			break
	if room_type == MapNode.RoomType.ELITE:
		count += 1
	for i in count:
		for attempt in 30:
			var spot := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(CHEST_DISTANCE.x, CHEST_DISTANCE.y)
			if arena.is_walkable(spot, 12.0):
				_pending_chests.append(spot)
				break


func _spawn_pending_chests() -> void:
	for spot in _pending_chests:
		var chest := Chest.new()
		chest.floor_number = RunState.current_node.get_floor()
		chest.gold_multiplier = spawner.gold_multiplier_for_chests()
		chest.position = spot
		add_child(chest)
	if not _pending_chests.is_empty():
		ui.show_banner("A treasure chest appeared!" if _pending_chests.size() == 1 else "Treasure chests appeared!", 2.5)
	_pending_chests.clear()


func _place_encounter(room: MapNode) -> void:
	if room.encounter == MapNode.EncounterType.NONE:
		return
	for attempt in 40:
		var spot := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(ENCOUNTER_DISTANCE.x, ENCOUNTER_DISTANCE.y)
		if arena.is_walkable(spot, 20.0):
			encounter = Encounter.create(room.encounter)
			encounter.spawner = spawner
			encounter.floor_number = room.get_floor()
			encounter.position = spot
			add_child(encounter)
			return


func _physics_process(delta: float) -> void:
	if _room_done or player.health <= 0.0:
		return
	_elapsed += delta
	if _elapsed >= CHEST_DELAY and not _pending_chests.is_empty():
		_spawn_pending_chests()
	var event_running := is_instance_valid(encounter) and encounter.is_active()
	if room_type == MapNode.RoomType.BOSS:
		ui.set_objective("Defeat the %s" % boss.character_name if is_instance_valid(boss) else "")
		return
	_time_left -= delta
	var left := ceili(maxf(_time_left, 0.0))
	var objective := "Survive %d:%02d" % [left / 60, left % 60]
	if event_running:
		# The room waits for a running event to finish.
		objective = ("Finish the event - " if _time_left <= 0.0 else objective + "   ") + encounter.get_status_text()
	ui.set_objective(objective)
	if _time_left <= 0.0 and not event_running:
		_complete_room()


func _complete_room() -> void:
	if _room_done or player.health <= 0.0:
		return
	_room_done = true
	Sfx.play("room_clear", -3.0)
	spawner.queue_free()
	if is_instance_valid(encounter) and encounter.state != Encounter.State.DONE:
		encounter.queue_free()  # never started: it goes with the room
	for enemy in get_tree().get_nodes_in_group("enemy"):
		enemy.queue_free()
	for projectile in find_children("*", "Projectile", false, false):
		projectile.queue_free()
	# Gold left on the ground is collected for you (items you pick up yourself).
	for pickup in get_tree().get_nodes_in_group("gold_pickup"):
		pickup.collect(player)
	ui.set_objective("")

	# Only the boss on the last floor wins the run (codes can put bosses earlier).
	if room_type == MapNode.RoomType.BOSS and RunState.current_node.layer == RunState.map.size() - 1:
		ui.show_banner("The %s is dead!" % boss.character_name)
		await get_tree().create_timer(1.5).timeout
		ui.show_end_screen(true)
		return

	ui.show_banner("Room cleared!", 2.0)
	ui.set_objective("Walk into a portal (M: map)")
	_open_portals()


## One portal per room this one leads to, in an arc above the player.
func _open_portals() -> void:
	Sfx.play("portal_open", -5.0)
	var room := RunState.current_node
	var count := room.next.size()
	for i in count:
		var next: MapNode = RunState.map[room.layer + 1][room.next[i]]
		var angle := -PI / 2.0 + (i - (count - 1) / 2.0) * 0.7
		var portal := Portal.new()
		portal.room = next
		portal.position = arena.find_open_spot(player.position + Vector2.RIGHT.rotated(angle) * PORTAL_DISTANCE, 14.0)
		portal.entered.connect(_enter_portal)
		add_child(portal)


func _enter_portal(next: MapNode) -> void:
	if SceneTransition.is_busy():
		return
	Sfx.play("portal_enter", -3.0)
	# Take the player out before this scene is freed, so it survives to the next room.
	var take_player := func(): remove_child(player)
	if next.type in [MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE, MapNode.RoomType.BOSS]:
		RunState.enter_node(next)
		SceneTransition.change_scene(RunState.GAME_SCENE, take_player)
	else:
		# Events and shops happen on the map screen.
		RunState.pending_room = next
		SceneTransition.change_scene(RunState.MAP_SCENE, take_player)


## Placeholder ground: a grid, so you can see yourself move.
func _draw_ground(ground: Node2D) -> void:
	ground.draw_rect(Rect2(-GRID_EXTENT, -GRID_EXTENT, GRID_EXTENT * 2, GRID_EXTENT * 2), Color(0.16, 0.14, 0.17))
	var line_color := Color(1, 1, 1, 0.05)
	for i in range(-GRID_EXTENT, GRID_EXTENT + 1, GRID_SIZE):
		ground.draw_line(Vector2(i, -GRID_EXTENT), Vector2(i, GRID_EXTENT), line_color)
		ground.draw_line(Vector2(-GRID_EXTENT, i), Vector2(GRID_EXTENT, i), line_color)
