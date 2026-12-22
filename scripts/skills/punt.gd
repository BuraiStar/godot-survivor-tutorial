extends Weapon
class_name Punt
## Skill gem (Barbarian): kicks the enemy in front of him into the biggest
## group of enemies nearby. It flies there (walls stop it) and crashes down,
## hitting everything around where it lands. With no group around, it's
## kicked straight away from him. Bosses are too heavy to kick: they just
## take the crash where they stand. Needs an axe, sword or mace.

## How far it looks for a group, and how far it can kick.
const KICK_RANGE := 190.0
## Neighbours this close count as one group.
const GROUP_RADIUS := 50.0
## With no group: kicked this far.
const LONE_DISTANCE := 90.0
const FLIGHT_TIME := 0.6
## How high (px) and how much bigger (x) the kicked enemy gets at the top.
const LIFT := 34.0
const LIFT_SCALE := 1.45
## Tipped over to this angle (degrees) by the top of the flight.
const TILT := 78.0
## The crash's radius before attack size, and its damage next to the kick's.
const CRASH_RADIUS := 42.0
const CRASH_EFFECTIVENESS := 1.6
const CRASH_STUN := 0.5
const IMPACT_SHEET := "res://assets/vfx/tackle_impact.json"
const DUST_SHEET := "res://assets/vfx/slam_impact.json"


func _init() -> void:
	weapon_name = "Punt"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.STRIKE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.0
	weapon_speed_multiplier = 0.8
	attack_type = AttackType.MELEE
	attack_range = 45.0
	mana_cost = 6.0


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var damage := get_damage()
	hit(target, damage)
	var crash_damage := damage * CRASH_EFFECTIVENESS  # (the kick is 100%)
	var flight := Flight.new()
	flight.weapon = self
	flight.source = wielder
	flight.target = target
	flight.damage = crash_damage
	flight.crit = _last_roll_crit
	flight.radius = CRASH_RADIUS * get_attack_size()
	flight.target_groups = wielder.get_target_groups()
	flight.palette = get_palette()
	var heavy := not (target is Enemy) or (target as Enemy).knockback_chance <= 0.0
	if heavy or target.health <= 0.0:
		flight.time_left = 0.0  # crashes where it stands
	else:
		var group := Crowd.densest(get_tree(), flight.target_groups, target.global_position, KICK_RANGE, GROUP_RADIUS, target)
		var to: Vector2 = group["point"]
		var direction: Vector2
		var distance: float
		if to == Vector2.INF:
			direction = (target.global_position - wielder.global_position).normalized()
			distance = LONE_DISTANCE
		else:
			direction = (to - target.global_position).normalized()
			distance = minf(target.global_position.distance_to(to), KICK_RANGE)
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		target.apply_knockback(direction, distance, 0.0, false, FLIGHT_TIME)
		target.apply_stun(FLIGHT_TIME + 0.1)  # no walking off mid-air
		flight.time_left = FLIGHT_TIME
		flight.flight_time = FLIGHT_TIME
		flight.spin_side = signf(direction.x) if absf(direction.x) > 0.2 else (1.0 if randf() < 0.5 else -1.0)
	flight.last_position = target.global_position
	world.add_child(flight)
	var look := HeroAnimator.sheet_frames(IMPACT_SHEET)
	SkillPalette.apply(VfxBurst.spawn(world, target.global_position, look["frames"], look["fps"], 0.7, true), get_palette())


## Follows the kicked enemy (a dust trail behind it) and crashes when it
## lands, or where it was if it died on the way.
class Flight extends Node2D:
	var weapon: Weapon
	var source: BaseCharacter
	var target: BaseCharacter
	var damage := 0.0
	var crit := false
	var radius := 40.0
	var target_groups: Array = []
	var palette: SkillPalette
	var time_left := 0.0
	var flight_time := 0.0
	var spin_side := 1.0  # tips over towards where it's flying
	var last_position := Vector2.ZERO
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		z_index = 2

	func _physics_process(delta: float) -> void:
		if is_instance_valid(target) and target.health > 0.0:
			last_position = target.global_position
			_pose(1.0 - time_left / flight_time if flight_time > 0.0 else 1.0)
		elif is_instance_valid(target):
			_pose(1.0)  # died mid-air: back on the ground
		var lift: float = target.air_lift if is_instance_valid(target) else 0.0
		_trail.push_front(last_position - Vector2(0, lift))
		if _trail.size() > 8:
			_trail.pop_back()
		time_left -= delta
		queue_redraw()
		if time_left <= 0.0:
			if is_instance_valid(target):
				_pose(1.0)
			_crash()
			queue_free()

	## Kicked up fast, hangs in the air (big, as if near the camera), then
	## slams down. t runs 0 -> 1 over the flight.
	func _pose(t: float) -> void:
		const TOP := 0.4  # share of the flight spent going up
		var h: float
		var tilt := 1.0
		if t >= 1.0:
			h = 0.0
			tilt = 0.0
		elif t < TOP:
			var u := t / TOP
			h = 1.0 - (1.0 - u) * (1.0 - u)  # ease out going up
			tilt = u * u * (3.0 - 2.0 * u)  # turns over as it rises, done at the top
		elif t < 0.75:
			h = 1.0 + 0.08 * sin((t - TOP) / (0.75 - TOP) * PI)  # floating
		else:
			var u := (t - 0.75) / 0.25
			h = 1.0 - u * u  # ease in coming down
		target.air_lift = h * Punt.LIFT
		target.air_scale = 1.0 + h * (Punt.LIFT_SCALE - 1.0)
		target.air_rotation = spin_side * deg_to_rad(Punt.TILT) * tilt

	func _crash() -> void:
		var world := get_parent()
		var at := last_position
		var look := HeroAnimator.sheet_frames(Punt.DUST_SHEET)
		var scale_ := radius / 40.0
		SkillPalette.apply(VfxBurst.spawn(world, at + Vector2(0, -2), look["frames"], look["fps"], scale_), palette)
		Lighting.flash(world, at, Color(1.0, 0.85, 0.6), radius * 2.0, 0.25)
		AscFx.flash(world, at, "ring", Color(0.95, 0.85, 0.7), radius, 0.3)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, at, radius):
			c.take_damage(damage, SkillTags.Tag.PHYSICAL, crit)
			Weapon.apply_ailments(c, damage, weapon.get_elements() if is_instance_valid(weapon) else [], crit)
			c.apply_stun(Punt.CRASH_STUN)
			if is_instance_valid(source) and source.health > 0.0:
				source.on_hit(c, damage, weapon if is_instance_valid(weapon) else null, crit)

	func _draw() -> void:
		# Puffs of dust where it flew.
		for i in range(1, _trail.size()):
			var f := 1.0 - float(i) / _trail.size()
			draw_circle(_trail[i] - global_position + Vector2(0, 6), 2.0 + 3.0 * f, Color(0.75, 0.68, 0.6, 0.35 * f))
