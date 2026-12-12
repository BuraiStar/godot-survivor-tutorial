extends Weapon
class_name Reap
## Skill gem (Barbarian): a wide, sweeping swing. Everything in the arc is
## hit; enemies caught by the tip of the blade (the outer part of its reach)
## take TIP_MULTIPLIER x damage. Needs an axe, sword or mace.

const REACH := 64.0  # before attack size
const ARC := 140.0  # degrees
const TIP_START := 0.66  # the outer third of the reach is the tip
const TIP_MULTIPLIER := 2.0
const SWEEP := 0.14  # seconds for the blade to cross the arc


func _init() -> void:
	weapon_name = "Reap"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.9
	weapon_speed_multiplier = 0.85
	attack_type = AttackType.MELEE
	attack_range = 58.0
	mana_cost = 4.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var origin := wielder.global_position + Vector2(0, -4)
	var aim := origin.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2(wielder.get_facing_x() if wielder.get_facing_x() != 0.0 else 1.0, 0)
	var reach := REACH * get_attack_size()
	var half := deg_to_rad(ARC / 2.0)
	var side := 1.0 if randf() < 0.5 else -1.0  # which way the blade sweeps
	var slash := Slash.new()
	slash.direction = aim
	slash.reach = reach
	slash.side = side
	slash.position = origin
	wielder.get_parent().add_child(slash)
	for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), origin, reach + 6.0):
		var d := c.global_position - origin
		if d.length() > 4.0 and absf(aim.angle_to(d)) > half:
			continue
		var damage := get_damage()
		var tip := d.length() >= reach * TIP_START
		if tip:
			damage *= TIP_MULTIPLIER
			AscFx.flash(wielder.get_parent(), c.global_position, "circle", Color(1.0, 0.95, 0.85), 7.0, 0.15)
		hit(c, damage)


## The swing: a crescent swept across the arc, its outer band (the tip)
## brightest, fading out.
class Slash extends Node2D:
	const LIFE := 0.32
	var direction := Vector2.RIGHT
	var reach := 64.0
	var side := 1.0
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
		var half := deg_to_rad(Reap.ARC / 2.0)
		var base := direction.angle()
		var swept := clampf(_age / Reap.SWEEP, 0.0, 1.0)
		var fade := clampf(1.0 - (_age - Reap.SWEEP) / (LIFE - Reap.SWEEP), 0.0, 1.0)
		if swept < 0.08:
			return
		var start := base - half * side
		var finish := start + 2.0 * half * side * swept
		var steps := 18
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for i in steps + 1:
			var a := lerpf(start, finish, float(i) / steps)
			var k := float(i) / steps  # thicker towards the leading edge
			outer.append(Vector2.RIGHT.rotated(a) * reach)
			inner.append(Vector2.RIGHT.rotated(a) * reach * lerpf(0.9, 0.35, k))
		# The body of the swing.
		var body := outer.duplicate()
		var back := inner.duplicate()
		back.reverse()
		body.append_array(back)
		if body.size() >= 3:
			draw_colored_polygon(body, Color(0.85, 0.85, 0.9, 0.3 * fade))
		# The tip band: the outer third, bright.
		var tip_inner := PackedVector2Array()
		for i in steps + 1:
			var a := lerpf(start, finish, float(i) / steps)
			tip_inner.append(Vector2.RIGHT.rotated(a) * reach * Reap.TIP_START)
		var tip := outer.duplicate()
		var tip_back := tip_inner.duplicate()
		tip_back.reverse()
		tip.append_array(tip_back)
		if tip.size() >= 3:
			draw_colored_polygon(tip, Color(1.0, 0.92, 0.8, 0.28 * fade))
		draw_polyline(outer, Color(1.0, 1.0, 1.0, 0.95 * fade), 2.0)
		draw_polyline(tip_inner, Color(1.0, 0.85, 0.7, 0.35 * fade), 1.0)
