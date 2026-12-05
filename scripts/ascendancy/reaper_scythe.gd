extends Weapon
class_name ReaperScythe
## The Reaper's attacks: a wide scythe swing at enemies next to it, or a
## dash straight through an enemy further away (hitting everything on the way).

const SWING_RANGE := 34.0
const SWING_ARC := deg_to_rad(130.0)
const DASH_RANGE := 120.0
const DASH_COOLDOWN := 3.0

var _dash_left := 0.0


func _init() -> void:
	weapon_name = "Reaper's Scythe"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	attack_range = DASH_RANGE
	attacks_per_second = 0.9


func tick(delta: float) -> void:
	_dash_left -= delta
	super(delta)


func attack(target: BaseCharacter) -> void:
	var reaper := get_wielder()
	var offset := target.global_position - reaper.global_position
	var world := reaper.get_parent()
	if offset.length() > SWING_RANGE:
		if _dash_left > 0.0:
			return
		# Dash through the target.
		_dash_left = DASH_COOLDOWN
		var end := reaper.global_position + offset.normalized() * (offset.length() + 20.0)
		for enemy in AscFx.enemies_near(get_tree(), (reaper.global_position + end) / 2.0, offset.length()):
			if Geometry2D.get_closest_point_to_segment(enemy.global_position, reaper.global_position, end) \
					.distance_to(enemy.global_position) < 14.0:
				_hit_with_roll(enemy)
		AscFx.bolt(world, reaper.global_position, end, Color(0.6, 0.3, 0.9))
		reaper.apply_knockback(offset, offset.length() + 20.0)
		return
	# Scythe swing.
	var cone := AscFx.flash(world, reaper.global_position, "cone", Color(0.75, 0.5, 1.0), SWING_RANGE + 6.0, 0.25)
	cone.target = offset
	cone.angle = SWING_ARC
	for enemy in AscFx.enemies_near(get_tree(), reaper.global_position, SWING_RANGE + 4.0):
		var to_enemy := enemy.global_position - reaper.global_position
		if to_enemy.length() < 6.0 or absf(angle_difference(offset.angle(), to_enemy.angle())) <= SWING_ARC / 2.0:
			_hit_with_roll(enemy)


func _hit_with_roll(enemy: BaseCharacter) -> void:
	hit(enemy, get_damage())
