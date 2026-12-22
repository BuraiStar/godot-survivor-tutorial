extends ProjectileWeapon
class_name LightningShot
## Skill gem (Ranger): a lightning arrow. When it hits an enemy, lightning
## bursts on through it in a cone (the way the arrow was flying), hitting
## every other enemy inside for the same damage. Can shock. Needs a bow.

const CONE_LENGTH := 110.0  # before attack size
const CONE_HALF_ANGLE := 28.0
const SPARK := Color(1.0, 0.95, 0.55)


func _init() -> void:
	weapon_name = "Lightning Shot"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE, SkillTags.Tag.BOW, SkillTags.Tag.LIGHTNING,
		SkillTags.Tag.AREA]
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true
	damage_effectiveness = 1.15
	weapon_speed_multiplier = 0.7
	attack_type = AttackType.RANGED
	attack_range = 230.0
	mana_cost = 6.0
	projectile_speed = 520.0
	projectile_color = SPARK
	hit_effect_sheets = ["res://assets/vfx/zap_a.json", "res://assets/vfx/zap_b.json", "res://assets/vfx/zap_c.json"]
	hit_effect_scale = 0.8


func _setup_projectile(projectile: Projectile, _index: int, _count: int) -> void:
	var length := CONE_LENGTH * get_attack_size()
	var palette := get_palette()
	projectile.on_hit = func(p: Projectile, target: BaseCharacter, damage: float) -> void:
		if p.get_parent() == null:
			return
		var origin := target.global_position
		var cone := ConeFlash.new()
		cone.direction = p.direction
		cone.length = length
		cone.position = origin
		p.get_parent().add_child(cone)
		var cos_half := cos(deg_to_rad(CONE_HALF_ANGLE))
		for c in BaseCharacter.find_living_near(p.get_tree(), p.target_groups, origin, length):
			if c == target:
				continue
			var d := c.global_position - origin
			if d.length() > 1.0 and d.normalized().dot(p.direction) < cos_half:
				continue
			c.take_damage(damage, SkillTags.Tag.LIGHTNING, p.crit)
			Weapon.apply_ailments(c, damage, p.elements, p.crit)
			if is_instance_valid(p.source) and p.source.health > 0.0:
				p.source.on_hit(c, damage, p.skill if is_instance_valid(p.skill) else null, p.crit)
			AscFx.bolt(p.get_parent(), origin, c.global_position, SPARK if palette == null else palette.get_colour(), 1)


## A fan of crackling light out of the struck enemy, gone in a blink.
class ConeFlash extends Node2D:
	const LIFE := 0.25
	var direction := Vector2.RIGHT
	var length := 110.0
	var _age := 0.0
	var _forks: Array = []  # each a PackedVector2Array

	func _ready() -> void:
		z_index = 2
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		var half := deg_to_rad(LightningShot.CONE_HALF_ANGLE)
		for i in 5:
			var a := direction.angle() + lerpf(-half, half, (i + randf_range(0.2, 0.8)) / 5.0)
			var pts := PackedVector2Array([Vector2.ZERO])
			var steps := 6
			for k in range(1, steps + 1):
				var along := length * k / steps * randf_range(0.85, 1.0)
				pts.append(Vector2.RIGHT.rotated(a + randf_range(-0.12, 0.12)) * along)
			_forks.append(pts)
		Lighting.flash(get_parent(), global_position, LightningShot.SPARK, length * 1.2, 0.2)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var alpha := 1.0 - _age / LIFE
		var half := deg_to_rad(LightningShot.CONE_HALF_ANGLE)
		var fan := PackedVector2Array([Vector2.ZERO])
		var cols := PackedColorArray([Color(1.0, 0.97, 0.7, 0.45 * alpha)])
		for i in 9:
			var a := direction.angle() + lerpf(-half, half, i / 8.0)
			fan.append(Vector2.RIGHT.rotated(a) * length)
			cols.append(Color(1.0, 0.9, 0.4, 0.0))
		draw_polygon(fan, cols)
		for pts in _forks:
			draw_polyline(pts, Color(1.0, 0.95, 0.6, 0.9 * alpha), 1.5)
			draw_polyline(pts, Color(1, 1, 1, 0.7 * alpha), 0.6)
