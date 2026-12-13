extends Ally
class_name IcePillar
## An ice pillar from the Ice Pillar skill: rises out of the ground (its
## sheet plays once, then holds the last frame) and stands as an obstacle:
## it's on the wall collision layer, so enemies (and you) walk around it,
## and enemies don't target it (it's not in "ally"). You can hit it (group
## "breakable"); when you break it, it shatters (IcePillarSkill.shatter).
## Melts away quietly when time_left runs out.

const BODY_RADIUS := 7.0

var skill: IcePillarSkill
var _frames: Array = []
var _fps := 12.0
var _broken := false


func _ready() -> void:
	var look := HeroAnimator.sheet_frames(IcePillarSkill.PILLAR_SHEET)
	_frames = look["frames"]
	_fps = look["fps"]
	if skill != null:
		SkillPalette.apply(self, skill.get_palette())
	move_mode = Move.STILL
	bar_colour = IceFx.FROST
	super()
	remove_from_group("ally")
	add_to_group("breakable")
	collision_layer = 1 << 0  # an obstacle, like the arena's rocks
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY_RADIUS
	shape.shape = circle
	add_child(shape)


func character_update(delta: float) -> void:
	# Melting (time ran out) is quiet: no shatter.
	if time_left > 0.0 and time_left - delta <= 0.0:
		if get_parent() != null:
			AscFx.flash(get_parent(), global_position, "implode", IceFx.FROST, 10.0, 0.3)
		_broken = true
		queue_free()
		return
	super(delta)


func die() -> void:
	if _broken:
		return
	_broken = true
	Sfx.play_at("imp_ice_shatter", global_position, -2.0)
	if is_instance_valid(skill) and get_parent() != null:
		skill.shatter(global_position, get_parent())
	super()


func _draw() -> void:
	if not _frames.is_empty():
		var frame: Texture2D = _frames[mini(int(_time * _fps), _frames.size() - 1)]
		var size := frame.get_size() * 0.75
		# Bottom of the pillar on the ground (a little below its centre).
		draw_texture_rect(frame, Rect2(Vector2(-size.x / 2.0, 6.0 - size.y), size), false)
	super()
