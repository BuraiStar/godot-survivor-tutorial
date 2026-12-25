extends Node2D
class_name Weapon
## Base class for weapons and attack skills.
## Add it as a direct child of a BaseCharacter; the character calls tick() every frame.
## Subclasses override attack() for their own behaviour (projectiles, AoE, ...).

# AOE is reserved for later; no weapon uses it yet.
enum AttackType { MELEE, RANGED, AOE, SPELL }

@export var weapon_name: String = "Weapon"
@export var attack_type: AttackType = AttackType.MELEE
## What this skill/weapon is (melee, fire, aura...). Support gems check these.
@export var tags: Array[SkillTags.Tag] = []
## Each hit rolls a random damage between min and max.
@export var min_damage: float = 8.0
@export var max_damage: float = 12.0
## How far away a target can be (in pixels).
@export var attack_range: float = 50.0
## Size of the attack itself: AoE radius, projectile scale, swing arc, ...
## Not used by the default instant hit; subclasses use get_attack_size().
@export var attack_size: float = 1.0
## How many attacks per second. 2.0 = one attack every 0.5 seconds.
@export var attacks_per_second: float = 1.0
## Mana spent per attack. 0 = free.
@export var mana_cost: float = 0.0
## Projectiles fired per attack (bows, spells). Melee weapons ignore it.
@export var projectile_count: int = 1

@export_group("Critical strikes")
## Chance for a hit to be a critical strike (0.05 = 5%).
@export var crit_chance: float = 0.05
## Critical strikes deal this much damage (1.5 = +50%).
@export var crit_multiplier: float = 1.5

@export_group("Skill")
## Skills only: the skill needs one of these weapons equipped. Empty = no need.
@export var required_weapon_types: Array[Item.WeaponType] = []
## Attack skills: take damage and attack speed from the equipped weapon
## (one of required_weapon_types) instead of min/max_damage/attacks_per_second.
@export var uses_weapon_damage: bool = false
## Attack skills: share of the weapon's damage dealt (1.6 = 160%).
@export var damage_effectiveness: float = 1.0
## Attack skills: share of the weapon's attack speed (0.75 = 75%).
@export var weapon_speed_multiplier: float = 1.0

## Flat elemental damage added to every hit (from item affixes). Attack skills
## that use this weapon get it too. Makes hits fire / cold / lightning hits.
var added_fire_damage := 0.0
var added_cold_damage := 0.0
var added_lightning_damage := 0.0

## Elemental ailments from hits with that element:
##   Fire: chance to ignite (burn for a share of the hit per second).
##   Cold: always chills (slows).
##   Lightning: chance to shock (takes more damage).
## Critical strikes always ignite and shock.
const IGNITE_CHANCE := 0.25
const IGNITE_DPS := 0.4
const IGNITE_DURATION := 3.0
const CHILL_AMOUNT := 0.3
const CHILL_DURATION := 2.0
const SHOCK_CHANCE := 0.25
const SHOCK_AMOUNT := 0.2
const SHOCK_DURATION := 3.0

## Skill gems: the gem's level (1-20, see SkillGem), set before the node is
## added. Every level adds DAMAGE_PER_GEM_LEVEL damage; skills can add more
## in apply_gem_level() (e.g. Burning Arrow burns harder).
var gem_level := 1
const DAMAGE_PER_GEM_LEVEL := 0.06
## Fire hits: chance to ignite and the burn's strength (gem levels raise them).
var ignite_chance := IGNITE_CHANCE
var ignite_dps := IGNITE_DPS

## false = the wielder doesn't fire it on its own (a clone's copy of your
## weapon, kept only so its attack skills can use the weapon's damage).
var auto_attack := true

## Weapons only: what kind of weapon this is (set from the item).
var weapon_type: Item.WeaponType = Item.WeaponType.NONE

