extends Weapon
class_name FrostOrb
## Skill gem (Witch): sends out an orb of ice that drifts slowly towards an
## enemy for ORB_TIME seconds. As it goes it fires ice shards one at a time
## round all 8 directions, starting straight down and turning anticlockwise
## (down, down-right, right, up-right, up, up-left, left, down-left, then
## round again). Shards are cold: they chill. Up to MAX_ORBS at once.
## Needs a wand or staff.

const ORB_SPEED := 38.0
const ORB_TIME := 4.0
const SHOT_INTERVAL := 0.16
const SHARD_SPEED := 230.0
const SHARD_RANGE := 150.0
const MAX_ORBS := 2
## The 8 directions in firing order: straight down, then anticlockwise as
## seen on screen (y points down, so down-right comes next).
const DIRECTIONS := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(1, -1),
	Vector2(0, -1), Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1)]
const ICE := Color(0.65, 0.92, 1.0)

var _orbs: Array = []


func _init() -> void:
	weapon_name = "Frost Orb"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.PROJECTILE, SkillTags.Tag.DURATION, SkillTags.Tag.COLD]
	required_weapon_types = [Item.WeaponType.WAND, Item.WeaponType.STAFF]
	attack_type = AttackType.SPELL
	min_damage = 5.0
	max_damage = 8.0
	attacks_per_second = 0.5
	attack_range = 220.0
	mana_cost = 9.0


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	_orbs = _orbs.filter(func(o): return is_instance_valid(o))
	if _orbs.size() >= MAX_ORBS:
		_orbs.pop_front().finish()
	var orb := Orb.new()
	orb.weapon = self
	orb.source = wielder
	orb.direction = wielder.global_position.direction_to(at)
	if orb.direction == Vector2.ZERO:
		orb.direction = Vector2.RIGHT
	orb.target_groups = wielder.get_target_groups()
	orb.palette = get_palette()
	orb.size = get_attack_size()
	orb.position = wielder.global_position + Vector2(0, -4)
	wielder.get_parent().add_child(orb)
	_orbs.append(orb)


## One shard, fired from the orb.
func fire_shard(from: Vector2, direction: Vector2, palette: SkillPalette) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var shard := Projectile.new()
	shard.direction = direction.normalized()
	shard.speed = SHARD_SPEED
	shard.damage = get_damage()
	shard.crit = _last_roll_crit
	shard.elements = get_elements()
	shard.damage_type = SkillTags.Tag.COLD
	shard.target_groups = wielder.get_target_groups()
	shard.hit_radius = 7.0 * get_attack_size()
	shard.max_distance = SHARD_RANGE * get_attack_range() / attack_range
	shard.color = ICE
	var look := HeroAnimator.sheet_frames("res://assets/vfx/ice_bolt.json")
	if not look["frames"].is_empty():
		shard.frames = look["frames"]
		shard.frames_per_second = look["fps"]
		shard.sprite_scale = 0.4
	shard.hit_effect_sheets = ["res://assets/vfx/ice_spike.json"]
	shard.hit_effect_scale = 0.35
	shard.source = wielder
	shard.skill = self
	shard.skill_tags = tags
	if palette != null:
		shard.palette = palette
		shard.material = palette.get_material()
	wielder.modify_projectile(shard, self)
	wielder.get_parent().add_child(shard)
	shard.global_position = from


## The orb: a slowly turning ball of ice drifting along, firing shards.
class Orb extends Node2D:
	const FADE := 0.3
	var weapon: FrostOrb
	var source: BaseCharacter
	var direction := Vector2.RIGHT
	var target_groups: Array = []
	var palette: SkillPalette
	var size := 1.0
	var _age := 0.0
	var _next_shot := 0.25
	var _shot_index := 0
	var _ending := -1.0
	var _flash := 0.0

	func finish() -> void:
		if _ending < 0.0:
			_ending = _age

	func _ready() -> void:
		z_index = 2
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		Lighting.attach_glow(self, FrostOrb.ICE, 50.0)

	func _physics_process(delta: float) -> void:
		_age += delta
		_flash = maxf(_flash - delta * 6.0, 0.0)
		if _ending < 0.0 and (_age >= FrostOrb.ORB_TIME or not is_instance_valid(weapon) or weapon.get_wielder() == null):
			finish()
		if _ending >= 0.0:
			if _age - _ending >= FADE:
				queue_free()
			queue_redraw()
			return
		var next := global_position + direction * FrostOrb.ORB_SPEED * delta
		if Arena.current == null or not Arena.current.is_blocked(next):
			global_position = next  # stops against walls, still firing
		_next_shot -= delta
		if _next_shot <= 0.0:
			_next_shot += FrostOrb.SHOT_INTERVAL
			var d: Vector2 = FrostOrb.DIRECTIONS[_shot_index % 8]
			_shot_index += 1
			weapon.fire_shard(global_position, d, palette)
			_flash = 1.0
		queue_redraw()

	func _draw() -> void:
		var alpha := 1.0
		var grow := clampf(_age / 0.2, 0.0, 1.0)
		if _ending >= 0.0:
			alpha = clampf(1.0 - (_age - _ending) / FADE, 0.0, 1.0)
			grow = 1.0 + (1.0 - alpha) * 0.4  # swells as it melts away
		var r := 7.0 * size * grow
		# Shadow on the ground under it.
		draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.25 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# The orb: a soft halo, an icy body, a bright core.
		var bob := Vector2(0, sin(_age * 3.0) * 1.5)
		draw_circle(bob, r * 1.8, Color(0.55, 0.85, 1.0, 0.18 * alpha))
		draw_circle(bob, r, Color(0.6, 0.88, 1.0, 0.85 * alpha))
		draw_circle(bob + Vector2(-r * 0.3, -r * 0.3), r * 0.45, Color(0.95, 1.0, 1.0, 0.9 * alpha))
		# Crystals turning round it.
		for i in 4:
			var a := _age * 1.8 + TAU * i / 4.0
			var at := bob + Vector2(cos(a) * r * 1.5, sin(a) * r * 0.9)
			var s := 2.0 * size
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 1.6), at + Vector2(s, 0), at + Vector2(0, s * 1.6), at + Vector2(-s, 0)]),
				Color(0.85, 0.97, 1.0, 0.85 * alpha))
		# A flash on the side that just fired.
		if _flash > 0.0 and _shot_index > 0:
			var d: Vector2 = FrostOrb.DIRECTIONS[(_shot_index - 1) % 8].normalized()
			draw_circle(bob + d * r, r * 0.5 * _flash + 1.0, Color(1, 1, 1, _flash * alpha))
