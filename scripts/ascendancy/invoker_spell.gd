extends Node2D
class_name InvokerSpell
## Invoker spells that stay around for a while (see Invoker):
##   "Chaos Meteor" - lands, then rolls on in direction, burning enemies it touches
##   "Tornado"      - travels in direction, hitting and lifting (holding) enemies once
##   "Cold Snap"    - stuck to target: every 0.5s freezes it and deals cold damage
##   "Ice Wall"     - a line of ice across direction: slows and chills enemies on it

var kind := "Tornado"
var source: BaseCharacter
var target: BaseCharacter
var direction := Vector2.RIGHT
var damage := 10.0
var _age := 0.0
var _tick := 0.0
var _hit: Array = []

const METEOR_FALL := 0.6
const METEOR_ROLL_TIME := 2.5
const METEOR_SPEED := 70.0
const TORNADO_SPEED := 220.0
const TORNADO_RANGE := 300.0
const COLD_SNAP_TIME := 4.0
const ICE_WALL_TIME := 5.0
const ICE_WALL_LENGTH := 110.0


func _ready() -> void:
	z_index = 2


func _physics_process(delta: float) -> void:
	_age += delta
	_tick += delta
	match kind:
		"Chaos Meteor":
			if _age > METEOR_FALL:
				global_position += direction * METEOR_SPEED * delta
				if _tick >= 0.25:
					_tick = 0.0
					for enemy in AscFx.hit_area(get_tree(), global_position, 22.0, damage, SkillTags.Tag.FIRE):
						enemy.apply_ignite(damage, 2.0)
			if _age > METEOR_FALL + METEOR_ROLL_TIME:
				queue_free()
		"Tornado":
			global_position += direction * TORNADO_SPEED * delta
			for enemy in AscFx.enemies_near(get_tree(), global_position, 20.0):
				if not _hit.has(enemy):
					_hit.append(enemy)
					enemy.take_damage(damage, SkillTags.Tag.PHYSICAL)
					enemy.apply_chill(0.95, 1.0)  # lifted: barely moves
			if _age * TORNADO_SPEED >= TORNADO_RANGE or (Arena.current != null and Arena.current.is_blocked(global_position)):
				queue_free()
		"Cold Snap":
			if not is_instance_valid(target) or target.health <= 0.0 or _age >= COLD_SNAP_TIME:
				queue_free()
				return
			global_position = target.global_position
			if _tick >= 0.5:
				_tick = 0.0
				target.take_damage(damage, SkillTags.Tag.COLD)
				target.apply_chill(0.9, 0.4)  # frozen for a moment
		"Ice Wall":
			if _tick >= 0.25:
				_tick = 0.0
				var side := direction.orthogonal()
				for enemy in AscFx.enemies_near(get_tree(), global_position, ICE_WALL_LENGTH / 2.0 + 10.0):
					var point := Geometry2D.get_closest_point_to_segment(enemy.global_position,
						global_position - side * ICE_WALL_LENGTH / 2.0, global_position + side * ICE_WALL_LENGTH / 2.0)
					if point.distance_to(enemy.global_position) < 14.0:
						enemy.apply_chill(0.6, 0.5)
						enemy.take_damage(damage, SkillTags.Tag.COLD)
			if _age >= ICE_WALL_TIME:
				queue_free()
	queue_redraw()


func _draw() -> void:
	match kind:
		"Chaos Meteor":
			if _age < METEOR_FALL:
				var t := _age / METEOR_FALL
				var from := Vector2(-60, -140) * (1.0 - t)
				draw_circle(Vector2.ZERO, 22.0 * t, Color(1.0, 0.4, 0.1, 0.15))
				draw_line(from, from + Vector2(-12, -30), Color(1.0, 0.6, 0.2, 0.5), 4.0)
				draw_circle(from, 8.0, Color(0.6, 0.2, 0.1))
			else:
				draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.4, 0.1, 0.18))
				draw_circle(Vector2.ZERO, 8.0, Color(0.5, 0.15, 0.1))
				draw_arc(Vector2.ZERO, 8.0, _age * 6.0, _age * 6.0 + 4.0, 10, Color(1.0, 0.6, 0.2), 2.0)
		"Tornado":
			for i in 4:
				var y := -4.0 - i * 5.0
				var width := 4.0 + i * 3.0
				var wobble := sin(_age * 20.0 + i) * 2.0
				draw_arc(Vector2(wobble, y), width, 0.0, TAU, 12, Color(0.85, 0.9, 1.0, 0.6), 1.5)
		"Cold Snap":
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, Color(0.6, 0.9, 1.0, 0.8), 2.0)
			for i in 6:
				var a := i * TAU / 6.0 + _age
				draw_line(Vector2.RIGHT.rotated(a) * 4.0, Vector2.RIGHT.rotated(a) * 11.0, Color(0.85, 0.95, 1.0), 1.0)
		"Ice Wall":
			var side := direction.orthogonal()
			var fade := clampf((ICE_WALL_TIME - _age) / 0.5, 0.0, 1.0)
			for i in 9:
				var spot := side * ICE_WALL_LENGTH * (i / 8.0 - 0.5)
				draw_rect(Rect2(spot - Vector2(6, 9), Vector2(12, 12)), Color(0.65, 0.85, 1.0, 0.75 * fade))
				draw_rect(Rect2(spot - Vector2(6, 9), Vector2(12, 12)), Color(0.9, 0.97, 1.0, fade), false, 1.0)