## MODIFIABLE skills: which skill gems their first socket takes:
##   "mana"           - skills that cost mana (Mirror Arrow, Berserker)
##   "spell_or_melee" - spells or melee skills, not auras (totems)
##   "aura"           - auras only (Aura Statue)
##   "direct_arrow"   - bow projectiles shot straight, not AERIAL (Cyclone Shot)
var inner_skill_filter := "mana"
## Only Minion supports fit (summoning skills).
var minion_supports_only := false

## Cast animation (a tag of the wielder's sprite sheet, e.g. "volley_k4"):
## the wielder plays it, standing still, and the skill only goes off on the
## tag's "release" frame (BaseCharacter.begin_cast). Characters without that
## animation use the skill at once. "" = no cast animation.
var cast_animation := ""

## Plays out in full: once used, the wielder's other skills and attacks
## (not auras) wait until it has finished (its animation, plus
## get_play_out_time(), e.g. Leap Slam's leap), and no hurt animation cuts it
## off. Only skills with a HIGHER skill_priority can go off meanwhile.
var plays_out_in_full := false
## Ranks skills against one playing out in full (see above). Default 0.
var skill_priority := 0


## The animation the wielder plays when this skill attacks (if its sheet
## has it; else "attack"). Leap Slam uses "leap".
var attack_animation := "attack"

## How fast this skill's animation plays (cast animations like Quake's
## uppercut, and the attack animation). 1.5 = 50% faster. Attack speed
## bonuses (from you, your ascendancy and supports) speed it up on top.
var animation_speed := 1.0


func get_animation_speed() -> float:
	var speed := animation_speed * _support_product("attack_speed_multiplier")
	var wielder := get_wielder()
	if wielder != null:
		speed *= wielder.attack_speed_multiplier * wielder.get_conditional_attack_speed_multiplier()
	return maxf(speed, 0.05)


## Seconds the skill keeps going after it is used, besides its animation
## (for plays_out_in_full). Default: none.
func get_play_out_time() -> float:
	return 0.0


## Support gems linked to this weapon (only for skills from skill gems).
var support_gems: Array[SupportGem] = []:
	set(value):
		# (held skills get theirs re-set every tick: only a real change counts)
		if value != support_gems:
			_fx_ready = false
		support_gems = value

## The supports' generic effects added up, and their multipliers multiplied,
## worked out once per change of supports (hits ask for them constantly).
var _fx := {}
var _fx_products := {}
var _fx_ready := false

var _cooldown_left: float = 0.0
## Whether the last get_damage() roll was a critical strike.
var _last_roll_crit := false


## Damage multiplier from the gem's level.
func get_gem_level_multiplier() -> float:
	return 1.0 + DAMAGE_PER_GEM_LEVEL * (gem_level - 1)


## Called once after gem_level is set (SkillGem.create_weapon_node).
## Override for level effects other than damage.
func apply_gem_level() -> void:
	pass


## For the gem's tooltip: what each level gives.
func describe_gem_level() -> String:
	return "+%d%% damage" % roundi(DAMAGE_PER_GEM_LEVEL * 100)


## Everything that multiplies this weapon's damage besides supports: the
## wielder's damage, its bonus for this skill's tags (e.g. Witch spell
## damage from the Ascension tree), and the gem level.
func get_total_damage_multiplier() -> float:
	var wielder := get_wielder()
	return wielder.damage_multiplier * wielder.get_tag_damage_multiplier(tags) \
		* wielder.get_conditional_damage_multiplier(self) \
		* get_gem_level_multiplier() * _support_product("damage_multiplier") \
		* (1.0 + get_added_damage_share())


## Added damage supports (Added Fire Damage...): extra damage on every hit
## as a share of it.
func get_added_damage_share() -> float:
	return get_support_effects().get("_added", 0.0)


## Total of a generic support effect (SupportGem.effects) on this skill.
func support_sum(key: String) -> float:
	return get_support_effects().get(key, 0.0)


