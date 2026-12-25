class_name SupportFx
## What the generic support effects (SupportGem.effects) do when a skill's
## hit lands: leech, culling, extra damage against some enemies, ailments,
## knockback and stuns, bursts at the target, and things that happen when
## the hit kills. Stat effects (added damage, crits, pierce...) are read by
## Weapon and ProjectileWeapon instead.
##
## Every effect is a number on the support (a share, a chance or a count);
## a skill's supports add theirs up (sum()).

## Shares of the target's life below which some effects count.
const LOW_LIFE := 0.35
## Point Blank / Far Shot: closer than / further than (pixels).
const CLOSE := 80.0
const FAR := 150.0
## Ailments supports cause.
const BLEED_SHARE := 0.6   # of the hit per second
const BLEED_TIME := 3.0
const POISON_SHARE := 0.35
const POISON_TIME := 4.0
const FREEZE_TIME := 1.0
const STUN_TIME := 0.5
const KNOCKBACK := 28.0
## Bursts at the target (Combustion, Frostburst): radius and share of the hit.
const BURST_RADIUS := 36.0
const BURST_SHARE := 0.5
## Melee Splash: enemies this close to the target take splash x the hit.
const SPLASH_RADIUS := 40.0
## Ancestral Call: other enemies this close get hit for this share.
const CALL_RADIUS := 70.0
const CALL_SHARE := 0.6
## Elemental Proliferation: ailments spread this far.
const SPREAD_RADIUS := 55.0
## Fortify: the shield it gives tops out at this share of max life.
const SHIELD_CAP := 0.25
## Timed buffs: [stat, per stack, max stacks, seconds].
const BUFFS := {
	"onslaught": [["attack_speed", 0.2], ["move_speed", 0.2], 1, 3.0],
	"rage": [["attack_speed", 0.0], ["move_speed", 0.0], 10, 3.0],
	"kill_damage": [["damage", 0.0], ["move_speed", 0.0], 5, 4.0],
	"crit_power": [["crit", 0.0], ["move_speed", 0.0], 3, 4.0],
}


## Total of one effect over a skill's supports.
static func sum(skill: Weapon, key: String) -> float:
	if skill == null:
		return 0.0
	return skill.get_support_effects().get(key, 0.0)


static func has_any(skill: Weapon) -> bool:
	return not skill.get_support_effects().is_empty()


## A hit of `skill` (wielded by `owner`) landed on `target`.
static func on_hit(owner: BaseCharacter, skill: Weapon, target: BaseCharacter, damage: float, crit: bool) -> void:
	if skill == null or not is_instance_valid(skill) or not has_any(skill):
		return
	var world := owner.get_parent()
	var type := skill.get_main_damage_type()
	var enemy := target as Enemy
	var elite := enemy != null and enemy.enemy_type >= Enemy.EnemyType.RARE
	var boss := enemy != null and enemy.enemy_type == Enemy.EnemyType.BOSS
	var alive := target.health > 0.0
	# Extra damage against some enemies: one more hit for a share of this one.
	var extra := 0.0
	if alive:
		# Only the conditions this skill's supports have are checked.
		var fx := skill.get_support_effects()
		for key: String in fx:
			if key.begins_with("vs_") and _condition_met(key, owner, target, damage, elite, boss):
				extra += fx[key]
	if extra > 0.0:
		target.take_damage(damage * extra, type, crit)
		alive = target.health > 0.0
	# Leech and shields.
	var leech := sum(skill, "life_leech") + (sum(skill, "crit_leech") if crit else 0.0)
	if leech > 0.0:
		owner.heal(damage * leech)
	var mana_leech := sum(skill, "mana_leech")
	if mana_leech > 0.0:
		owner.restore_mana(damage * mana_leech)
	var es := sum(skill, "es_leech")
	if es > 0.0 and owner.max_energy_shield > 0.0:
		owner.energy_shield = minf(owner.energy_shield + damage * es, owner.max_energy_shield)
		owner.energy_shield_changed.emit(owner.energy_shield, owner.max_energy_shield)
	var fortify := sum(skill, "hit_shield")
	if fortify > 0.0:
		owner.shield = minf(owner.shield + damage * fortify, maxf(owner.shield, owner.max_health * SHIELD_CAP))
		owner.shield_changed.emit(owner.shield)
	var rage := sum(skill, "hit_rage")
	if rage > 0.0:
		add_buff(owner, "rage", "attack_speed", rage)
	if crit and sum(skill, "crit_power") > 0.0:
		add_buff(owner, "crit_power", "crit", sum(skill, "crit_power"))
	# Culling: finish off weak enemies (not bosses).
	if alive and not boss and target.health / maxf(target.max_health, 1.0) <= sum(skill, "cull"):
		target.take_damage(target.health + 1.0, type, crit)
		alive = false
		if world != null:
			DamageNumber.spawn_text(world, target.global_position + Vector2(0, -20), "Culled", Color(1.0, 0.4, 0.3), 9)
	if alive:
		_ailments(owner, skill, target, damage, crit)
		_crowd_control(owner, skill, target)
	_area_effects(owner, skill, target, damage, crit, type)
	if not alive or target.health <= 0.0:
		_on_kill(owner, skill, target, damage, crit)


