extends Weapon
class_name TotemFlame
## A flame totem's breath (see FlameTotems): a steady stream of fire at the
## closest enemy, kept on that enemy until it dies or gets out of range.
## Spell, fire; can ignite.

const CONE_HALF_ANGLE := 22.0
const MOUTH := Vector2(0, -15)  # the fire bowl on top of the totem
const FIRE_SHEETS := ["res://assets/vfx/fire_burst_a.json", "res://assets/vfx/fire_burst_b.json", "res://assets/vfx/fire_burst_c.json"]


func _init() -> void:
	weapon_name = "Totem Flame"
	tags = [SkillTags.Tag.SPELL, SkillTags.Tag.AREA, SkillTags.Tag.FIRE]
	attack_type = AttackType.SPELL
	min_damage = 2.0  # small and fast: a stream
	max_damage = 3.4
	attacks_per_second = 4.0
	attack_range = 80.0
	mana_cost = 0.0


var _locked: BaseCharacter


## Sticks with its enemy until it dies or gets out of range.
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder != null and is_instance_valid(_locked) and _locked.health > 0.0 \
			and wielder.global_position.distance_to(_locked.global_position) <= get_attack_range():
		return _locked
	_locked = super()
	return _locked


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var origin := wielder.global_position
	var direction := origin.direction_to(at)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var length := get_attack_range() * 1.1
	var breath := Breath.new()
	breath.direction = direction
	breath.length = length
	breath.position = origin + MOUTH
	wielder.get_parent().add_child(breath)
	var cos_half := cos(deg_to_rad(CONE_HALF_ANGLE))
	var hit_any := false
	for c in BaseCharacter.find_living_near(get_tree(), wielder.get_target_groups(), origin, length):
		var d := c.global_position - origin
		if d.length() > 6.0 and d.normalized().dot(direction) < cos_half:
			continue
		hit(c, get_damage())
		hit_any = true
	if hit_any and randf() < 0.3:
		var look := HeroAnimator.sheet_frames(FIRE_SHEETS.pick_random())
		SkillPalette.apply(VfxBurst.spawn(wielder.get_parent(), at, look["frames"], look["fps"], 0.45, true), get_palette())


## Puffs of flame rolling out along the cone, growing and fading.
class Breath extends Node2D:
	const LIFE := 0.45
	var direction := Vector2.RIGHT
	var length := 80.0
	var _age := 0.0
	var _puffs: Array[Vector3] = []  # start delay, side (-1..1), size

	func _ready() -> void:
		z_index = 3
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		for i in 8:
			_puffs.append(Vector3(randf() * 0.15, randf_range(-1.0, 1.0), randf_range(3.0, 6.0)))
		if randf() < 0.35:
			Lighting.flash(get_parent(), global_position + direction * length * 0.5, Color(1.0, 0.6, 0.25), length, 0.3)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var tan_half := tan(deg_to_rad(TotemFlame.CONE_HALF_ANGLE))
		var side := direction.orthogonal()
		for p in _puffs:
			var t := clampf((_age - p.x) / (LIFE - 0.15), 0.0, 1.0)
			if t <= 0.0 or t >= 1.0:
				continue
			var along := length * (1.0 - (1.0 - t) * (1.0 - t))
			var at := direction * along + side * p.y * along * tan_half * 0.8
			var r := p.z * (0.5 + t)
			var heat := 1.0 - t
			draw_circle(at, r, Color(1.0, 0.35 + 0.4 * heat, 0.1 * heat, 0.55 * (1.0 - t)))
			draw_circle(at, r * 0.5, Color(1.0, 0.9, 0.5, 0.7 * heat))
