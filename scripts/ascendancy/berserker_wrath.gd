extends Weapon
class_name BerserkerWrath
## Berserker (MODIFIABLE): when an enemy hits you (not burning / bleeding,
## not floor damage), TRIGGER_CHANCE to use the skill in the first socket at
## the nearest enemy, for free. Any skill except auras fits.

const TRIGGER_CHANCE := 0.05

var _inner_weapon: Weapon
var _inner_gem: SkillGem
var _inner_level := 0
var _triggers := 0


func _init() -> void:
	weapon_name = "Berserker's Wrath"
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.TRIGGER]
	inner_skill_filter = "any"
	min_damage = 0.0
	max_damage = 0.0


func get_inner() -> SkillGem:
	for slot in get_wielder().skill_slots:
		if slot.weapon_node == self:
			return slot.support_gems[0] as SkillGem
	return null


func tick(_delta: float) -> void:
	var inner := get_inner()
	if inner != _inner_gem or (inner != null and inner.gem_level != _inner_level):
		_rebuild(inner)
	elif _inner_weapon != null:
		_inner_weapon.support_gems = _supports_for(inner)


func _supports_for(inner: SkillGem) -> Array[SupportGem]:
	var result: Array[SupportGem] = []
	for gem in support_gems:
		if gem.can_support(inner.get_tags()):
			result.append(gem)
	return result


## The held skill's node lives on you, but never fires on its own.
func _rebuild(inner: SkillGem) -> void:
	if is_instance_valid(_inner_weapon):
		_inner_weapon.queue_free()
	_inner_weapon = null
	_inner_gem = inner
	_inner_level = inner.gem_level if inner != null else 0
	if inner == null:
		return
	_inner_weapon = inner.create_weapon_node()
	_inner_weapon.auto_attack = false
	_inner_weapon.support_gems = _supports_for(inner)
	get_wielder().add_child.call_deferred(_inner_weapon)


## Called by the Ascendancy when an enemy hits you. force skips the roll.
func on_wielder_hit(force: bool = false) -> bool:
	if not is_instance_valid(_inner_weapon) or not _inner_weapon.is_inside_tree():
		return false
	if not force and randf() >= TRIGGER_CHANCE:
		return false
	var target := _inner_weapon.find_target()
	if target == null:
		var wielder := get_wielder()
		for enemy in AscFx.enemies_near(get_tree(), wielder.global_position, 250.0):
			target = enemy
			break
	if target == null:
		return false
	_inner_weapon.get_damage()  # rolls crit for instant hits
	_inner_weapon.attack(target)  # free: no mana spent
	_triggers += 1
	var world := get_wielder().get_parent()
	if world != null:
		DamageNumber.spawn_text(world, get_wielder().global_position, "Wrath!", Color(1.0, 0.35, 0.3), 10)
	return true


## Taken out (or you left the room): the held skill's node goes too and is
## made again next tick.
func _exit_tree() -> void:
	if is_instance_valid(_inner_weapon):
		_inner_weapon.queue_free()
	_inner_weapon = null
	_inner_gem = null


func describe(_character: BaseCharacter) -> String:
	var inner := get_inner() if get_wielder() != null else null
	if inner == null:
		return "   (put a skill gem in the first socket)"
	return "   %d%% when hit: %s for free (%d so far)" % [roundi(TRIGGER_CHANCE * 100), inner.item_name, _triggers]