static func _condition_met(key: String, owner: BaseCharacter, target: BaseCharacter, damage: float,
		elite: bool, boss: bool) -> bool:
	match key:
		"vs_elite":
			return elite
		"vs_boss":
			return boss
		"vs_burning":
			return target.ignite_time > 0.0
		"vs_chilled":
			return target.chill_time > 0.0
		"vs_shocked":
			return target.shock_time > 0.0
		"vs_frozen":
			return target.frozen_time > 0.0
		"vs_bleeding":
			return target.dots.has("bleed")
		"vs_poisoned":
			return target.dots.has("poison")
		"vs_stunned":
			return target.stun_time > 0.0
		"vs_full_life":
			return target.health + damage >= target.max_health * 0.999
		"vs_low_life":
			return target.health <= target.max_health * LOW_LIFE
		"vs_close":
			return owner.global_position.distance_squared_to(target.global_position) <= CLOSE * CLOSE
		"vs_far":
			return owner.global_position.distance_squared_to(target.global_position) >= FAR * FAR
	return false


static func _ailments(owner: BaseCharacter, skill: Weapon, target: BaseCharacter, damage: float, crit: bool) -> void:
	var bleed := sum(skill, "bleed_chance") + (sum(skill, "crit_bleed") if crit else 0.0)
	if bleed > 0.0 and randf() < bleed:
		target.apply_dot("bleed", damage * BLEED_SHARE, BLEED_TIME)
	if sum(skill, "poison_chance") > 0.0 and randf() < sum(skill, "poison_chance"):
		target.apply_dot("poison", damage * POISON_SHARE, POISON_TIME)
	if sum(skill, "shock_add") > 0.0 and randf() < sum(skill, "shock_add"):
		target.apply_shock(Weapon.SHOCK_AMOUNT, Weapon.SHOCK_DURATION)
	if sum(skill, "chill_add") > 0.0 and randf() < sum(skill, "chill_add"):
		target.apply_chill(Weapon.CHILL_AMOUNT, Weapon.CHILL_DURATION)
	if sum(skill, "freeze_chance") > 0.0 and randf() < sum(skill, "freeze_chance") and target is Enemy \
			and (target as Enemy).enemy_type != Enemy.EnemyType.BOSS:
		target.freeze(FREEZE_TIME)
	# Elemental Proliferation: this target's elemental ailments spread.
	if sum(skill, "proliferate") > 0.0 and randf() < sum(skill, "proliferate"):
		for other in BaseCharacter.find_living_near(owner.get_tree(), owner.get_target_groups(), target.global_position, SPREAD_RADIUS):
			if other == target:
				continue
			if target.ignite_time > 0.0:
				other.apply_ignite(target.ignite_dps, target.ignite_time)
			if target.chill_time > 0.0:
				other.apply_chill(target.chill_amount, target.chill_time)
			if target.shock_time > 0.0:
				other.apply_shock(target.shock_amount, target.shock_time)


static func _crowd_control(owner: BaseCharacter, skill: Weapon, target: BaseCharacter) -> void:
	var push := sum(skill, "knockback_chance")
	if push > 0.0 and randf() < push * target.knockback_chance:
		target.apply_knockback(owner.global_position.direction_to(target.global_position), KNOCKBACK)
	var stun := sum(skill, "stun_chance")
	if stun > 0.0 and randf() < stun:
		target.apply_stun(STUN_TIME)


