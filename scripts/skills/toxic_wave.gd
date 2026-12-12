extends Weapon
class_name ToxicWave
## Skill gem (Ranger): she shoots a poison arrow into the ground in front of
## her. A wave of toxic sludge bursts out of it and rolls on along her aim
## for WAVE_LENGTH px, hitting each enemy it passes (chaos damage) and
## poisoning it. Behind it the wave leaves a trail of poison puddles that
## last PUDDLE_TIME seconds and keep poisoning anyone standing in them.
## Stops at walls. Needs a bow.

const ARROW_DISTANCE := 34.0  # the arrow strikes the ground this far ahead
const ARROW_TIME := 0.1
const WAVE_SPEED := 240.0
const WAVE_LENGTH := 230.0  # before range bonuses
const WAVE_HALF_WIDTH := 22.0  # before attack size
const PUDDLE_SPACING := 20.0
const PUDDLE_RADIUS := 16.0  # before attack size
const PUDDLE_TIME := 2.5
## Poison: a share of the wave's hit as damage per second.
const WAVE_POISON := 0.35
const WAVE_POISON_TIME := 3.0
const PUDDLE_POISON := 0.25  # refreshed while standing in a puddle
const PUDDLE_POISON_TIME := 1.0
const SLUDGE_DARK := Color(0.12, 0.3, 0.06)
const SLUDGE := Color(0.35, 0.75, 0.12)
const SLUDGE_LIGHT := Color(0.7, 1.0, 0.35)


func _init() -> void:
	weapon_name = "Toxic Wave"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.BOW, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.CHAOS]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 0.85
	weapon_speed_multiplier = 0.55
	attack_type = AttackType.RANGED
	attack_range = 200.0
	mana_cost = 8.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var direction := wielder.global_position.direction_to(at)
	if direction == Vector2.ZERO:
		direction = Vector2(wielder.get_facing_x() if wielder.get_facing_x() != 0.0 else 1.0, 0)
	var wave := Wave.new()
	wave.weapon = self
	wave.source = wielder
	wave.direction = direction
	wave.length = WAVE_LENGTH * get_attack_range() / attack_range
	wave.half_width = WAVE_HALF_WIDTH * get_attack_size()
	wave.puddle_radius = PUDDLE_RADIUS * get_attack_size()
	wave.target_groups = wielder.get_target_groups()
	wave.palette = get_palette()
	wave.fallback_damage = get_damage()
	wave.position = wielder.global_position
	wielder.get_parent().add_child(wave)


