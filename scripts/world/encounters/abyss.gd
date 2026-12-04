extends Encounter
class_name Abyss
## An Abyss (Path of Exile style). Walk up to the crack and it wakes:
## monsters crawl out of it until you've killed enough, then the crack moves
## on to a new spot, leaving a scar, and opens again. After STAGES openings it
## becomes a chest; from BOSS_FLOOR on, an Abyssal boss climbs out instead and
## drops the chest when killed. Only in rooms from MapGenerator.ABYSS_MIN_FLOOR.

const STAGES := 5
const OPEN_RADIUS := 20.0
const SPAWN_INTERVAL := 0.7
const MAX_ALIVE := 8
const SPAWN_SPREAD := 40.0
const MOVE_SPEED := 45.0
const MOVE_DISTANCE := Vector2(150, 240)
const MAGIC_CHANCE := 0.15
const BOSS_FLOOR := 6
const BOSS_HEALTH := 2.5  # times a normal unique's life
const COLOUR := Color(0.35, 0.9, 0.45)

var stage := 1
var kills := 0
var _spawned := 0
var _spawn_left := 0.0
var _moving := false
var _move_target := Vector2.ZERO
var _boss: Enemy
## Where the crack has been (world positions), drawn as a scar.
var _trail: PackedVector2Array = []
var _time := 0.0
var _label: Label


## Kills needed to move the crack on at this stage.
func kills_needed() -> int:
	return 8 + 2 * stage


func get_title() -> String:
	return "Abyss"


func get_colour() -> Color:
	return COLOUR


func get_status_text() -> String:
	if is_instance_valid(_boss):
		return "Abyss: kill the %s" % _boss.character_name
	if _moving:
		return "Abyss: the crack moves on... (%d/%d)" % [stage, STAGES]
	return "Abyss %d/%d: %d/%d kills" % [stage, STAGES, kills, kills_needed()]


func _ready() -> void:
	super()
	_label = make_label("Abyss", COLOUR.lightened(0.3), -20)
	_trail.append(global_position)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	match state:
		State.DORMANT:
			if player_distance() <= OPEN_RADIUS:
				state = State.ACTIVE
				_label.hide()
		State.ACTIVE:
			if is_instance_valid(_boss):
				return
			if _moving:
				_move(delta)
			else:
				_spawn(delta)


func _spawn(delta: float) -> void:
	_spawn_left -= delta
	# A few more than needed come out, so you're never stuck waiting.
	if _spawn_left > 0.0 or mobs.size() >= MAX_ALIVE or _spawned >= kills_needed() + 3:
		return
	_spawn_left = SPAWN_INTERVAL
	var at := global_position + Vector2(randf_range(-SPAWN_SPREAD, SPAWN_SPREAD), randf_range(-8, 8))
	if Arena.current != null:
		at = Arena.current.find_open_spot(at, 7.0)
	var type := Enemy.EnemyType.MAGIC if randf() < MAGIC_CHANCE else Enemy.EnemyType.NORMAL
	spawn_mob(at, type, Color(0.6, 1.0, 0.65), "Abyssal")
	_spawned += 1


func _on_mob_died(enemy: Enemy) -> void:
	super(enemy)
	if state != State.ACTIVE or _moving or enemy == _boss:
		return
	kills += 1
	if kills >= kills_needed():
		_next_stage()


func _next_stage() -> void:
	if stage >= STAGES:
		_final()
		return
	stage += 1
	kills = 0
	_spawned = 0
	_moving = true
	_move_target = global_position
	for attempt in 20:
		var spot := global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(MOVE_DISTANCE.x, MOVE_DISTANCE.y)
		if Arena.current == null or (Arena.current.is_walkable(spot, 16.0) and Arena.current.has_line_of_sight(global_position, spot)):
			_move_target = spot
			break


func _move(delta: float) -> void:
	global_position = global_position.move_toward(_move_target, MOVE_SPEED * delta)
	if _trail.is_empty() or _trail[-1].distance_to(global_position) > 6.0:
		_trail.append(global_position)
	if global_position.distance_to(_move_target) < 1.0:
		_moving = false


## After the last stage: a chest, or (deep enough) a boss guarding one.
func _final() -> void:
	if floor_number < BOSS_FLOOR:
		spawn_chest(global_position)
		_end()
		return
	_boss = spawn_mob(global_position, Enemy.EnemyType.UNIQUE, Color(0.5, 1.0, 0.55), "Abyssal")
	_boss.character_name = "Abyssal Lich" if randf() < 0.5 else "Abyssal Behemoth"
	_boss.max_health *= BOSS_HEALTH
	_boss.health = _boss.max_health
	_boss.died.connect(func():
		spawn_chest(_boss.global_position)
		_end())


func _end() -> void:
	finish()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 3.0)
	tween.tween_callback(queue_free)


func _draw() -> void:
	# The scar the crack left behind (in local space, it moves).
	if _trail.size() > 1:
		var points := PackedVector2Array()
		for point in _trail:
			points.append(point - global_position)
		points.append(Vector2.ZERO)
		draw_polyline(points, Color(0.05, 0.15, 0.07, 0.9), 5.0)
		draw_polyline(points, Color(COLOUR, 0.5), 1.5)
	# The crack: a jagged dark-green rift.
	var open := 1.0 if state == State.ACTIVE else 0.6
	var pulse := 1.0 + 0.2 * sin(_time * 5.0)
	draw_circle(Vector2.ZERO, 12.0 * open * pulse, Color(COLOUR, 0.15))
	var crack := PackedVector2Array([Vector2(-14, 0), Vector2(-8, -3), Vector2(-3, 2), Vector2(3, -2), Vector2(8, 3), Vector2(14, 0)])
	draw_polyline(crack, Color(0.02, 0.06, 0.03), 5.0 * open)
	draw_polyline(crack, COLOUR.lightened(0.2), 1.5)