## Bursts and extra hits around the target.
static func _area_effects(owner: BaseCharacter, skill: Weapon, target: BaseCharacter, damage: float, crit: bool, type: int) -> void:
	var world := owner.get_parent()
	if world == null:
		return
	var at := target.global_position
	for burst in [["fire_burst", SkillTags.Tag.FIRE, Color(1.0, 0.55, 0.2)],
			["cold_burst", SkillTags.Tag.COLD, Color(0.55, 0.85, 1.0)]]:
		var chance := sum(skill, burst[0])
		if chance > 0.0 and randf() < chance:
			blast(owner, skill, at, BURST_RADIUS, damage * BURST_SHARE, burst[1], burst[2], crit)
	var arc := sum(skill, "lightning_burst")
	if arc > 0.0 and randf() < arc:
		ChainLightning.start(world, owner, target, damage * BURST_SHARE, 2, crit, skill.get_palette())
	var splash := sum(skill, "splash")
	var call := int(round(sum(skill, "call_targets")))
	if splash > 0.0 or call > 0:
		var near := BaseCharacter.find_living_near(owner.get_tree(), owner.get_target_groups(), at, maxf(SPLASH_RADIUS, CALL_RADIUS))
		var called := 0
		for other in near:
			if other == target:
				continue
			var d := other.global_position.distance_to(at)
			if splash > 0.0 and d <= SPLASH_RADIUS:
				other.take_damage(damage * splash, type, crit)
			elif called < call:
				called += 1
				other.take_damage(damage * CALL_SHARE, type, crit)


## Corpse blasts and death sparks set off in one physics frame; past it the
## rest wait for the next frames (a mass kill would otherwise set off
## dozens at once and stall the game for a moment).
const KILL_EFFECTS_PER_FRAME := 8
static var _kill_queue: Array[Callable] = []
static var _kill_frame := -1
static var _kill_count := 0
static var _flushing := false
static var _flush_call: Callable


static func _run_kill_effect(tree: SceneTree, effect: Callable) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _kill_frame:
		_kill_frame = frame
		_kill_count = 0
	if _kill_count < KILL_EFFECTS_PER_FRAME and _kill_queue.is_empty():
		_kill_count += 1
		effect.call()
		return
	_kill_queue.append(effect)
	if not _flushing:
		_flushing = true
		_flush_call = _flush_kill_effects.bind(tree)
		tree.physics_frame.connect(_flush_call)


static func _flush_kill_effects(tree: SceneTree) -> void:
	_kill_frame = Engine.get_physics_frames()
	_kill_count = 0
	while not _kill_queue.is_empty() and _kill_count < KILL_EFFECTS_PER_FRAME:
		var effect: Callable = _kill_queue.pop_front()
		_kill_count += 1
		if effect.is_valid():
			effect.call()
	if _kill_queue.is_empty():
		_flushing = false
		if tree.physics_frame.is_connected(_flush_call):
			tree.physics_frame.disconnect(_flush_call)


static func _corpse_blast(owner: BaseCharacter, at: Vector2, damage: float) -> void:
	if is_instance_valid(owner) and owner.health > 0.0:
		blast(owner, null, at, 44.0, damage, SkillTags.Tag.FIRE, Color(1.0, 0.45, 0.2), false)


static func _death_spark(owner: BaseCharacter, at: Vector2, damage: float, bounces: int, crit: bool,
		palette) -> void:
	if not is_instance_valid(owner) or owner.health <= 0.0 or owner.get_parent() == null:
		return
	# From the corpse to the enemies around it.
	var near := BaseCharacter.find_living_near(owner.get_tree(), owner.get_target_groups(), at, 160.0)
	if not near.is_empty():
		ChainLightning.start(owner.get_parent(), owner, near[0], damage, bounces, crit, palette)