## The arrow into the ground, then the rolling wave of sludge.
class Wave extends Node2D:
	var weapon: ToxicWave
	var source: BaseCharacter
	var direction := Vector2.RIGHT
	var length := 230.0
	var half_width := 22.0
	var puddle_radius := 16.0
	var target_groups: Array = []
	var palette: SkillPalette
	var fallback_damage := 5.0
	var _age := 0.0
	var _start := Vector2.ZERO  # where the arrow struck
	var _landed := false
	var _travelled := 0.0
	var _next_puddle := 0.0
	var _hit := {}
	var _stopped := -1.0  # time the wave broke (wall or end of its run)
	var _drops: Array[Vector3] = []  # splashes ahead of the front: across, ahead, age

	func _ready() -> void:
		z_index = 1
		if palette != null:
			material = palette.get_material()

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age < ToxicWave.ARROW_TIME:
			queue_redraw()
			return
		if not _landed:
			_landed = true
			_start = global_position + direction * ToxicWave.ARROW_DISTANCE
			if is_instance_valid(source) and source.get_parent() != null:
				AscFx.flash(source.get_parent(), _start, "ring", ToxicWave.SLUDGE_LIGHT, 14.0, 0.25)
		if _stopped >= 0.0:
			if _age - _stopped > 0.3:
				queue_free()
			queue_redraw()
			return
		var step := ToxicWave.WAVE_SPEED * delta
		var front := _start + direction * (_travelled + step)
		if Arena.current != null and Arena.current.is_blocked(front):
			_stopped = _age  # breaks against the wall
			queue_redraw()
			return
		_travelled += step
		# Puddles left behind it.
		while _next_puddle <= _travelled:
			_drop_puddle(_start + direction * _next_puddle + direction.orthogonal() * randf_range(-5.0, 5.0))
			_next_puddle += ToxicWave.PUDDLE_SPACING
		_hit_front(_start + direction * _travelled)
		if _travelled >= length:
			_stopped = _age
		# Splashes thrown ahead of the front.
		if randf() < delta * 30.0:
			_drops.append(Vector3(randf_range(-1.0, 1.0), randf_range(2.0, 8.0), 0.0))
		for i in _drops.size():
			_drops[i].z += delta
		_drops = _drops.filter(func(d): return d.z < 0.25)
		queue_redraw()

	func _hit_front(front: Vector2) -> void:
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, front, half_width + 10.0):
			var id := c.get_instance_id()
			if _hit.has(id):
				continue
			var d := c.global_position - front
			if absf(d.dot(direction)) > 12.0 or absf(d.cross(direction)) > half_width:
				continue
			_hit[id] = true
			var damage := fallback_damage
			if is_instance_valid(weapon) and weapon.get_wielder() != null:
				damage = weapon.get_damage()
				weapon.hit(c, damage)
			else:
				c.take_damage(damage, SkillTags.Tag.CHAOS)
			if c.health > 0.0:
				c.apply_dot("poison", damage * ToxicWave.WAVE_POISON, ToxicWave.WAVE_POISON_TIME)

	func _drop_puddle(at: Vector2) -> void:
		if not is_instance_valid(source) or source.get_parent() == null:
			return
		if Arena.current != null and Arena.current.is_blocked(at):
			return
		var puddle := PoisonPuddle.new()
		puddle.radius = puddle_radius * randf_range(0.85, 1.15)
		puddle.target_groups = target_groups
		puddle.dps = fallback_damage * ToxicWave.PUDDLE_POISON
		puddle.position = at
		source.get_parent().add_child(puddle)

	func _draw() -> void:
		if _age < ToxicWave.ARROW_TIME:
			# The arrow, diving into the ground ahead of her.
			var k := _age / ToxicWave.ARROW_TIME
			var tip := direction * ToxicWave.ARROW_DISTANCE * k + Vector2(0, -10.0 * (1.0 - k))
			draw_line(tip - direction * 10.0 + Vector2(0, -3), tip, ToxicWave.SLUDGE_LIGHT, 1.5)
			return
		var front := _start - global_position + direction * _travelled
		var side := direction.orthogonal()
		var alpha := 1.0
		var swell := clampf((_age - ToxicWave.ARROW_TIME) / 0.12, 0.3, 1.0)  # rises out of the arrow's hole
		if _stopped >= 0.0:
			var k := clampf((_age - _stopped) / 0.3, 0.0, 1.0)
			alpha = 1.0 - k
			swell *= 1.0 - 0.5 * k  # collapses
		var w := half_width * swell
		# The surge: a bulge of sludge across the front, darker at its foot.
		var n := 9
		for i in n:
			var across := lerpf(-1.0, 1.0, float(i) / (n - 1))
			var bulge := 1.0 - across * across  # tallest in the middle
			var at := front + side * across * w - direction * (1.0 - bulge) * 8.0
			var r := (5.0 + 4.0 * bulge) * swell
			var wobble := sin(_age * 20.0 + i * 1.7) * 1.2
			draw_circle(at + Vector2(0, 2), r + 1.5, Color(ToxicWave.SLUDGE_DARK, 0.85 * alpha))
			draw_circle(at + Vector2(0, -bulge * 6.0 * swell + wobble), r, Color(ToxicWave.SLUDGE, 0.9 * alpha))
			draw_circle(at + Vector2(-1, -bulge * 8.0 * swell + wobble - r * 0.35), r * 0.45, Color(ToxicWave.SLUDGE_LIGHT, 0.85 * alpha))
		# Splashes flung ahead.
		for d in _drops:
			var t := d.z / 0.25
			var at := front + side * d.x * w + direction * d.y * (1.0 + t * 1.5) + Vector2(0, -14.0 * t * (1.0 - t) * 4.0 * 0.5)
			draw_circle(at, 1.6 * (1.0 - t * 0.5), Color(ToxicWave.SLUDGE_LIGHT, 0.9 * alpha * (1.0 - t)))


