extends Weapon
class_name AilmentBomb
## Skill gem (Witch): only targets an enemy that has an ailment (burning,
## chilled, frozen, shocked, poisoned, bleeding or infected), preferring the
## one with the most. The target blows up: it takes the hit, enemies around
## it take NEIGHBOUR_SHARE of it, and every ailment the target had spreads to
## them at full strength. More ailments on the target, a bigger blast.
## The blast's damage type is the target's main ailment's element.
## Needs a wand or staff.

const RADIUS := 64.0  # before attack size
const NEIGHBOUR_SHARE := 0.6
const PER_EXTRA_AILMENT := 0.25  # more damage per ailment past the first
const MIN_SPREAD_TIME := 1.5  # spread ailments last at least this long
const COLOURS := {
	"ignite": Color(1.0, 0.5, 0.15),
	"chill": Color(0.55, 0.85, 1.0),
	"freeze": Color(0.75, 0.95, 1.0),
	"shock": Color(1.0, 0.95, 0.4),
	"poison": Color(0.45, 0.9, 0.2),
	"bleed": Color(0.85, 0.1, 0.12),
	"contagion": Color(0.6, 0.3, 0.75),
}


func _init() -> void:
	weapon_name = "Ailment Bomb"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 14.0
	max_damage = 22.0
	attacks_per_second = 1.0
	attack_range = 230.0
	mana_cost = 7.0


## Which ailments a character has now, strongest-looking first.
static func ailments_of(c: BaseCharacter) -> Array[String]:
	var result: Array[String] = []
	if c.is_frozen():
		result.append("freeze")
	if c.ignite_time > 0.0 and c.ignite_dps > 0.0:
		result.append("ignite")
	if c.shock_time > 0.0:
		result.append("shock")
	if c.dots.has("poison"):
		result.append("poison")
	if c.dots.has("bleed"):
		result.append("bleed")
	if c.chill_time > 0.0 and not c.is_frozen():
		result.append("chill")
	if c.contagion_time > 0.0:
		result.append("contagion")
	return result


## The ailing enemy in range with the most ailments (nearest breaks ties).
## Nobody ailing: no target, it waits.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null:
		return null
	var max_sq := get_attack_range() * get_attack_range()
	var best: BaseCharacter = null
	var best_count := 0
	var best_sq := INF
	for other in wielder.get_opponents():
		var sq := wielder.global_position.distance_squared_to(other.global_position)
		if sq > max_sq:
			continue
		var count := ailments_of(other).size()
		if count == 0:
			continue
		if count > best_count or (count == best_count and sq < best_sq):
			best = other
			best_count = count
			best_sq = sq
	return best


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var kinds := ailments_of(target)
	if kinds.is_empty():
		return
	var at := target.global_position
	var radius := RADIUS * get_attack_size() * (1.0 + 0.1 * (kinds.size() - 1))
	var damage := get_damage() * (1.0 + PER_EXTRA_AILMENT * (kinds.size() - 1))
	var crit := _last_roll_crit
	var damage_type := _element_of(kinds[0])
	# Take a copy of the target's ailments before the blast changes anything.
	var snapshot := {
		"ignite": [target.ignite_dps, target.ignite_time],
		"chill": [target.chill_amount, target.chill_time],
		"freeze": [target.frozen_time],
		"shock": [target.shock_amount, target.shock_time],
		"poison": target.dots.get("poison", [0.0, 0.0]).duplicate(),
		"bleed": target.dots.get("bleed", [0.0, 0.0]).duplicate(),
		"contagion": [target.contagion_tick, target.contagion_source, target.contagion_groups],
	}
	# The blast.
	var fx := Blast.new()
	fx.radius = radius
	fx.colours = kinds.map(func(k): return COLOURS[k])
	fx.position = at
	world.add_child(fx)
	Lighting.flash(world, at, COLOURS[kinds[0]], radius * 2.2, 0.3)
	target.take_damage(damage, damage_type, crit)
	wielder.on_hit(target, damage, self, crit)
	for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), at, radius):
		if c == target:
			continue
		var share := damage * NEIGHBOUR_SHARE
		c.take_damage(share, damage_type, crit)
		wielder.on_hit(c, share, self, crit)
		if c.health <= 0.0:
			continue
		for kind in kinds:
			_give(c, kind, snapshot[kind])
		fx.spread_to.append(c.global_position - at)


static func _element_of(kind: String) -> int:
	match kind:
		"ignite":
			return SkillTags.Tag.FIRE
		"chill", "freeze":
			return SkillTags.Tag.COLD
		"shock":
			return SkillTags.Tag.LIGHTNING
		"poison", "contagion":
			return SkillTags.Tag.CHAOS
	return SkillTags.Tag.PHYSICAL


static func _give(c: BaseCharacter, kind: String, state: Array) -> void:
	match kind:
		"ignite":
			c.apply_ignite(state[0], maxf(state[1], MIN_SPREAD_TIME))
		"chill":
			c.apply_chill(state[0], maxf(state[1], MIN_SPREAD_TIME))
		"freeze":
			if not c.is_frozen():
				c.freeze(maxf(minf(state[0], 2.0), 0.8))
		"shock":
			c.apply_shock(state[0], maxf(state[1], MIN_SPREAD_TIME))
		"poison", "bleed":
			if state[0] > 0.0:
				c.apply_dot(kind, state[0], maxf(state[1], MIN_SPREAD_TIME))
		"contagion":
			if is_instance_valid(state[1]):
				c.apply_contagion(state[0], state[1], state[2])


## The burst: rings in each ailment's colour, and motes of them flying out
## to everyone they spread to.
class Blast extends Node2D:
	const LIFE := 0.45
	var radius := 64.0
	var colours: Array = []
	var spread_to: Array = []  # offsets from the blast to each enemy
	var _age := 0.0

	func _ready() -> void:
		z_index = 3
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _age / LIFE
		var fade := 1.0 - t
		# A hot flash in the middle.
		if t < 0.35:
			var k := t / 0.35
			draw_circle(Vector2.ZERO, 6.0 + 14.0 * k, Color(1, 1, 1, 0.8 * (1.0 - k)))
		# A ring per ailment, staggered outwards.
		for i in colours.size():
			var r := radius * clampf(t * 1.6 - i * 0.12, 0.0, 1.0)
			if r <= 0.0:
				continue
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.7))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(colours[i], 0.85 * fade), 2.5)
			draw_circle(Vector2.ZERO, r, Color(colours[i], 0.12 * fade))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Motes racing out to the enemies the ailments spread to.
		var travel := clampf(t / 0.5, 0.0, 1.0)
		for j in spread_to.size():
			var to: Vector2 = spread_to[j]
			for i in colours.size():
				var lag := clampf(travel - i * 0.1, 0.0, 1.0)
				var at := to * lag + to.orthogonal().normalized() * sin(lag * PI) * (6.0 + i * 3.0)
				draw_circle(at + Vector2(0, -6), 2.2, Color(colours[i], fade))