## Every generic effect of this skill's supports, added up (key -> total).
## "_added" holds the added damage total. Read-only.
func get_support_effects() -> Dictionary:
	if not _fx_ready:
		_fx_ready = true
		_fx = {}
		_fx_products = {}
		for gem in support_gems:
			for key in gem.effects:
				_fx[key] = _fx.get(key, 0.0) + gem.effects[key]
		var added := 0.0
		for key in ["added_fire", "added_cold", "added_lightning", "added_chaos", "added_physical"]:
			added += _fx.get(key, 0.0)
		if added != 0.0:
			_fx["_added"] = added
	return _fx


func get_wielder() -> BaseCharacter:
	return get_parent() as BaseCharacter


## Called by the wielder every physics frame.
func tick(delta: float) -> void:
	_cooldown_left -= delta
	if _cooldown_left > 0.0:
		return

	var target := find_target()
	if target == null:
		# Stay ready, so we attack the moment a target comes into range.
		_cooldown_left = 0.0
		return

	var wielder := get_wielder()
	var casts := cast_animation != "" and wielder.can_cast(cast_animation)
	if cast_animation != "" and not casts and wielder.has_cast_animation(cast_animation):
		_cooldown_left = 0.0  # busy (already casting, dashing...): try again next frame
		return

	# A cast animation only needs the mana to start; it is spent on the
	# release frame, when the skill actually goes off (release_cast).
	var cost := get_mana_cost()
	if cost > 0.0 and not (wielder.has_mana(cost) if casts else wielder.spend_mana(cost)):
		_cooldown_left = 0.0
		return
	# Arcane Surge: a chance to get the mana back.
	if cost > 0.0 and not casts and randf() < support_sum("mana_refund"):
		wielder.restore_mana(cost)

	if casts:
		wielder.begin_cast(self, target)  # goes off later, in release_cast()
	else:
		attack(target)
		wielder.on_skill_used(self, target)
		maybe_echo(target)
	trigger_ancestral_slam(target)
	# += (not =) keeps leftover time, so the attack rate stays accurate.
	_cooldown_left = maxf(_cooldown_left + 1.0 / get_attacks_per_second(), 0.0)


# Final values = weapon's base value * wielder's multiplier * support gems.
## Rolls a new random value every call, so call it once per hit.
func get_damage() -> float:
	var base := _base_damage()
	var damage := randf_range(base.x, base.y) * get_total_damage_multiplier()
	var chance := get_crit_chance()
	_last_roll_crit = randf() < chance
	# Lucky Strikes: a chance to roll the crit twice.
	if not _last_roll_crit and randf() < support_sum("lucky"):
		_last_roll_crit = randf() < chance
	if _last_roll_crit:
		damage *= get_crit_multiplier()
	return damage


## How much a critical strike multiplies the hit (1.5 = +50%).
func get_crit_multiplier() -> float:
	return crit_multiplier + support_sum("crit_multi")


## Fire hits: chance to ignite and the burn's strength, with supports.
func get_ignite_chance() -> float:
	return ignite_chance + support_sum("ignite_add")


func get_ignite_dps() -> float:
	return ignite_dps * (1.0 + support_sum("burn_damage"))


## Spell Echo / Multistrike / Aftershock: after the skill is used, a chance
## to use it again ECHO_DELAY seconds later (free); Spell Cascade's goes at
## another enemy. Not for skills that play out in full (Leap Slam) or hold
## another skill.
const ECHO_DELAY := 0.18


func maybe_echo(target: BaseCharacter) -> void:
	if plays_out_in_full or tags.has(SkillTags.Tag.MODIFIABLE) or has_meta("echoing"):
		return
	var same := support_sum("echo_chance")
	var other := support_sum("echo_other")
	if same <= 0.0 and other <= 0.0:
		return
	var roll := randf()
	if roll < same:
		get_tree().create_timer(ECHO_DELAY, false).timeout.connect(_echo.bind(target, false))
	elif roll < same + other:
		get_tree().create_timer(ECHO_DELAY, false).timeout.connect(_echo.bind(target, true))