static func _on_kill(owner: BaseCharacter, skill: Weapon, target: BaseCharacter, damage: float, crit: bool) -> void:
	var tree := owner.get_tree()
	var boom := sum(skill, "kill_explode")
	if boom > 0.0:
		_run_kill_effect(tree, _corpse_blast.bind(owner, target.global_position, target.max_health * boom))
	var spark := int(round(sum(skill, "kill_chain")))
	if spark > 0:
		_run_kill_effect(tree, _death_spark.bind(owner, target.global_position, damage * 0.5, spark - 1, crit,
			skill.get_palette()))
	if sum(skill, "kill_life") > 0.0:
		owner.heal(owner.max_health * sum(skill, "kill_life"))
	if sum(skill, "kill_mana") > 0.0:
		owner.restore_mana(owner.max_mana * sum(skill, "kill_mana"))
	if sum(skill, "kill_onslaught") > 0.0 and randf() < sum(skill, "kill_onslaught"):
		add_buff(owner, "onslaught", "", 0.0)
	if sum(skill, "kill_damage") > 0.0:
		add_buff(owner, "kill_damage", "damage", sum(skill, "kill_damage"))


## A blast of damage around `at` (no ailments), with a flash.
static func blast(owner: BaseCharacter, skill: Weapon, at: Vector2, radius: float, damage: float, type: int,
		colour: Color, crit: bool) -> void:
	var world := owner.get_parent()
	if world == null or damage <= 0.0:
		return
	var explosion := Explosion.new()
	explosion.delay = 0.0
	explosion.radius = radius
	explosion.damage = damage
	explosion.damage_type = type
	explosion.colour = colour
	explosion.crit = crit
	explosion.target_groups = owner.get_target_groups()
	explosion.source = owner
	explosion.skill = null  # its hits don't set off supports again
	explosion.sound = "-"
	world.add_child(explosion)
	explosion.global_position = at


# --- Timed buffs ---------------------------------------------------------------

## Adds a stack of a timed buff (BUFFS) to `owner`, amount per stack
## (onslaught: its fixed values). Refreshes the time.
static func add_buff(owner: BaseCharacter, id: String, stat: String, amount: float) -> void:
	var holder: BuffHolder = owner.get_node_or_null("SupportBuffs")
	if holder == null:
		holder = BuffHolder.new()
		holder.name = "SupportBuffs"
		owner.add_child(holder)
	holder.add(id, stat, amount)


## Keeps the support buffs on a character, taking them off when they run out.
class BuffHolder extends Node:
	## id -> {stat, amount, stacks, time}
	var buffs := {}
	## What is applied now per stat, to take it back off.
	var _applied := {"attack_speed": 0.0, "move_speed": 0.0, "damage": 0.0, "crit": 0.0}

	func add(id: String, stat: String, amount: float) -> void:
		var spec: Array = SupportFx.BUFFS[id]
		var buff: Dictionary = buffs.get(id, {"stacks": 0})
		buff["stacks"] = mini(buff["stacks"] + 1, spec[2])
		buff["time"] = spec[3]
		buff["stat"] = stat
		buff["amount"] = amount
		buffs[id] = buff
		_apply()

	func _process(delta: float) -> void:
		var changed := false
		for id in buffs.keys():
			buffs[id]["time"] -= delta
			if buffs[id]["time"] <= 0.0:
				buffs.erase(id)
				changed = true
		if changed:
			_apply()

	func _exit_tree() -> void:
		buffs.clear()
		_apply()

	func _apply() -> void:
		var owner := get_parent() as BaseCharacter
		if owner == null:
			return
		var want := {"attack_speed": 0.0, "move_speed": 0.0, "damage": 0.0, "crit": 0.0}
		for id in buffs:
			var buff: Dictionary = buffs[id]
			if id == "onslaught":
				var spec: Array = SupportFx.BUFFS[id]
				want[spec[0][0]] += spec[0][1]
				want[spec[1][0]] += spec[1][1]
			elif buff["stat"] != "":
				want[buff["stat"]] += buff["amount"] * buff["stacks"]
		# Take off what was applied, put on what's wanted.
		owner.attack_speed_multiplier *= (1.0 + want["attack_speed"]) / (1.0 + _applied["attack_speed"])
		owner.damage_multiplier *= (1.0 + want["damage"]) / (1.0 + _applied["damage"])
		owner.move_speed_bonus += want["move_speed"] - _applied["move_speed"]
		owner.crit_chance_bonus += want["crit"] - _applied["crit"]
		_applied = want
