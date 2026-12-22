extends Weapon
class_name ThunderingClouds
## Skill gem (Witch): summons a storm cloud over an enemy. For DURATION
## seconds lightning strikes somewhere under it every STRIKE_INTERVAL
## seconds, aimed at an enemy in the area when there is one. Each strike
## hits a small spot. Can shock. Needs a wand or staff.

const DURATION := 5.0
const STRIKE_INTERVAL := 0.3
## Radius of the storm area and of each strike, before attack size.
const AREA_RADIUS := 55.0
const STRIKE_RADIUS := 16.0


func _init() -> void:
	weapon_name = "Thundering Clouds"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 5.0
	max_damage = 9.0
	attack_range = 200.0
	attacks_per_second = 0.3
	mana_cost = 14.0


func attack(target: BaseCharacter) -> void:
	var storm := Storm.new()
	storm.weapon = self
	storm.source = get_wielder()
	storm.size = get_attack_size()
	storm.target_groups = get_wielder().get_target_groups()
	storm.elements = get_elements()
	storm.damage_type = get_main_damage_type()
	storm.chain_bounces = get_chain_bounces()
	storm.palette = get_palette()
	storm.fallback_damage = get_damage()
	storm.position = target.global_position
	_setup_storm(storm)
	get_wielder().get_parent().add_child(storm)


## Thunderstorm changes how the strikes land.
func _setup_storm(_storm: Storm) -> void:
	pass


## The cloud and its strikes. Damage is rolled per strike while the gem is
## still socketed (so each can crit), else the cast's roll is used.
class Storm extends Node2D:
	const CLOUD_SHEET := "res://assets/vfx/storm_cloud.json"
	## How high the cloud floats over the ground it strikes.
	const CLOUD_HEIGHT := 62.0
	const FADE := 0.4

	var weapon: Weapon
	var source: BaseCharacter
	var size := 1.0
	var target_groups: Array = BaseCharacter.ENEMY_TARGET_GROUPS
	var elements: Array = []
	var damage_type: int = SkillTags.Tag.LIGHTNING
	var chain_bounces := 0
	var palette: SkillPalette
	var fallback_damage := 6.0
	## true: strikes pick an enemy under the cloud. false (Thunderstorm):
	## strikes land on random spots and blast the area around them.
	var aimed := true
	var area_radius := AREA_RADIUS
	var strike_radius := STRIKE_RADIUS

	var _time := 0.0
	var _next_strike := 0.35  # the cloud gathers for a moment first
	var _cloud: AnimatedSprite2D

	func _ready() -> void:
		z_index = 20  # the cloud floats over everyone
		y_sort_enabled = false
		var look := HeroAnimator.sheet_frames(CLOUD_SHEET)
		var frames := SpriteFrames.new()
		frames.set_animation_speed("default", look["fps"])
		for tex in look["frames"]:
			frames.add_frame("default", tex)
		_cloud = AnimatedSprite2D.new()
		_cloud.sprite_frames = frames
		_cloud.position = Vector2(0, -CLOUD_HEIGHT)
		_cloud.scale = Vector2.ONE * 1.1 * size
		_cloud.modulate.a = 0.0
		add_child(_cloud)
		_cloud.play("default")
		SkillPalette.apply(_cloud, palette)

	func _physics_process(delta: float) -> void:
		_time += delta
		var alpha := minf(_time / FADE, 1.0)
		if _time > DURATION:
			alpha = 1.0 - (_time - DURATION) / FADE
		_cloud.modulate.a = clampf(alpha, 0.0, 1.0)
		if _time >= DURATION + FADE:
			queue_free()
			return
		if _time <= DURATION:
			_next_strike -= delta
			if _next_strike <= 0.0:
				_next_strike += STRIKE_INTERVAL
				_strike()
		queue_redraw()

	func _area() -> float:
		return area_radius * size

	## Strikes an enemy inside the area (random one), or a random spot.
	func _strike() -> void:
		var world := get_parent()
		var inside: Array[BaseCharacter] = []
		for c in BaseCharacter.find_living(get_tree(), target_groups):
			if c.global_position.distance_to(global_position) <= _area():
				inside.append(c)
		var at: Vector2
		if aimed and not inside.is_empty():
			at = inside.pick_random().global_position + Vector2(randf_range(-4, 4), randf_range(-4, 4))
		else:
			at = global_position + Vector2.RIGHT.rotated(randf() * TAU) * sqrt(randf()) * _area()
		var colour := palette.get_colour() if palette != null else Color(0.75, 0.85, 1.0)
		var top := global_position + Vector2(randf_range(-20, 20) * size, -CLOUD_HEIGHT + 10)
		AscFx.bolt(world, top, at, colour, 0)
		ChainLightning.zap_effect(world, at, palette, ChainLightning.ZAP_SCALE, true)
		var radius := strike_radius * size
		Sfx.play_at("imp_thunder", at, -8.0, 0.1, 0.12)
		Lighting.flash(world, at, colour, maxf(70.0, radius * 2.5), 0.15)
		if not aimed:
			# The blast area: a flash and a shockwave ring.
			AscFx.flash(world, at, "circle", Color(colour, 0.35), radius, 0.2)
			AscFx.flash(world, at, "ring", colour, radius, 0.25)
		var crit := false
		var damage := fallback_damage
		if is_instance_valid(weapon) and weapon.get_wielder() != null:
			damage = weapon.get_damage()
			crit = weapon._last_roll_crit
		for c in BaseCharacter.find_living(get_tree(), target_groups):
			if c.global_position.distance_to(at) <= radius:
				c.take_damage(damage, damage_type, crit)
				Weapon.apply_ailments(c, damage, elements, crit)
				if is_instance_valid(source) and source.health > 0.0:
					source.on_hit(c, damage, weapon if is_instance_valid(weapon) else null, crit)
					if chain_bounces > 0:
						ChainLightning.start(world, source, c, damage * Weapon.CHAIN_DAMAGE_SHARE, chain_bounces, crit, palette)

	func _draw() -> void:
		# The storm's shadow on the ground marks where it strikes.
		var a := clampf(_cloud.modulate.a if _cloud != null else 0.0, 0.0, 1.0)
		var r := _area()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, r, Color(0.05, 0.05, 0.12, 0.28 * a))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.6, 0.7, 1.0, 0.35 * a), 1.0)
		draw_set_transform(Vector2.ZERO)