## (target is untyped: it may have died and been freed during the delay.)
func _echo(first, elsewhere: bool) -> void:
	if get_wielder() == null or get_wielder().health <= 0.0:
		return
	var target: BaseCharacter = first if is_instance_valid(first) else null
	if elsewhere and target != null:
		var other := _find_other_target(target)
		if other != null:
			target = other
	if target == null or target.health <= 0.0:
		target = find_target()
	if target == null:
		return
	set_meta("echoing", true)  # an echo doesn't echo again
	get_damage()
	attack(target)
	remove_meta("echoing")


## The weapon's own chance, or for attack skills the equipped weapon's,
## plus the wielder's bonus.
func get_crit_chance() -> float:
	var source := get_source_weapon()
	var chance := source.crit_chance if source != null else crit_chance
	var wielder := get_wielder()
	return chance + (wielder.crit_chance_bonus if wielder != null else 0.0) + support_sum("crit_chance")


## (min, max) of this weapon's own hit: base damage plus added elemental damage.
func get_own_damage_range() -> Vector2:
	var added := added_fire_damage + added_cold_damage + added_lightning_damage
	return Vector2(min_damage + added, max_damage + added)


## The damage type a hit shows as (its number's colour): the skill's own
## element if it has one (Fireball: fire), otherwise whichever of physical /
## added fire / cold / lightning on the weapon is biggest.
func get_main_damage_type() -> int:
	for element in [SkillTags.Tag.FIRE, SkillTags.Tag.COLD, SkillTags.Tag.LIGHTNING, SkillTags.Tag.CHAOS]:
		if tags.has(element):
			return element
	var source := get_source_weapon()
	if source == null:
		source = self
	var best := SkillTags.Tag.PHYSICAL
	var best_amount := (source.min_damage + source.max_damage) / 2.0
	for pair in [[SkillTags.Tag.FIRE, source.added_fire_damage], [SkillTags.Tag.COLD, source.added_cold_damage],
			[SkillTags.Tag.LIGHTNING, source.added_lightning_damage]]:
		if pair[1] > best_amount:
			best = pair[0]
			best_amount = pair[1]
	return best


## Elements this skill/weapon's hits have: from its tags, plus added damage
## on it (or on the weapon an attack skill uses).
func get_elements() -> Array[SkillTags.Tag]:
	var result: Array[SkillTags.Tag] = []
	var damage_source := get_source_weapon()
	if damage_source == null:
		damage_source = self
	for element in [SkillTags.Tag.FIRE, SkillTags.Tag.COLD, SkillTags.Tag.LIGHTNING]:
		if tags.has(element):
			result.append(element)
	if damage_source.added_fire_damage > 0.0 and not result.has(SkillTags.Tag.FIRE):
		result.append(SkillTags.Tag.FIRE)
	if damage_source.added_cold_damage > 0.0 and not result.has(SkillTags.Tag.COLD):
		result.append(SkillTags.Tag.COLD)
	if damage_source.added_lightning_damage > 0.0 and not result.has(SkillTags.Tag.LIGHTNING):
		result.append(SkillTags.Tag.LIGHTNING)
	# Added elemental damage supports make the hits that element too.
	for pair in [["added_fire", SkillTags.Tag.FIRE], ["added_cold", SkillTags.Tag.COLD],
			["added_lightning", SkillTags.Tag.LIGHTNING]]:
		if support_sum(pair[0]) > 0.0 and not result.has(pair[1]):
			result.append(pair[1])
	return result


## Attack skills: the equipped weapon they use, or null.
func get_source_weapon() -> Weapon:
	if not uses_weapon_damage or get_wielder() == null:
		return null
	return get_wielder().find_attack_weapon(required_weapon_types)


## (min, max) before multipliers: the skill's own, or the weapon's for attack skills.
func _base_damage() -> Vector2:
	var source := get_source_weapon()
	if source != null:
		return source.get_own_damage_range() * damage_effectiveness
	return get_own_damage_range()


