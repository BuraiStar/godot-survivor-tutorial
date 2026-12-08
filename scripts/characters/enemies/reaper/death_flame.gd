extends Node2D
class_name DeathFlame
## The Reaper's pillar of green death flame: a red warning circle on the
## floor first (WARNING seconds to step out), then green fire erupts from
## the ground and burns whoever stands in the circle (once).

const SHEET := "res://assets/vfx/death_flame_pillar.json"
const COLOUR := Color(0.35, 1.0, 0.45)
## The flame art: 32x64 frames whose base is 55 pixels down.
const ART_BASE_Y := 55.0
const ART_SIZE := Vector2(32, 64)

var radius := 16.0
var warning := 0.9
var damage := 10.0
var _time := 0.0
var _erupted := false


static func spawn(world: Node, at: Vector2, radius_: float, warning_: float, damage_: float) -> DeathFlame:
	var flame := DeathFlame.new()
	flame.radius = radius_
	flame.warning = warning_
	flame.damage = damage_
	flame.position = at
	flame.z_index = -1
	world.add_child(flame)
	return flame


func _process(delta: float) -> void:
	_time += delta
	if not _erupted and _time >= warning:
		_erupt()
	if _time >= warning + 0.2:
		queue_free()
	queue_redraw()


func _erupt() -> void:
	_erupted = true
	var world := get_parent()
	var sheet := HeroAnimator.sheet_frames(SHEET)
	var scale_ := radius * 2.0 / 22.0  # the fire is about 22 pixels wide
	# VfxBurst draws centred: lift it so the flame's base sits on the circle.
	VfxBurst.spawn(world, global_position - Vector2(0, (ART_BASE_Y - ART_SIZE.y / 2.0) * scale_), sheet["frames"], 14.0, scale_)
	Lighting.flash(world, global_position, COLOUR, radius * 5.0, 0.4)
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if global_position.distance_to(target.global_position) <= radius + 4.0:
			target.is_ground_damage = true
			target.take_damage(damage, SkillTags.Tag.CHAOS)
			target.is_ground_damage = false


func _draw() -> void:
	if _erupted:
		return
	var progress := clampf(_time / warning, 0.0, 1.0)
	var red := Telegraph.COLOUR
	draw_circle(Vector2.ZERO, radius, Color(red, 0.15))
	draw_circle(Vector2.ZERO, radius * progress, Color(red, 0.35))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(red, 0.9), 1.5)
