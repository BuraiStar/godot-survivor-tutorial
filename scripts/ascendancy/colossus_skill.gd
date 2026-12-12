extends Weapon
class_name ColossusSkill
## Divinity Sculptor: a giant statue that follows you, lagging behind (the
## further away, the faster it catches up, stopping about 10 pixels from
## you). It never dies or respawns. Every few seconds it sweeps a burning
## laser across an arc in front of it, dealing heavy damage.
## Supports that fit spells (Brutality, Searing Heat...) make it stronger.

const SWEEP_RANGE := 170.0

var _colossus: Colossus


func _init() -> void:
	weapon_name = "Colossus"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	attack_type = AttackType.SPELL
	min_damage = 22.0
	max_damage = 34.0
	attack_range = SWEEP_RANGE
	attacks_per_second = 0.38  # slow, heavy sweeps


## Heavier as you level up (the skill itself can't be levelled).
func get_damage() -> float:
	return super() * (1.0 + 0.12 * get_wielder().level)


func get_damage_range() -> Vector2:
	return super() * (1.0 + 0.12 * get_wielder().level)


func tick(delta: float) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	if not is_instance_valid(_colossus) or _colossus.get_parent() != wielder.get_parent():
		# New room: it arrives with you.
		_colossus = Colossus.new()
		_colossus.skill = self
		_colossus.position = wielder.position + Vector2(-20, -10)
		wielder.get_parent().add_child(_colossus)
	super(delta)


## Targets are found from the colossus, not from you.
func find_target() -> BaseCharacter:
	if not is_instance_valid(_colossus):
		return null
	var best: BaseCharacter = null
	var best_distance := get_attack_range()
	for enemy in AscFx.enemies_near(get_tree(), _colossus.global_position, get_attack_range()):
		var distance := enemy.global_position.distance_to(_colossus.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func attack(target: BaseCharacter) -> void:
	_colossus.sweep(target.global_position)


func _exit_tree() -> void:
	if is_instance_valid(_colossus):
		_colossus.queue_free()


func describe(_character: BaseCharacter) -> String:
	var damage := get_damage_range()
	return "   Laser sweep %d-%d dmg every %.1fs" % [damage.x, damage.y, 1.0 / get_attacks_per_second()]