func get_attack_range() -> float:
	return attack_range * get_wielder().attack_range_multiplier * (1.0 + support_sum("range"))


func get_attack_size() -> float:
	return attack_size * get_wielder().attack_size_multiplier \
		* get_wielder().get_size_multiplier(tags) * _support_product("attack_size_multiplier")


## Final (min, max) damage after all multipliers, for showing in the UI.
func get_damage_range() -> Vector2:
	return _base_damage() * get_total_damage_multiplier()


func get_attacks_per_second() -> float:
	var base := attacks_per_second
	var source := get_source_weapon()
	if source != null:
		base = source.attacks_per_second * weapon_speed_multiplier
	var wielder := get_wielder()
	if wielder != null:
		base *= wielder.attack_speed_multiplier * wielder.get_conditional_attack_speed_multiplier()
	return base * _support_product("attack_speed_multiplier")


func get_mana_cost() -> float:
	var wielder := get_wielder()
	var multiplier := wielder.get_mana_cost_multiplier(self) if wielder != null else 1.0
	return mana_cost * _support_product("mana_cost_multiplier") * multiplier


func get_projectile_count() -> int:
	var count := projectile_count
	for gem in support_gems:
		count += gem.added_projectiles
	return count


## Alt colour from the skill gem (SkillPalette); null = original colours.
## Skills without their own gem (weapons, totems...) use their source's.
func get_palette() -> SkillPalette:
	if not has_meta("gem"):
		return null
	var gem = get_meta("gem")
	if gem is SkillGem:
		return SkillPalette.by_index(gem.palette_index)
	return null


## Recolours what this skill node draws itself (call after the palette changes).
func update_palette() -> void:
	var palette := get_palette()
	material = palette.get_material() if palette != null else null


## Chain Lightning support: how many jumps each hit's lightning makes
## (0 = none), and the share of the hit's damage each jump deals.
const CHAIN_DAMAGE_SHARE := 0.5


func get_chain_bounces() -> int:
	var count := 0
	for gem in support_gems:
		count += gem.chain_bounces
	return count


## After a hit of this skill: starts the support's chain lightning, if any.
func chain_from(target: BaseCharacter, damage: float, crit: bool = false) -> void:
	var bounces := get_chain_bounces()
	var wielder := get_wielder()
	if bounces > 0 and wielder != null and is_instance_valid(target):
		ChainLightning.start(wielder.get_parent(), wielder, target, damage * CHAIN_DAMAGE_SHARE, bounces, crit, get_palette())


## --- Super Slam support -----------------------------------------------------
## Slam skills call this after their hit. With a Super Slam support,
## SUPER_SLAM_DELAY seconds later the earth erupts in a ring around at
## (level with the characters' centres; the effect is drawn at ground),
## SUPER_SLAM_SIZE x the slam's radius, hitting everything in it once for
## the support's share of a hit's damage.
## The effect in two layers, cut along the hero's horizontal: the ground
## ring is cut SUPER_SLAM_CUT art px behind its centre (where the hero's
## feet are after a Leap Slam), and every fountain and rock goes with the
## layer its root on the ground is in (cut by tools/vfx/split_ring.py).
## The back layer sorts by y with the characters at that line (anyone further
## back is behind it, the hero and anyone in front over it); the front layer
## is always over the characters.
const SUPER_SLAM_BACK := "res://assets/vfx/super_slam_back.json"
const SUPER_SLAM_FRONT := "res://assets/vfx/super_slam_front.json"
const SUPER_SLAM_CUT := 3.0
const SUPER_SLAM_SIZE := 1.3
## How much of the effect's canvas width its ring on the ground fills, and
## how far below the canvas centre the ring's centre is (both as a share of
## the canvas width). For super_slam (super_slam_spikes and
## super_slam_pillars are other looks: fill 0.8 and 0.7, drop 0.12 and 0.13).
const SUPER_SLAM_ART_FILL := 0.66
const SUPER_SLAM_ART_DROP := 0.17


