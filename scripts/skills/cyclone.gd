extends Weapon
class_name Cyclone
## Skill gem (Barbarian): spin with your weapon, hitting every enemy around
## you once every HIT_INTERVAL seconds (a fixed rate, whatever the weapon's
## or your attack speed), paying the mana cost for each hit. It keeps
## spinning as long as an enemy is in range. Needs an axe, sword or mace;
## uses its damage.

const HIT_INTERVAL := 0.25
## Knockback (away from you): each hit knocks back with this chance x the
## enemy's own knockback chance (bosses never). Low, as it hits 4 times a
## second; short, so enemies stay close enough to keep spinning into.
const KNOCKBACK_CHANCE := 0.1
const KNOCKBACK_DISTANCE := 14.0


func _init() -> void:
	weapon_name = "Cyclone"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.5
	attacks_per_second = 1.0 / HIT_INTERVAL
	attack_type = AttackType.MELEE
	attack_range = 34.0
	mana_cost = 1.0


var _spin_left := 0.0
## The whirlwind drawn around you while spinning (loops; fades in and out).
const SPIN_SHEET := "res://assets/vfx/cyclone.json"
const FADE_TIME := 0.15
var _frames: Array = []
var _fps := 12.0
var _anim_time := 0.0
var _visible_amount := 0.0
## Rocks and dust swirling round the spin (GPU particles, see _make_debris).
const DEBRIS_TEXTURE := "res://assets/vfx/quake_debris.png"
const DEBRIS_FRAMES := 8
var _debris: GPUParticles2D
var _dust: GPUParticles2D
static var _dust_texture: Texture2D


## Always one hit every HIT_INTERVAL seconds.
func get_attacks_per_second() -> float:
	return 1.0 / HIT_INTERVAL


## Spin radius grows with attack size.
func get_attack_range() -> float:
	return super() * get_attack_size()


func attack(_target: BaseCharacter) -> void:
	var radius := get_attack_range()
	for other in get_wielder().get_opponents():
		if other.global_position.distance_to(global_position) <= radius:
			hit(other, get_damage())
			if other.health > 0.0:
				var away := global_position.direction_to(other.global_position)
				if away == Vector2.ZERO:
					away = Vector2.RIGHT.rotated(randf() * TAU)
				other.try_knockback(KNOCKBACK_CHANCE, away, KNOCKBACK_DISTANCE)
	_spin_left = HIT_INTERVAL + 0.1  # until just after the next hit is due


func tick(delta: float) -> void:
	super(delta)
	if _frames.is_empty():
		var look := HeroAnimator.sheet_frames(SPIN_SHEET)
		_frames = look["frames"]
		_fps = look["fps"]
		z_index = 1  # over the character, see-through
	if _debris == null:
		_make_debris()


## The whirlwind fades every frame here, not in tick(): the wielder stops
## ticking its skills while it dashes or is dead, and the whirlwind must
## still go away then.
func _process(delta: float) -> void:
	_spin_left = maxf(_spin_left - delta, 0.0)
	var target_amount := 1.0 if _spin_left > 0.0 else 0.0
	var wielder := get_wielder()
	if wielder == null or wielder.health <= 0.0 or wielder.is_dashing():
		target_amount = 0.0
		_visible_amount = 0.0
		_spin_left = 0.0
	# Heroes with a spin animation (the barbarian): the whirlwind shows only
	# while he is actually spinning, and goes as soon as he stops.
	elif find_target() == null:
		# Nobody left in reach: the whirlwind goes at once, and so does the
		# barbarian's spin (it could otherwise play on with nothing to hit).
		target_amount = 0.0
		_spin_left = 0.0
		if wielder.animator != null and wielder.animator.get_action() == "spin":
			wielder.animator.stop_action()
	elif wielder.has_cast_animation("spin"):
		var spinning := wielder.animator.get_action() == "spin"
		target_amount = 1.0 if spinning and _spin_left > 0.0 else 0.0
		if not spinning:
			_visible_amount = 0.0
	var before := _visible_amount
	_visible_amount = move_toward(_visible_amount, target_amount, delta / FADE_TIME)
	if _visible_amount > 0.0:
		_anim_time += delta
	_update_debris()
	if _visible_amount > 0.0 or before > 0.0:
		queue_redraw()


