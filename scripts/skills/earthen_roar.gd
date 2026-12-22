extends Weapon
class_name EarthenRoar
## Skill gem (Barbarian): a roar that shakes the earth. For DURATION
## seconds the ground around him erupts: every SPIRE_INTERVAL seconds a rock
## spire bursts up somewhere within RADIUS of him (half the time right under
## an enemy) and shoots a column of fire. Enemies standing in a spire while
## it burns take fire damage every TICK seconds; it can ignite.
## Needs an axe, sword or mace.

const DURATION := 3.0
const SPIRE_INTERVAL := 0.2
const RADIUS := 150.0
## Share of spires aimed under a random enemy in range (the rest anywhere).
const AIMED_SHARE := 0.6
const SPIRE_RADIUS := 20.0  # before attack size
const TICK := 0.2
const SHOCKWAVE_SHEET := "res://assets/vfx/roar_shockwave.json"


func _init() -> void:
	weapon_name = "Earthen Roar"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.FIRE]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.45  # per tick
	weapon_speed_multiplier = 0.3
	attack_type = AttackType.MELEE
	attack_range = 130.0
	mana_cost = 12.0
	attack_animation = "summon"


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var look := HeroAnimator.sheet_frames(SHOCKWAVE_SHEET)
	SkillPalette.apply(VfxBurst.spawn(world, wielder.global_position, look["frames"], look["fps"], 1.2), get_palette())
	Lighting.flash(world, wielder.global_position, Color(1.0, 0.55, 0.25), 120.0, 0.4)
	var eruption := Eruption.new()
	eruption.weapon = self
	eruption.source = wielder
	eruption.size = get_attack_size()
	eruption.target_groups = wielder.get_target_groups()
	eruption.fallback_damage = get_damage()
	world.add_child(eruption)


## Places the spires over the roar's duration, around wherever he is.
class Eruption extends Node:
	var weapon: Weapon
	var source: BaseCharacter
	var size := 1.0
	var target_groups: Array = []
	var fallback_damage := 5.0
	var _time := 0.0
	var _next := 0.15
	## Random spires step round him by the golden angle (plus a little
	## jitter), so a few in a row spread out instead of clumping on a side.
	var _turn := randf() * TAU

	func _physics_process(delta: float) -> void:
		_time += delta
		if _time > EarthenRoar.DURATION or not is_instance_valid(weapon) or not is_instance_valid(source) or source.health <= 0.0:
			queue_free()
			return
		_next -= delta
		if _next > 0.0:
			return
		_next += EarthenRoar.SPIRE_INTERVAL
		var centre := source.global_position
		var at := Vector2.INF
		if randf() < EarthenRoar.AIMED_SHARE:
			var near := BaseCharacter.find_living_near(get_tree(), target_groups, centre, EarthenRoar.RADIUS)
			if not near.is_empty():
				at = near.pick_random().global_position
		for attempt in 8:
			if at != Vector2.INF and (Arena.current == null or Arena.current.is_walkable(at, 6.0)):
				break
			_turn += 2.39996 + randf_range(-0.35, 0.35)
			at = centre + Vector2.RIGHT.rotated(_turn) * sqrt(randf_range(0.04, 1.0)) * EarthenRoar.RADIUS
		if at == Vector2.INF:
			return
		var spire := FlameSpire.new()
		spire.weapon = weapon
		spire.source = source
		spire.radius = EarthenRoar.SPIRE_RADIUS * size
		spire.target_groups = target_groups
		spire.fallback_damage = fallback_damage
		spire.position = at
		source.get_parent().add_child(spire)


## One spire: cracks glow (warning), the rock pushes up, fire shoots out
## for a moment, then dies down to smoke. Burns whoever stands in it.
class FlameSpire extends Node2D:
	const SHEET := "res://assets/vfx/flame_spire.json"
	const WARN := 0.35
	const RISE := 0.12
	const BURN := 0.7
	const DIE := 0.25
	const FADE := 0.2
	const SCALE := 0.8
	## The sheet's ground line (pixels from its top) and height.
	const BASE_Y := 88.0
	const FRAME_HEIGHT := 96.0

	var weapon: Weapon
	var source: BaseCharacter
	var radius := 16.0
	var target_groups: Array = []
	var fallback_damage := 5.0
	var _frames: Array = []
	var _age := 0.0
	var _tick := 0.0
	var _light: PointLight2D

	func _ready() -> void:
		_frames = HeroAnimator.sheet_frames(SHEET)["frames"]
		# Sorted with the characters by its foot: its node sits on the ground.
		z_index = 0
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # fire glows in the dark

	func _physics_process(delta: float) -> void:
		_age += delta
		var burn_start := WARN + RISE
		if _age >= burn_start and _age < burn_start + BURN:
			if _light == null:
				_light = Lighting.make_light(Color(1.0, 0.5, 0.2), 70.0, 1.3)
				_light.position = Vector2(0, -30)
				add_child(_light)
			_tick -= delta
			if _tick <= 0.0:
				_tick += EarthenRoar.TICK
				_burn()
		elif _light != null:
			_light.energy = maxf(_light.energy - delta * 5.0, 0.0)
		if _age >= WARN + RISE + BURN + DIE + FADE:
			queue_free()
		queue_redraw()

	func _burn() -> void:
		var damage := fallback_damage
		var crit := false
		var elements: Array = [SkillTags.Tag.FIRE]
		if is_instance_valid(weapon) and weapon.get_wielder() != null:
			damage = weapon.get_damage()
			crit = weapon._last_roll_crit
			elements = weapon.get_elements()
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			c.take_damage(damage, SkillTags.Tag.FIRE, crit)
			Weapon.apply_ailments(c, damage, elements, crit)
			if is_instance_valid(source) and source.health > 0.0:
				source.on_hit(c, damage, weapon if is_instance_valid(weapon) else null, crit)

	func _frame_now() -> int:
		if _age < WARN:
			return 0
		if _age < WARN + RISE:
			return 1 if _age < WARN + RISE / 2.0 else 2
		if _age < WARN + RISE + BURN:
			return 3 + int((_age - WARN - RISE) / 0.08) % 3  # the fire flickers
		return 6 if _age < WARN + RISE + BURN + DIE / 2.0 else 7

	func _draw() -> void:
		if _frames.size() < 8:
			return
		var alpha := 1.0
		var end := WARN + RISE + BURN + DIE
		if _age > end:
			alpha = clampf(1.0 - (_age - end) / FADE, 0.0, 1.0)
		if _age < WARN:
			alpha = 0.5 + 0.5 * absf(sin(_age * 18.0))  # the cracks pulse
		var tex: Texture2D = _frames[_frame_now()]
		var size := tex.get_size() * SCALE
		var top_left := Vector2(-size.x / 2.0, -BASE_Y * SCALE)
		draw_texture_rect(tex, Rect2(top_left.round(), size), false, Color(1, 1, 1, alpha))