## A puddle of poison: spreads, bubbles and gives off fumes for
## PUDDLE_TIME seconds, poisoning anyone standing in it, then dries up.
class PoisonPuddle extends Node2D:
	const GROW := 0.15
	const FADE := 0.45
	var radius := 16.0
	var target_groups: Array = []
	var dps := 2.0
	var _age := 0.0
	var _tick := 0.0
	var _blobs: Array[Vector3] = []  # lumps round the edge: angle, distance, size
	var _bubbles: Array[Vector3] = []  # x, y (-1..1), age

	func _ready() -> void:
		z_index = -1  # on the floor, under everyone
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for i in 6:
			_blobs.append(Vector3(randf() * TAU, randf_range(0.7, 1.0), randf_range(0.3, 0.5)))

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= ToxicWave.PUDDLE_TIME:
			queue_free()
			return
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.2
			for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius + 4.0):
				var d := c.global_position - global_position
				if Vector2(d.x, d.y / 0.55).length() <= radius + 4.0:
					c.apply_dot("poison", dps, ToxicWave.PUDDLE_POISON_TIME)
		if randf() < delta * 6.0:
			var p := Vector2.RIGHT.rotated(randf() * TAU) * randf() * 0.7
			_bubbles.append(Vector3(p.x, p.y, 0.0))
		for i in _bubbles.size():
			_bubbles[i].z += delta
		_bubbles = _bubbles.filter(func(b): return b.z < 0.6)
		queue_redraw()

	func _draw() -> void:
		var grow := clampf(_age / GROW, 0.0, 1.0)
		var left := ToxicWave.PUDDLE_TIME - _age
		var fade := clampf(left / FADE, 0.0, 1.0)
		var r := radius * (0.4 + 0.6 * grow) * (0.6 + 0.4 * fade)
		var size := Vector2(r, r * 0.55)
		_ellipse(Vector2.ZERO, size + Vector2(1.5, 1.0), Color(ToxicWave.SLUDGE_DARK, 0.7 * fade))
		_ellipse(Vector2.ZERO, size, Color(ToxicWave.SLUDGE, 0.55 * fade))
		for b in _blobs:
			_ellipse(Vector2(cos(b.x) * size.x, sin(b.x) * size.y) * b.y, size * b.z, Color(ToxicWave.SLUDGE, 0.55 * fade))
		_ellipse(Vector2(-r * 0.25, -r * 0.15), size * Vector2(0.35, 0.3), Color(ToxicWave.SLUDGE_LIGHT, 0.45 * fade))
		for b in _bubbles:
			var t := b.z / 0.6
			var at := Vector2(b.x * size.x, b.y * size.y)
			if t < 0.6:
				draw_arc(at, 1.0 + t * 2.0, 0.0, TAU, 8, Color(ToxicWave.SLUDGE_LIGHT, 0.8 * fade), 1.0)
			else:
				# Popped: a wisp of fumes rising.
				var k := (t - 0.6) / 0.4
				draw_circle(at + Vector2(0, -6.0 * k), 1.5 + k, Color(0.6, 0.9, 0.35, 0.35 * (1.0 - k) * fade))

	func _ellipse(at: Vector2, size: Vector2, colour: Color) -> void:
		draw_set_transform(at, 0.0, Vector2(1.0, size.y / maxf(size.x, 0.01)))
		draw_circle(Vector2.ZERO, size.x, colour)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