## True while the skill is still going after its attack (Quake's waves,
## Earthquake's tremor): an Ancestral Slam clone waits for this.
func is_busy() -> bool:
	return false


## Volcano Eruption support: a slam hit these opponents (the main one
## first). The first `guaranteed` each raise a volcano; every other one has
## SupportGem.VOLCANO_EXTRA_CHANCE. Each volcano spits molten fireballs that
## hit for volcano_damage of a hit's damage (fire).
func trigger_volcano(hits: Array, guaranteed: int = 1) -> void:
	var share := 0.0
	for gem in support_gems:
		share = maxf(share, gem.volcano_damage)
	var wielder := get_wielder()
	if share <= 0.0 or wielder == null or wielder.get_parent() == null:
		return
	for i in hits.size():
		var other := hits[i] as BaseCharacter
		if other == null or not is_instance_valid(other):
			continue
		if i < guaranteed or randf() < SupportGem.VOLCANO_EXTRA_CHANCE:
			Volcano.spawn(wielder.get_parent(), other.global_position, wielder, get_damage() * share)


## Opponents sorted by distance to at (nearest first): the "main" target of
## an area hit comes first, for trigger_volcano.
static func sort_by_distance(hits: Array, at: Vector2) -> Array:
	# (skips ones already freed: killed by the hit)
	var sorted := hits.filter(func(c): return is_instance_valid(c))
	sorted.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return sorted


## Ancestral Slam support: if another enemy is in range besides target, a
## clone appears SupportGem.ANCESTRAL_DELAY seconds from now and uses this
## skill on it (see AncestralClone). Nothing happens with no other target.
func trigger_ancestral_slam(target: BaseCharacter) -> void:
	var share := 0.0
	for gem in support_gems:
		share = maxf(share, gem.ancestral_damage)
	var wielder := get_wielder()
	if share <= 0.0 or wielder == null or wielder is AncestralClone:
		return
	var other := _find_other_target(target)
	if other == null:
		return
	get_tree().create_timer(SupportGem.ANCESTRAL_DELAY, false).timeout.connect(
		AncestralClone.summon.bind(wielder, self, other, share))


## An opponent in range that isn't exclude, or null. It picks the one
## furthest from exclude (the hero's own target), so the clone's skill lands
## somewhere else instead of on the enemy standing next to the hero's.
func _find_other_target(exclude: BaseCharacter) -> BaseCharacter:
	var wielder := get_wielder()
	var max_range := get_attack_range()
	var from := exclude.global_position if is_instance_valid(exclude) else wielder.global_position
	var best: BaseCharacter = null
	var best_score := -1.0
	for other in wielder.get_opponents():
		if other == exclude:
			continue
		if wielder.global_position.distance_to(other.global_position) > max_range:
			continue
		var score := from.distance_squared_to(other.global_position)
		if score > best_score:
			best = other
			best_score = score
	return best


func trigger_super_slam(at: Vector2, ground: Vector2, radius: float) -> void:
	var share := 0.0
	for gem in support_gems:
		share = maxf(share, gem.super_slam_damage)
	if share <= 0.0:
		return
	get_tree().create_timer(SupportGem.SUPER_SLAM_DELAY, false, true).timeout.connect(
		_super_slam.bind(at, ground, radius * SUPER_SLAM_SIZE, share))


