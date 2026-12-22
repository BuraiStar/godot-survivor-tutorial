extends Weapon
class_name TriggerSkill
## Trigger skill gems (any class), MODIFIABLE: the skill gem in the first
## socket is cast for you, for free, when the trigger's charge fills up.
## Every event (a crit, a hit, a hit on an afflicted or poisoned enemy, or
## an enemy hurting you) adds charge_per_event to the charge; at 100% it
## casts the held skill at once (no wind-up or cast animation, you keep
## moving) at the enemy involved or the nearest one, and empties.
## The slot's other supports go on the held skill. Does nothing on its own.

## "crit", "hit", "ailment", "poison" or "damaged".
var event := "crit"
## Charge per event (0.34 = 3 events fill it).
var charge_per_event := 0.34
## At least this long between casts (seconds).
const MIN_INTERVAL := 0.2
## How far it looks for an enemy when the one involved is gone.
const SEEK_RANGE := 260.0

var charge := 0.0
var _inner_weapon: Weapon
var _inner_gem: SkillGem
var _inner_level := 0
var _casts := 0
var _last_cast := -10.0


func _init() -> void:
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.TRIGGER]
	inner_skill_filter = "any"
	min_damage = 0.0
	max_damage = 0.0


func _enter_tree() -> void:
	var owner_ := get_wielder()
	if owner_ == null:
		return
	var list: Array = owner_.get_meta("trigger_skills", [])
	if not list.has(self):
		list.append(self)
	owner_.set_meta("trigger_skills", list)


func _exit_tree() -> void:
	var owner_ := get_wielder()
	if owner_ != null and owner_.has_meta("trigger_skills"):
		var list: Array = owner_.get_meta("trigger_skills")
		list.erase(self)
		if list.is_empty():
			owner_.remove_meta("trigger_skills")
	if is_instance_valid(_inner_weapon):
		_inner_weapon.queue_free()
	_inner_weapon = null
	_inner_gem = null


## One of owner's hits landed (BaseCharacter.on_hit).
static func on_owner_hit(owner_: BaseCharacter, target: BaseCharacter, crit: bool) -> void:
	var afflicted := target.ignite_time > 0.0 or target.chill_time > 0.0 or target.shock_time > 0.0 \
		or target.frozen_time > 0.0 or not target.dots.is_empty() or target.contagion_time > 0.0
	for trigger in owner_.get_meta("trigger_skills", []).duplicate():
		if not is_instance_valid(trigger):
			continue
		match trigger.event:
			"crit":
				if crit:
					trigger.add_charge(target)
			"hit":
				trigger.add_charge(target)
			"ailment":
				if afflicted:
					trigger.add_charge(target)
			"poison":
				if target.dots.has("poison"):
					trigger.add_charge(target)


## An enemy hurt owner (BaseCharacter.take_damage, real hits only).
static func on_owner_damaged(owner_: BaseCharacter) -> void:
	for trigger in owner_.get_meta("trigger_skills", []).duplicate():
		if is_instance_valid(trigger) and trigger.event == "damaged":
			trigger.add_charge(null)


func add_charge(target: BaseCharacter) -> void:
	if not is_instance_valid(_inner_weapon) or not _inner_weapon.is_inside_tree():
		return
	charge = minf(charge + charge_per_event, 1.0)
	var now := Time.get_ticks_msec() / 1000.0
	if charge < 0.999 or now - _last_cast < MIN_INTERVAL:
		return
	# Called from inside a hit: cast once that hit has finished.
	_cast.call_deferred(target)


func _cast(target: BaseCharacter) -> void:
	if charge < 0.999 or not is_instance_valid(_inner_weapon) or not _inner_weapon.is_inside_tree():
		return
	var wielder := get_wielder()
	if wielder == null or wielder.health <= 0.0:
		return
	if target == null or not is_instance_valid(target) or target.health <= 0.0:
		target = _inner_weapon.find_target()
	if target == null:
		var best_sq := SEEK_RANGE * SEEK_RANGE
		for other in wielder.get_opponents():
			var d := wielder.global_position.distance_squared_to(other.global_position)
			if d < best_sq:
				target = other
				best_sq = d
	if target == null:
		return  # keep the charge for when an enemy is near
	charge = 0.0
	_last_cast = Time.get_ticks_msec() / 1000.0
	_casts += 1
	_inner_weapon.get_damage()  # rolls the crit for skills that hit at once
	_inner_weapon.attack(target)  # free, and no cast animation
	Sfx.skill(_inner_weapon)
	var world := wielder.get_parent()
	if world != null:
		DamageNumber.spawn_text(world, wielder.global_position + Vector2(0, -26), weapon_name.trim_prefix("Cast on ") + "!",
			Color(0.75, 0.6, 1.0), 8)


func get_inner() -> SkillGem:
	var wielder := get_wielder()
	if wielder == null or not ("skill_slots" in wielder):
		return null
	for slot in wielder.skill_slots:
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
	charge = 0.0
	if inner == null:
		return
	_inner_weapon = inner.create_weapon_node()
	_inner_weapon.auto_attack = false
	_inner_weapon.weapon_name = "%s (%s)" % [inner.item_name, weapon_name]
	_inner_weapon.support_gems = _supports_for(inner)
	_inner_weapon.set_meta("gem", inner)
	get_wielder().add_child.call_deferred(_inner_weapon)


## What fills the charge, for the gem's text.
func describe_event() -> String:
	match event:
		"crit":
			return "critical strike"
		"hit":
			return "hit"
		"ailment":
			return "hit on an enemy with an ailment"
		"poison":
			return "hit on a poisoned enemy"
		"damaged":
			return "time an enemy hurts you"
	return event


## For the skill panel: "Fireball: 68% charged (3 casts)".
func describe(_character: BaseCharacter) -> String:
	var inner := get_inner()
	if inner == null:
		return "   Put a skill gem in its first socket.\n   +%d%% charge per %s." % [roundi(charge_per_event * 100), describe_event()]
	return "   %s: %d%% charged (+%d%% per %s), %d casts" % [inner.item_name, roundi(charge * 100),
		roundi(charge_per_event * 100), describe_event(), _casts]