func _draw() -> void:
	if _visible_amount <= 0.0 or _frames.is_empty():
		return
	# The whirlwind fills the spin's hit area (64 px canvas = its diameter).
	var frame: Texture2D = _frames[int(_anim_time * _fps) % _frames.size()]
	var size := Vector2.ONE * get_attack_range() * 2.0 * (0.85 + 0.15 * _visible_amount)
	draw_texture_rect(frame, Rect2(-size / 2.0, size), false, Color(1, 1, 1, 0.75 * _visible_amount))


## Chunks of rock (the quake debris sprites, tumbling) and puffs of dust
## orbiting the spin and flung outward as they go round. local_coords, so
## they circle the hero wherever he moves.
func _make_debris() -> void:
	_debris = GPUParticles2D.new()
	_debris.amount = 14
	_debris.lifetime = 0.7
	_debris.local_coords = true
	_debris.emitting = false
	_debris.texture = load(DEBRIS_TEXTURE)
	var sheet := CanvasItemMaterial.new()
	sheet.particles_animation = true
	sheet.particles_anim_h_frames = DEBRIS_FRAMES
	sheet.particles_anim_v_frames = 1
	_debris.material = sheet
	var m := _swirl_material(0.55, 0.95, 1.6, 12.0)
	m.anim_offset_min = 0.0  # a random rock each, kept for its life
	m.anim_offset_max = 1.0
	m.anim_speed_min = 0.0
	m.anim_speed_max = 0.0
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -540.0
	m.angular_velocity_max = 540.0
	m.scale_min = 0.22
	m.scale_max = 0.42
	m.scale_curve = _curve([Vector2(0, 0.3), Vector2(0.15, 1.0), Vector2(0.8, 1.0), Vector2(1, 0.0)])
	_debris.process_material = m
	add_child(_debris)

	if _dust_texture == null:
		var img := Image.create(10, 10, false, Image.FORMAT_RGBA8)
		for y in 10:
			for x in 10:
				var d := Vector2(x - 4.5, y - 4.5).length()
				if d < 4.6:
					img.set_pixel(x, y, Color(1, 1, 1, 0.55 if d > 3.2 else 1.0))
		_dust_texture = ImageTexture.create_from_image(img)
	_dust = GPUParticles2D.new()
	_dust.amount = 12
	_dust.lifetime = 0.6
	_dust.local_coords = true
	_dust.emitting = false
	_dust.texture = _dust_texture
	_dust.show_behind_parent = true
	var dm := _swirl_material(0.3, 0.9, 1.2, 18.0)
	dm.scale_min = 0.5
	dm.scale_max = 1.0
	dm.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.6)])
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 0.45, 0.35, 0.0))
	ramp.add_point(0.2, Color(0.55, 0.45, 0.35, 0.4))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.5, 0.45, 0.4, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	dm.color_ramp = ramp_tex
	_dust.process_material = dm
	_dust.position = Vector2(0, 8)  # round his feet
	add_child(_dust)


## Particles born on a ring (inner..outer x the spin radius) that orbit at
## `turns` turns a second and drift outward at `outward` px/s.
func _swirl_material(inner: float, outer: float, turns: float, outward: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3(0, 0, 1)
	m.emission_ring_height = 0.0
	m.emission_ring_radius = outer
	m.emission_ring_inner_radius = inner
	m.gravity = Vector3.ZERO
	m.orbit_velocity_min = turns * 0.8
	m.orbit_velocity_max = turns * 1.2
	m.radial_velocity_min = outward * 0.5
	m.radial_velocity_max = outward
	m.set_meta("ring", Vector2(inner, outer))
	return m


static func _curve(points: Array) -> CurveTexture:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


## On while the whirlwind shows; the rings follow the spin radius.
func _update_debris() -> void:
	if _debris == null:
		return
	var on := _visible_amount > 0.3
	var radius := get_attack_range() if get_wielder() != null else attack_range
	for particles in [_debris, _dust]:
		if particles.emitting != on:
			particles.emitting = on
		var m := particles.process_material as ParticleProcessMaterial
		var ring: Vector2 = m.get_meta("ring")
		if not is_equal_approx(m.emission_ring_radius, ring.y * radius):
			m.emission_ring_radius = ring.y * radius
			m.emission_ring_inner_radius = ring.x * radius
