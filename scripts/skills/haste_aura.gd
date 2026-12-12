extends Weapon
class_name HasteAura
## Skill gem: a buff aura. While socketed you attack, cast and move faster.
## Deals no damage.

const ATTACK_SPEED_BONUS := 0.15
const MOVE_SPEED_BONUS := 0.1
## Each gem level adds this much to both bonuses.
const BONUS_PER_LEVEL := 0.005


func _init() -> void:
	weapon_name = "Haste"
	tags = [SkillTags.Tag.AURA, SkillTags.Tag.BUFF]
	attack_type = AttackType.AOE
	min_damage = 0.0
	max_damage = 0.0
	attack_range = 0.0


# The bonus is added while the gem's node is on the character, and removed
# when it's taken off (unsocketed, or its skill slot changes).
func _enter_tree() -> void:
	var wielder := get_wielder()
	if wielder != null:
		wielder.attack_speed_multiplier += _level_bonus(ATTACK_SPEED_BONUS)
		wielder.move_speed_bonus += _level_bonus(MOVE_SPEED_BONUS)


func _exit_tree() -> void:
	var wielder := get_wielder()
	if wielder != null:
		wielder.attack_speed_multiplier -= _level_bonus(ATTACK_SPEED_BONUS)
		wielder.move_speed_bonus -= _level_bonus(MOVE_SPEED_BONUS)


func _level_bonus(base: float) -> float:
	return base + BONUS_PER_LEVEL * (gem_level - 1)


func describe_gem_level() -> String:
	return "+0.5% attack and move speed"



## Never attacks.
func tick(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 24, Color(0.5, 1.0, 0.6, 0.35), 1.0)
