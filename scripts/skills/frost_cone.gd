extends Weapon
class_name FrostCone
## Skill gem (Ranger): she draws the bow for CHARGE seconds while frost
## gathers on the arrow, then looses a lance of frost: a very thin, very long
## cone. Everything in it takes cold damage and is deeply chilled (slowed a
## lot), with a big push towards freezing. Needs a bow.

const CHARGE := 0.2
const HALF_ANGLE := 10.0  # degrees either side of the aim
const MIN_HALF_WIDTH := 7.0  # px: close in, the cone is at least this wide
const LENGTH_SHARE := 1.25  # its reach, x the skill's range
const DEEP_CHILL := 0.6
const DEEP_CHILL_TIME := 3.0
const FREEZE_PUSHES := 3  # extra freeze build-up, as if hit this many more times
const ICE := Color(0.65, 0.92, 1.0)


func _init() -> void:
	weapon_name = "Frost Cone"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.BOW, SkillTags.Tag.AREA, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.5
	weapon_speed_multiplier = 0.5
	attack_type = AttackType.RANGED
	attack_range = 260.0
	mana_cost = 8.0
	plays_out_in_full = true  # holds the draw: no other skill mid-charge


func get_play_out_time() -> float:
	return CHARGE + 0.05


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position, target)


func attack_at(at: Vector2, target: BaseCharacter = null) -> void:
	var wielder := get_wielder()
	var charge := Charge.new()
	charge.weapon = self
	charge.source = wielder
	charge.target = target
	charge.aim_at = at
	charge.length = get_attack_range() * LENGTH_SHARE
	charge.palette = get_palette()
	wielder.get_parent().add_child(charge)
	charge.global_position = wielder.global_position


## Everyone in the thin cone from origin along direction.
static func in_cone(tree: SceneTree, groups: Array, origin: Vector2, direction: Vector2, length: float) -> Array[BaseCharacter]:
	var result: Array[BaseCharacter] = []
	var tan_half := tan(deg_to_rad(HALF_ANGLE))
	for c in BaseCharacter.find_living(tree, groups):
		var d := c.global_position - origin
		var along := d.dot(direction)
		if along < 0.0 or along > length:
			continue
		var across := absf(d.cross(direction))
		if across <= maxf(along * tan_half, MIN_HALF_WIDTH) + 4.0:
			result.append(c)
	return result


## The draw: frost motes gather on the arrow tip, then it fires and the
## cone of frost streaks out and fades.
class Charge extends Node2D:
	const SHOW := 0.35
	var weapon: FrostCone
	var source: BaseCharacter
	var target: BaseCharacter
	var aim_at := Vector2.ZERO
	var length := 300.0
	var palette: SkillPalette
	var _age := 0.0
	var _fired := false
	var _direction := Vector2.RIGHT
	var _shards: Array[Vector3] = []  # along (0..1), across (-1..1), speed

	func _ready() -> void:
		z_index = 2
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	func _physics_process(delta: float) -> void:
		_age += delta
		if not is_instance_valid(source) or source.health <= 0.0:
			queue_free()
			return
		if not _fired:
			global_position = source.global_position + Vector2(0, -6)
			if is_instance_valid(target) and target.health > 0.0:
				aim_at = target.global_position
			_direction = global_position.direction_to(aim_at)
			if _direction == Vector2.ZERO:
				_direction = Vector2.RIGHT
			if _age >= FrostCone.CHARGE:
				_fire()
		elif _age >= FrostCone.CHARGE + SHOW:
			queue_free()
			return
		queue_redraw()

	func _fire() -> void:
		_fired = true
		for i in 22:
			_shards.append(Vector3(randf_range(0.05, 1.0), randf_range(-1.0, 1.0), randf_range(0.6, 1.4)))
		var world := get_parent()
		Lighting.flash(world, global_position + _direction * 20.0, FrostCone.ICE, 60.0, 0.2)
		var hits := FrostCone.in_cone(get_tree(), source.get_target_groups(), global_position, _direction, length)
		var look := HeroAnimator.sheet_frames("res://assets/vfx/ice_spike.json")
		for c in hits:
			if not is_instance_valid(weapon) or weapon.get_wielder() == null:
				break
			var damage := weapon.get_damage()
			weapon.hit(c, damage)
			if c.health > 0.0:
				c.apply_chill(FrostCone.DEEP_CHILL, FrostCone.DEEP_CHILL_TIME)
				for k in FrostCone.FREEZE_PUSHES:
					c.add_freeze_buildup(damage)
			SkillPalette.apply(VfxBurst.spawn(world, c.global_position, look["frames"], look["fps"], 0.5, true), palette)

	func _draw() -> void:
		var tan_half := tan(deg_to_rad(FrostCone.HALF_ANGLE))
		if not _fired:
			# Motes spiral in on the arrow tip.
			var tip := _direction * 12.0
			var k := _age / FrostCone.CHARGE
			for i in 7:
				var a := TAU * i / 7.0 + _age * 9.0
				var r := 16.0 * (1.0 - k) + 2.0
				draw_circle(tip + Vector2(cos(a), sin(a)) * r, 1.2, Color(0.85, 0.97, 1.0, 0.5 + 0.5 * k))
			draw_circle(tip, 1.5 + 2.5 * k, Color(0.8, 0.95, 1.0, 0.8))
			return
		var t := clampf((_age - FrostCone.CHARGE) / SHOW, 0.0, 1.0)
		var reach := length * minf(t / 0.25, 1.0)  # streaks out fast
		var alpha := 1.0 - t * t
		var side := _direction.orthogonal()
		var far_half := maxf(reach * tan_half, FrostCone.MIN_HALF_WIDTH)
		var near_half := FrostCone.MIN_HALF_WIDTH * 0.5
		var end := _direction * reach
		var poly := PackedVector2Array([side * near_half, end + side * far_half, end - side * far_half, -side * near_half])
		var cols := PackedColorArray([Color(0.8, 0.96, 1.0, 0.55 * alpha), Color(0.5, 0.8, 1.0, 0.05 * alpha),
			Color(0.5, 0.8, 1.0, 0.05 * alpha), Color(0.8, 0.96, 1.0, 0.55 * alpha)])
		draw_polygon(poly, cols)
		# Bright core line and the cone's edges.
		draw_line(Vector2.ZERO, end * 0.9, Color(0.95, 1.0, 1.0, 0.85 * alpha), 1.5)
		draw_line(side * near_half, end + side * far_half, Color(0.75, 0.93, 1.0, 0.45 * alpha), 1.0)
		draw_line(-side * near_half, end - side * far_half, Color(0.75, 0.93, 1.0, 0.45 * alpha), 1.0)
		# Ice shards racing along it.
		for s in _shards:
			var along := fmod(s.x + t * s.z * 0.6, 1.0) * reach
			var half := maxf(along * tan_half, FrostCone.MIN_HALF_WIDTH * 0.5)
			var at := _direction * along + side * s.y * half * 0.8
			draw_line(at, at + _direction * 6.0, Color(0.9, 0.98, 1.0, 0.8 * alpha), 1.0)
