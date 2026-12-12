extends Encounter
class_name Breach
## A Breach (Path of Exile style). Walk up to the hand and it opens: a purple
## circle grows outwards and breach monsters climb in from its edge. They
## can't leave the circle. The breach closes when its timer runs out; every
## breach monster you kill adds time, up to MAX_EXTRA_TIME in total. Close it
## having killed CHEST_KILLS monsters and it leaves a chest.

const START_TIME := 15.0
const TIME_PER_KILL := 1.0
const MAX_EXTRA_TIME := 25.0
const MAX_RADIUS := 170.0
const GROW_SPEED := 35.0  # pixels per second
const SPAWN_INTERVAL := 0.5
const MAX_ALIVE := 35
const MAGIC_CHANCE := 0.2
const CHEST_KILLS := 15
const OPEN_RADIUS := 16.0
const COLOUR := Color(0.7, 0.35, 1.0)

var radius := 0.0
var time_left := START_TIME
var extra_time := 0.0
var kills := 0
var _spawn_left := 0.0
var _time := 0.0
var _label: Label


func get_title() -> String:
	return "Breach"


func get_colour() -> Color:
	return COLOUR


func get_status_text() -> String:
	return "Breach: %ds  (%d kills)" % [ceili(time_left), kills]


func _ready() -> void:
	super()
	_label = make_label("Breach", COLOUR.lightened(0.4), -22)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	match state:
		State.DORMANT:
			if player_distance() <= OPEN_RADIUS:
				state = State.ACTIVE
				_label.hide()
		State.ACTIVE:
			_update_active(delta)


func _update_active(delta: float) -> void:
	radius = minf(radius + GROW_SPEED * delta, MAX_RADIUS)
	time_left -= delta
	if time_left <= 0.0:
		_close()
		return
	_spawn_left -= delta
	if _spawn_left <= 0.0 and mobs.size() < MAX_ALIVE and radius > 30.0:
		_spawn_left = SPAWN_INTERVAL
		var at := open_spot_on_ring(global_position, radius - 4.0)
		if at != Vector2.INF:
			var type := Enemy.EnemyType.MAGIC if randf() < MAGIC_CHANCE else Enemy.EnemyType.NORMAL
			spawn_mob(at, type, Color(0.85, 0.6, 1.2), "Breach")
	# Breach monsters can't leave the circle (Enemy keeps itself inside).
	for enemy in mobs:
		if is_instance_valid(enemy):
			enemy.leash_centre = global_position
			enemy.leash_radius = radius
			var offset := enemy.global_position - global_position
			if offset.length() > radius:
				enemy.global_position = global_position + offset.limit_length(radius)


func _on_mob_died(enemy: Enemy) -> void:
	super(enemy)
	if state != State.ACTIVE:
		return
	kills += 1
	var gain := minf(TIME_PER_KILL, MAX_EXTRA_TIME - extra_time)
	extra_time += gain
	time_left += gain


func _close() -> void:
	clear_mobs()
	if kills >= CHEST_KILLS:
		spawn_chest(global_position)
	finish()
	var tween := create_tween()
	tween.tween_property(self, "radius", 0.0, 0.6)
	tween.tween_callback(queue_free)


func _draw() -> void:
	if state != State.DORMANT and radius > 0.0:
		draw_circle(Vector2.ZERO, radius, Color(COLOUR, 0.12))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(COLOUR.lightened(0.3), 0.9), 2.0)
		# Wisps along the edge.
		for i in 12:
			var angle := TAU * i / 12.0 + _time * 0.6
			draw_circle(Vector2.RIGHT.rotated(angle) * radius, 2.0, Color(COLOUR.lightened(0.5), 0.8))
	if state != State.DONE:
		# The breach hand: a glowing purple core with clawed fingers.
		var pulse := 1.0 + 0.15 * sin(_time * 4.0)
		draw_circle(Vector2.ZERO, 8.0 * pulse, Color(COLOUR, 0.25))
		draw_circle(Vector2.ZERO, 4.0, COLOUR.lightened(0.2))
		for i in 5:
			var angle := -PI / 2.0 + (i - 2) * 0.35
			draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(angle) * 9.0, COLOUR.lightened(0.4), 1.5)
