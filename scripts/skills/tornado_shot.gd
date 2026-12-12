extends ProjectileWeapon
class_name TornadoShot
## Skill gem (Ranger): an arrow at an enemy; where it lands a tornado spins
## up and wanders in loose, random circles (always turning the same way;
## it doesn't follow anyone) for TORNADO_TIME seconds,
## hitting enemies it passes through (each at most every HIT_COOLDOWN
## seconds). Up to MAX_TORNADOES at once. Needs a bow.

const TORNADO_TIME := 4.0
const TORNADO_RADIUS := 18.0  # before attack size
const TORNADO_EFFECTIVENESS := 0.4  # of a hit, per touch
const HIT_COOLDOWN := 0.35
const MAX_TORNADOES := 3
const SHEET := "res://assets/vfx/cyclone.json"
const WIND := Color(0.82, 0.95, 0.88)

var _tornadoes: Array = []


func _init() -> void:
	weapon_name = "Tornado Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.AREA,
		SkillTags.Tag.DURATION, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.0
	weapon_speed_multiplier = 0.6
	attack_type = AttackType.RANGED
	attack_range = 220.0
	mana_cost = 7.0
	projectile_speed = 400.0
	projectile_color = WIND


func _setup_projectile(projectile: Projectile, index: int, _count: int) -> void:
	if index > 0:
		return  # one tornado per shot, however many arrows
	var radius := TORNADO_RADIUS * get_attack_size()
	var groups := projectile.target_groups
	var palette := get_palette()
	var weapon_ref: WeakRef = weakref(self)
	var source := get_wielder()
	projectile.on_end = func(at: Vector2, _last: BaseCharacter) -> void:
		var weapon: TornadoShot = weapon_ref.get_ref()
		if weapon == null or not is_instance_valid(source) or source.get_parent() == null:
			return
		weapon._tornadoes = weapon._tornadoes.filter(func(t): return is_instance_valid(t))
		if weapon._tornadoes.size() >= MAX_TORNADOES:
			weapon._tornadoes.pop_front().finish()
		var tornado := Tornado.new()
		tornado.weapon = weapon
		tornado.source = source
		tornado.radius = radius
		tornado.target_groups = groups
		tornado.palette = palette
		tornado.fallback_damage = weapon.get_damage() * TORNADO_EFFECTIVENESS
		source.get_parent().add_child(tornado)
		tornado.start(at)
		weapon._tornadoes.append(tornado)


## The tornado: its middle drifts slowly at random while the funnel loops
## round it, the loop's size and speed changing all the time.
class Tornado extends Node2D:
	const GROW := 0.25
	const FADE := 0.35
	var weapon: TornadoShot
	var source: BaseCharacter
	var radius := 18.0
	var target_groups: Array = []
	var palette: SkillPalette
	var fallback_damage := 4.0
	var _age := 0.0
	var _centre := Vector2.ZERO
	var _drift := Vector2.ZERO
	var _angle := 0.0
	var _spin := 2.6  # radians per second round the loop (it always keeps its direction)
	var _spin_target := 2.6
	var _loop := 30.0
	var _loop_target := 30.0
	var _last_hit := {}
	var _frames: Array = []
	var _fps := 12.0
	var _dust: Array[Vector3] = []  # angle, height (0..1), speed
	var _ending := -1.0

	func start(at: Vector2) -> void:
		_centre = at
		_angle = randf() * TAU
		_spin = randf_range(2.0, 3.2) * (1.0 if randf() < 0.5 else -1.0)
		_spin_target = _spin
		_drift = Vector2.RIGHT.rotated(randf() * TAU) * 18.0
		_loop = randf_range(20.0, 40.0)
		_loop_target = _loop
		global_position = _centre + Vector2(cos(_angle), sin(_angle) * 0.7) * _loop * 0.2

	func finish() -> void:
		if _ending < 0.0:
			_ending = _age

	func _ready() -> void:
		var look := HeroAnimator.sheet_frames(TornadoShot.SHEET)
		_frames = look["frames"]
		_fps = look["fps"]
		for i in 10:
			_dust.append(Vector3(randf() * TAU, randf(), randf_range(4.0, 8.0)))
		if palette != null:
			material = palette.get_material()

	func _physics_process(delta: float) -> void:
		_age += delta
		if _ending < 0.0 and _age >= TornadoShot.TORNADO_TIME:
			finish()
		if _ending >= 0.0 and _age - _ending >= FADE:
			queue_free()
			return
		# The middle wanders; the loop changes size and speed now and then.
		_drift = _drift.rotated(randf_range(-2.0, 2.0) * delta)
		_centre += _drift * delta
		if randf() < delta * 1.2:
			_loop_target = randf_range(18.0, 48.0)
			_spin_target = signf(_spin) * randf_range(2.0, 3.4)
		_loop = lerpf(_loop, _loop_target, 1.0 - exp(-delta * 2.0))
		_spin = lerpf(_spin, _spin_target, 1.0 - exp(-delta * 1.5))  # eases to its new speed
		_angle += _spin * delta
		var growing := clampf(_age / 0.6, 0.2, 1.0)  # the loop opens up after it lands
		var next := _centre + Vector2(cos(_angle), sin(_angle) * 0.7) * _loop * growing
		if Arena.current != null and not Arena.current.is_walkable(next, 6.0):
			_drift = -_drift  # bounce off walls
			_centre += _drift * delta * 2.0
		else:
			global_position = next
		if _ending < 0.0:
			_hit_touching()
		queue_redraw()

	func _hit_touching() -> void:
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
			var id := c.get_instance_id()
			if _age - float(_last_hit.get(id, -10.0)) < TornadoShot.HIT_COOLDOWN:
				continue
			_last_hit[id] = _age
			if is_instance_valid(weapon) and weapon.get_wielder() != null:
				weapon.hit(c, weapon.get_damage() * TornadoShot.TORNADO_EFFECTIVENESS)
			else:
				c.take_damage(fallback_damage, SkillTags.Tag.PHYSICAL)

	func _draw() -> void:
		var alpha := clampf(_age / TornadoShot.TORNADO_TIME * 20.0, 0.0, 1.0)
		if _ending >= 0.0:
			alpha *= clampf(1.0 - (_age - _ending) / FADE, 0.0, 1.0)
		var size := radius / 18.0 * clampf(_age / GROW, 0.3, 1.0)
		# Shadow on the ground.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2(0, 2), 12.0 * size, Color(0, 0, 0, 0.25 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# The funnel: the wind sheet, stretched upwards.
		if not _frames.is_empty():
			var frame: Texture2D = _frames[int(_age * _fps * 1.5) % _frames.size()]
			var w := 40.0 * size
			var h := 56.0 * size
			draw_texture_rect(frame, Rect2(-w / 2.0, -h + 6.0, w, h), false, Color(1, 1, 1, 0.9 * alpha))
		# Dust whipping round its foot.
		for d in _dust:
			var a := d.x + _age * d.z
			var hgt := fmod(d.y + _age * 0.6, 1.0)
			var r := (6.0 + 10.0 * hgt) * size
			var at := Vector2(cos(a) * r, sin(a) * r * 0.35 - hgt * 34.0 * size)
			draw_circle(at, 1.2, Color(0.85, 0.82, 0.72, 0.6 * alpha * (1.0 - hgt)))
