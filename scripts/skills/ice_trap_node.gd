extends Node2D
class_name IceTrapNode
## One thrown ice trap (see IceTrap): flies in a short arc, then lies on the
## ground glowing until an enemy steps within TRIGGER_RADIUS; it flashes for
## TRIGGER_DELAY and the skill's frost explosion goes off here.

const THROW_TIME := 0.25

var skill: IceTrap
var thrown_from := Vector2.ZERO
var _frames: Array = []
var _fps := 8.0
var _age := 0.0
var _triggered_at := -1.0
var _landing := Vector2.ZERO


func _ready() -> void:
	z_index = -1  # under characters
	_landing = position
	var look := HeroAnimator.sheet_frames(IceTrap.TRAP_SHEET)
	_frames = look["frames"]
	_fps = look["fps"]
	if skill != null:
		SkillPalette.apply(self, skill.get_palette())


func _physics_process(delta: float) -> void:
	_age += delta
	if not is_instance_valid(skill):
		queue_free()
		return
	if _age < THROW_TIME:
		var t := _age / THROW_TIME
		position = thrown_from.lerp(_landing, t) + Vector2(0, -30.0 * sin(PI * t))
	else:
		position = _landing
		if _triggered_at < 0.0:
			if _age > IceTrap.TRAP_LIFETIME:
				queue_free()
				return
			for enemy in BaseCharacter.find_living(get_tree(), skill.get_wielder().get_target_groups()):
				if enemy.global_position.distance_to(global_position) <= IceTrap.TRIGGER_RADIUS:
					_triggered_at = _age
					break
		elif _age - _triggered_at >= IceTrap.TRIGGER_DELAY:
			skill.detonate(global_position, get_parent())
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if _frames.is_empty():
		return
	var frame: Texture2D = _frames[int(_age * _fps) % _frames.size()]
	var size := frame.get_size() * 0.6
	var tint := Color.WHITE
	if _triggered_at >= 0.0:
		# Cracking: flashes faster and faster, and swells a little.
		var t := (_age - _triggered_at) / IceTrap.TRIGGER_DELAY
		tint = Color(1.6, 1.6, 1.8) if int(t * t * 12.0) % 2 == 0 else Color.WHITE
		size *= 1.0 + 0.25 * t
	draw_texture_rect(frame, Rect2(-size / 2.0, size), false, tint)
