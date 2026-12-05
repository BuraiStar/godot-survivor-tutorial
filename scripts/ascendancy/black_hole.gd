extends Node2D
class_name BlackHole
## Pulls enemies within RADIUS towards its centre (bosses don't budge) and
## hurts them, for LIFETIME seconds. Pulled enemies never end up in walls.

const RADIUS := 90.0
const LIFETIME := 3.0
const PULL_SPEED := 70.0

var damage_per_second := 10.0
var _age := 0.0
var _tick := 0.0


func _ready() -> void:
	z_index = -1


func _physics_process(delta: float) -> void:
	_age += delta
	_tick += delta
	var arena := Arena.current
	for enemy in AscFx.enemies_near(get_tree(), global_position, RADIUS):
		var offset := global_position - enemy.global_position
		if offset.length() < 4.0:
			continue
		var step := offset.normalized() * minf(PULL_SPEED * delta * AscFx.push_distance(enemy, 1.0) / 2.2, offset.length())
		if arena == null or arena.is_walkable(enemy.global_position + step, 4.0):
			enemy.global_position += step
	if _tick >= 0.5:
		_tick -= 0.5
		AscFx.hit_area(get_tree(), global_position, RADIUS * 0.6, damage_per_second * 0.5, SkillTags.Tag.CHAOS)
	if _age >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var fade := clampf(minf(_age / 0.3, (LIFETIME - _age) / 0.4), 0.0, 1.0)
	draw_circle(Vector2.ZERO, RADIUS, Color(0.3, 0.1, 0.45, 0.12 * fade))
	for i in 3:
		var spin := _age * 4.0 + i * TAU / 3.0
		draw_arc(Vector2.ZERO, RADIUS * (0.35 + 0.2 * i), spin, spin + 2.0, 12, Color(0.6, 0.3, 0.9, 0.5 * fade), 2.0)
	draw_circle(Vector2.ZERO, 9.0, Color(0.02, 0.0, 0.05, fade))
