extends Weapon
class_name TotemSkill
## Totem Maker's skill (MODIFIABLE): keeps totems standing near you. Each
## totem uses the spell or melee skill in the first socket, with this slot's
## other supports (Minion supports make totems tougher / stronger).
## A totem you walk LEAVE_DISTANCE away from crumbles and rises again
## SPAWN_DISTANCE from you, on open ground. Killed totems come back after
## RESPAWN_TIME. Their skills cost you a share of the mana.
## God Totem Emperor: +4 totems, cheaper, stronger while you're near them.

const SPAWN_DISTANCE := 50.0
const LEAVE_DISTANCE := 100.0
const RESPAWN_TIME := 2.0
const LIFE_SHARE := 0.35
const DAMAGE_SHARE := 0.6
const MANA_SHARE := 0.5
const EMPEROR_MANA_SHARE := 0.2
const EMPEROR_EXTRA := 4
const EMPEROR_NEAR_DAMAGE := 1.4

var base_count := 2
var look := "totem"

var _totems: Array = []        # Ally or null, per totem
var _respawn_left: Array = []  # seconds, per totem
var _signature := ""


func _init() -> void:
	weapon_name = "Ancestral Totems"
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.MINION]
	inner_skill_filter = "spell_or_melee"
	min_damage = 0.0
	max_damage = 0.0


func get_count() -> int:
	var wielder := get_wielder()
	if look == "totem" and wielder != null and wielder.has_ascendancy("totem_emperor"):
		return base_count + EMPEROR_EXTRA
	return base_count


func get_inner() -> SkillGem:
	for slot in get_wielder().skill_slots:
		if slot.weapon_node == self:
			return slot.support_gems[0] as SkillGem
	return null


## Supports in the other sockets that work with the held skill.
func get_inner_supports(inner: SkillGem) -> Array[SupportGem]:
	var result: Array[SupportGem] = []
	for gem in support_gems:
		if gem.can_support(inner.get_tags()):
			result.append(gem)
	return result


func tick(delta: float) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var inner := get_inner()
	# Gem, level or supports changed: raise new totems.
	var signature := "" if inner == null else "%s:%d:%s" % [inner.get_instance_id(), inner.gem_level,
		support_gems.map(func(g): return g.get_instance_id())]
	if signature != _signature:
		_signature = signature
		clear()
	if inner == null:
		return
	var count := get_count()
	_totems.resize(count)
	_respawn_left.resize(count)
	for i in count:
		var totem = _totems[i]
		if totem != null and (not is_instance_valid(totem) or totem.health <= 0.0 or totem.get_parent() != wielder.get_parent()):
			# Killed (or left behind in another room).
			_totems[i] = null
			_respawn_left[i] = RESPAWN_TIME if is_instance_valid(totem) and totem.health <= 0.0 else 0.0
			totem = null
		if totem != null and totem.global_position.distance_to(wielder.global_position) > LEAVE_DISTANCE:
			_crumble(totem)
			_totems[i] = null
			_respawn_left[i] = 0.0
			totem = null
		if totem == null:
			_respawn_left[i] = maxf((_respawn_left[i] if _respawn_left[i] != null else 0.0) - delta, 0.0)
			if _respawn_left[i] <= 0.0:
				_totems[i] = _raise(i, count, inner)
				Sfx.skill(self)


func _raise(index: int, count: int, inner: SkillGem) -> Ally:
	var wielder := get_wielder()
	var direction := Vector2.RIGHT.rotated(TAU * index / count + randf_range(-0.3, 0.3))
	var totem := Ally.new()
	totem.character_name = weapon_name.trim_suffix("s")
	totem.look = look
	totem.owner_character = wielder
	totem.move_mode = Ally.Move.STILL
	totem.position = AscFx.find_spot(wielder.position, direction, SPAWN_DISTANCE)
	var emperor := look == "totem" and wielder.has_ascendancy("totem_emperor")
	totem.mana_share = 0.0 if look != "totem" else (EMPEROR_MANA_SHARE if emperor else MANA_SHARE)
	totem.near_owner_damage = EMPEROR_NEAR_DAMAGE if emperor else 1.0
	totem.max_health = maxf(wielder.max_health * LIFE_SHARE * _support_product("minion_life_multiplier"), 10.0)
	totem.damage_multiplier = wielder.damage_multiplier * DAMAGE_SHARE * _support_product("minion_damage_multiplier")
	totem.tag_damage_bonus = wielder.tag_damage_bonus.duplicate()
	totem.attack_speed_multiplier = wielder.attack_speed_multiplier
	totem.crit_chance_bonus = wielder.crit_chance_bonus
	totem.attack_range_multiplier = wielder.attack_range_multiplier
	totem.attack_size_multiplier = wielder.attack_size_multiplier
	totem.bar_colour = Color(1.0, 0.75, 0.35) if look == "totem" else Color(0.75, 0.9, 1.0)
	wielder.get_parent().add_child(totem)
	totem.copy_weapons_from(wielder)
	totem.use_skill(inner, get_inner_supports(inner))
	AscFx.flash(wielder.get_parent(), totem.global_position, "ring", Color(1.0, 0.8, 0.4), 14.0, 0.3)
	return totem


func _crumble(totem: Ally) -> void:
	if totem.get_parent() != null:
		AscFx.flash(totem.get_parent(), totem.global_position, "implode", Color(0.7, 0.55, 0.35), 12.0, 0.25)
	totem.queue_free()


## Removes every totem (the gem changed, or the skill was taken out).
func clear() -> void:
	for totem in _totems:
		if totem != null and is_instance_valid(totem):
			totem.queue_free()
	_totems.clear()
	_respawn_left.clear()


func _exit_tree() -> void:
	clear()


func get_living_count() -> int:
	return _totems.filter(func(t): return t != null and is_instance_valid(t) and t.health > 0.0).size()


## For the Skill Gems panel.
func describe(_character: BaseCharacter) -> String:
	var inner := get_inner() if get_wielder() != null else null
	if inner == null:
		return "   (put a skill gem in the first socket)"
	return "   %d/%d %ss using %s" % [get_living_count(), get_count(), look, inner.item_name]
