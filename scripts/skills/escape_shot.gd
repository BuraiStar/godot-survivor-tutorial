extends ProjectileWeapon
class_name EscapeShot
## Skill gem (Ranger): she fires an ice arrow at an enemy and springs
## backwards, away from it. Where the arrow lands (on the enemy, a wall, or
## at the end of its flight) it bursts in a frost explosion and leaves a
## patch of frozen ground for FIELD_TIME seconds that slows enemies on it.
## Can't be hit mid-jump. Needs a bow.

const JUMP_DISTANCE := 72.0
const JUMP_TIME := 0.4
const JUMP_HEIGHT := 38.0
const BLAST_RADIUS := 38.0  # before attack size
const BLAST_EFFECTIVENESS := 1.0  # of the arrow's hit
const FIELD_RADIUS := 52.0
const FIELD_TIME := 3.0
const FIELD_CHILL := 0.45  # slowed by this much while on it
const BLAST_SHEET := "res://assets/vfx/frost_explosion.json"
const ICE := Color(0.62, 0.9, 1.0)


func _init() -> void:
	weapon_name = "Escape Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.COLD,
		SkillTags.Tag.AREA, SkillTags.Tag.DURATION]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.1
	weapon_speed_multiplier = 0.55
	attack_type = AttackType.RANGED
	attack_range = 200.0
	mana_cost = 7.0
	projectile_speed = 430.0
	projectile_color = ICE
	projectile_sheet = "res://assets/vfx/ice_bolt.json"
	projectile_sprite_scale = 0.55


## No new jump while still in the air.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null or wielder.is_leaping():
		return null
	return super()


func attack(target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var aim := wielder.global_position.direction_to(target.global_position)
	super(target)
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	var ally := wielder as Ally
	if ally != null and ally.move_mode == Ally.Move.STILL:
		return  # totems can't jump
	var land := AscFx.find_spot(wielder.global_position, -aim, JUMP_DISTANCE)
	wielder.lock_facing(signf(aim.x) if absf(aim.x) > 0.1 else 1.0)  # keeps facing the enemy
	wielder.leap_to(land, JUMP_TIME, JUMP_HEIGHT)
	AscFx.flash(wielder.get_parent(), wielder.global_position, "ring", ICE, 12.0, 0.25)


func _setup_projectile(projectile: Projectile, _index: int, _count: int) -> void:
	var blast_damage := projectile.damage * BLAST_EFFECTIVENESS
	var crit := projectile.crit
	var radius := BLAST_RADIUS * get_attack_size()
	var field_radius := FIELD_RADIUS * get_attack_size()
	var groups := projectile.target_groups
	var palette := get_palette()
	var source := get_wielder()
	var weapon_ref: WeakRef = weakref(self)
	projectile.on_end = func(at: Vector2, _last: BaseCharacter) -> void:
		var world: Node = source.get_parent() if is_instance_valid(source) else null
		if world == null:
			return
		var look := HeroAnimator.sheet_frames(BLAST_SHEET)
		SkillPalette.apply(VfxBurst.spawn(world, at, look["frames"], look["fps"], radius / 32.0 * 0.9), palette)
		Lighting.flash(world, at, ICE, radius * 2.5, 0.3)
		var weapon: Weapon = weapon_ref.get_ref()
		for c in BaseCharacter.find_living_near(world.get_tree(), groups, at, radius):
			if weapon != null and weapon.get_wielder() != null:
				weapon._last_roll_crit = crit
				weapon.hit(c, blast_damage)
			else:
				c.take_damage(blast_damage, SkillTags.Tag.COLD, crit)
				Weapon.apply_ailments(c, blast_damage, [SkillTags.Tag.COLD], crit)
		var field := ColdField.new()
		field.radius = field_radius
		field.target_groups = groups
		field.position = at
		world.add_child(field)


## Frozen ground: enemies standing on it are slowed (chilled), for
## FIELD_TIME seconds.
class ColdField extends Node2D:
	const FADE := 0.35
	var radius := 52.0
	var target_groups: Array = []
	var _age := 0.0
	var _tick := 0.0
	var _crystals: Array[Vector3] = []  # x, y (in -1..1), size

	func _ready() -> void:
		z_index = -1  # on the ground, under everyone
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for i in 14:
			var p := Vector2.RIGHT.rotated(randf() * TAU) * sqrt(randf()) * 0.85
			_crystals.append(Vector3(p.x, p.y, randf_range(1.5, 3.5)))

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age >= EscapeShot.FIELD_TIME:
			queue_free()
			return
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.1
			for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, radius):
				# Inside the flattened ellipse it's drawn as.
				var d := c.global_position - global_position
				if Vector2(d.x, d.y / 0.6).length() <= radius:
					c.apply_chill(EscapeShot.FIELD_CHILL, 0.35)
		queue_redraw()

	func _draw() -> void:
		var grow := clampf(_age / 0.15, 0.0, 1.0)
		var alpha := clampf((EscapeShot.FIELD_TIME - _age) / FADE, 0.0, 1.0)
		var r := radius * (0.6 + 0.4 * grow)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, r, Color(0.55, 0.85, 1.0, 0.22 * alpha))
		draw_circle(Vector2.ZERO, r * 0.72, Color(0.75, 0.95, 1.0, 0.16 * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.85, 0.97, 1.0, 0.55 * alpha), 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for c in _crystals:
			var at := Vector2(c.x * r, c.y * r * 0.6)
			var s := c.z * (0.85 + 0.15 * sin(_age * 5.0 + c.x * 9.0))
			var col := Color(0.9, 0.98, 1.0, 0.75 * alpha)
			draw_line(at + Vector2(-s, 0), at + Vector2(s, 0), col, 1.0)
			draw_line(at + Vector2(0, -s), at + Vector2(0, s), col, 1.0)