func _super_slam(at: Vector2, ground: Vector2, radius: float, share: float) -> void:
	var wielder := get_wielder() if is_instance_valid(self) else null
	if wielder == null or wielder.get_parent() == null:
		return
	for other in wielder.get_opponents():
		if is_instance_valid(other) and other.health > 0.0 and other.global_position.distance_to(at) <= radius:
			hit(other, get_damage() * share)
	var back := HeroAnimator.sheet_frames(SUPER_SLAM_BACK)
	var front := HeroAnimator.sheet_frames(SUPER_SLAM_FRONT)
	if back["frames"].is_empty() or front["frames"].is_empty():
		return
	var world := wielder.get_parent()
	var width: float = back["frames"][0].get_size().x
	var scale_ := radius * 2.0 / (width * SUPER_SLAM_ART_FILL)
	var centre := ground - Vector2(0, width * SUPER_SLAM_ART_DROP * scale_)  # ring on the spot
	# Back layer: sorted with the characters at the cut line.
	var sort_at := at - Vector2(0, SUPER_SLAM_CUT * scale_ + 1.0)
	var behind := VfxBurst.spawn(world, sort_at, back["frames"], back["fps"], scale_)
	if behind != null:
		behind.z_index = 0
		behind.draw_offset = centre - sort_at
	# Front half: over everyone.
	VfxBurst.spawn(world, centre, front["frames"], front["fps"], scale_)


func _support_product(property: StringName) -> float:
	get_support_effects()  # (clears the products if the supports changed)
	var cached = _fx_products.get(property)
	if cached != null:
		return cached
	var result := 1.0
	for gem in support_gems:
		result *= gem.get(property)
	_fx_products[property] = result
	return result


## Nearest opponent inside this weapon's range, or null.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null:
		return null
	var max_range := get_attack_range()
	var closest: BaseCharacter = null
	var closest_distance_sq := max_range * max_range
	# Minions don't hit (or shoot) enemies on the other side of a wall.
	var needs_sight: bool = wielder is Ally and not wielder.floating and Arena.current != null
	for other in wielder.get_opponents():
		var distance_sq := wielder.global_position.distance_squared_to(other.global_position)
		if distance_sq <= closest_distance_sq:
			if needs_sight and not Arena.current.has_line_of_sight(wielder.global_position, other.global_position):
				continue
			closest = other
			closest_distance_sq = distance_sq
	return closest


## Cast animations: the wielder reached the release frame. target may have
## died meanwhile (then it's null; at is where it was, or the last aim).
func release_cast(target: BaseCharacter, at: Vector2) -> void:
	if target != null:
		attack(target)
	else:
		attack_at(at)
	get_wielder().on_skill_used(self, target, true)
	if target != null:
		maybe_echo(target)


## Like attack(), for a spot instead of a target (the target died during
## the cast). Default: nothing.
func attack_at(_at: Vector2) -> void:
	pass


## Default: instant hit on the target. Override for projectiles, AoE, etc.
func attack(target: BaseCharacter) -> void:
	hit(target, get_damage())


## Damages target and lets the wielder react (on-hit effects like chill).
## Use this instead of calling take_damage() directly.
func hit(target: BaseCharacter, damage: float) -> void:
	var crit := _last_roll_crit
	target.take_damage(damage, get_main_damage_type(), crit)
	apply_ailments(target, damage, get_elements(), crit, get_ignite_chance(), get_ignite_dps())
	var wielder := get_wielder()
	if wielder != null:
		wielder.on_hit(target, damage, self, crit)
	chain_from(target, damage, crit)


## Burns / chills / shocks the target depending on the hit's elements.
static func apply_ailments(target: BaseCharacter, damage: float, elements: Array, crit: bool,
		ignite_chance_: float = IGNITE_CHANCE, ignite_dps_: float = IGNITE_DPS) -> void:
	if target.health <= 0.0:
		return
	if elements.has(SkillTags.Tag.FIRE) and (crit or randf() < ignite_chance_):
		target.apply_ignite(damage * ignite_dps_, IGNITE_DURATION)
	if elements.has(SkillTags.Tag.COLD):
		# A cold hit on someone already chilled builds up towards a freeze.
		var was_chilled := target.chill_time > 0.0
		target.apply_chill(CHILL_AMOUNT, CHILL_DURATION)
		if was_chilled:
			target.add_freeze_buildup(damage)
	if elements.has(SkillTags.Tag.LIGHTNING) and (crit or randf() < SHOCK_CHANCE):
		target.apply_shock(SHOCK_AMOUNT, SHOCK_DURATION)
