extends Node2D
class_name SparkBolt
## One spark from the Spark skill. Moves slowly from point to point: after
## every TURN_DISTANCE (a bit random) it picks a new heading within
## MAX_TURN of its original direction, so it wanders but keeps going the
## same general way. Hits each enemy once, bounces off walls, lasts LIFETIME.

const LIFETIME := 2.4
const TURN_DISTANCE := Vector2(14.0, 26.0)
const MAX_TURN := 1.0  # radians either side of the first direction
const TRAIL_POINTS := 6

var direction := Vector2.RIGHT
## Chain Lightning support: jumps from each enemy hit (0 = none).
## The skill that made it (supports react to its hits).
var skill: Weapon
var chain_bounces := 0
var chain_damage_share := 0.5
## Alt colour (SkillPalette) for its chains; null = original.
var palette: SkillPalette
var speed := 95.0
var damage := 0.0
var crit := false
var elements: Array = []
var damage_type: int = SkillTags.Tag.LIGHTNING
var target_groups: Array = ["enemy"]
var hit_radius := 7.0
var colour := Color(0.6, 0.85, 1.0)
var source: BaseCharacter
## Animated look (one of the spark sheets); empty = the drawn crackle.
var frames: Array[Texture2D] = []
var frames_per_second := 12.0
var sprite_scale := 0.75

var _heading := Vector2.RIGHT  # the general direction it wanders around
var _until_turn := 0.0
var _age := 0.0
var _trail: Array[Vector2] = []
var _already_hit: Array = []


func _ready() -> void:
	_heading = direction
	_until_turn = randf_range(TURN_DISTANCE.x, TURN_DISTANCE.y)
	Lighting.attach_glow(self, colour, 35.0)


func _physics_process(delta: float) -> void:
	if _trail.is_empty():
		_trail.append(global_position)  # where it really starts
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var step := speed * delta
	var next := global_position + direction * step
	# Walls: bounce back the way it came (a little randomly).
	if Arena.current != null and Arena.current.is_blocked(next):
		_heading = -_heading.rotated(randf_range(-0.6, 0.6))
		direction = _heading
		_mark_node()
		return
	global_position = next
	_until_turn -= step
	if _until_turn <= 0.0:
		_mark_node()
		direction = _heading.rotated(randf_range(-MAX_TURN, MAX_TURN))
		_until_turn = randf_range(TURN_DISTANCE.x, TURN_DISTANCE.y)
	for target in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, hit_radius):
		if _already_hit.has(target):
			continue
		_already_hit.append(target)
		target.take_damage(damage, damage_type, crit)
		Weapon.apply_ailments(target, damage, elements, crit)
		if chain_bounces > 0 and is_instance_valid(source):
			ChainLightning.start(get_parent(), source, target, damage * chain_damage_share, chain_bounces, crit, palette)
		if is_instance_valid(source) and source.health > 0.0:
			source.on_hit(target, damage, skill if is_instance_valid(skill) else null, crit)
	queue_redraw()


## Remembers a corner of its path (drawn as a fading zig-zag trail).
func _mark_node() -> void:
	_trail.append(global_position)
	if _trail.size() > TRAIL_POINTS:
		_trail.pop_front()


func _draw() -> void:
	var fade := clampf((LIFETIME - _age) / 0.4, 0.0, 1.0)
	if _trail.is_empty():
		return
	var points := PackedVector2Array()
	for point in _trail:
		points.append(point - global_position)
	points.append(Vector2.ZERO)
	for i in range(points.size() - 1):
		var a := float(i + 1) / points.size()
		draw_line(points[i], points[i + 1], Color(colour, 0.5 * a * fade), 1.0)
	if not frames.is_empty():
		var frame := frames[int(_age * frames_per_second) % frames.size()]
		draw_set_transform(Vector2.ZERO, direction.angle(), Vector2.ONE * sprite_scale)
		draw_texture(frame, -frame.get_size() / 2.0, Color(1, 1, 1, fade))
		draw_set_transform(Vector2.ZERO)
		return
	# Crackling core: a few tiny random arcs around a bright dot.
	for i in 3:
		var tip := Vector2(randf_range(-5, 5), randf_range(-5, 5))
		draw_line(Vector2.ZERO, tip, Color(colour, 0.8 * fade), 1.0)
	draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, fade))
	draw_circle(Vector2.ZERO, 4.0, Color(colour, 0.35 * fade))
