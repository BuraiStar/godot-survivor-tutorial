extends Weapon
class_name WhirlingAxes
## Skill gem (Barbarian): AXES axes spin around him for DURATION seconds,
## hitting every enemy they touch (each axe hits the same enemy at most
## every HIT_COOLDOWN seconds). Attack speed makes them spin faster and
## hit more often. Recast when they run out and an enemy is
## near. Needs an axe, sword or mace.

const AXES := 3
const DURATION := 6.0
const ORBIT_RADIUS := 40.0  # before attack size
const ORBIT_SPEED := 7.5  # radians per second round him, before attack speed
const AXE_HIT_RADIUS := 11.0
const HIT_COOLDOWN := 0.4


func _init() -> void:
	weapon_name = "Whirling Axes"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.DURATION, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.5
	weapon_speed_multiplier = 1.0
	attack_type = AttackType.MELEE
	attack_range = 100.0
	mana_cost = 10.0
	attack_animation = "summon"


var _orbit: Orbit


## Waits while the last cast's axes are still spinning.
func find_target() -> BaseCharacter:
	if is_instance_valid(_orbit):
		return null
	return super()


func attack(_target: BaseCharacter) -> void:
	var wielder := get_wielder()
	_orbit = Orbit.new()
	_orbit.weapon = self
	_orbit.source = wielder
	_orbit.radius = ORBIT_RADIUS * get_attack_size()
	_orbit.target_groups = wielder.get_target_groups()
	_orbit.fallback_damage = get_damage()
	wielder.add_child(_orbit)


## The spinning axes, carried along with him.
class Orbit extends Node2D:
	const AXE := preload("res://assets/vfx/spin_axe.png")
	const SPIN := 16.0  # each axe's own spin (radians per second)
	const GROW := 0.25  # the axes fly out from him at the start
	const FADE := 0.3

	var weapon: Weapon
	var source: BaseCharacter
	var radius := 40.0
	var target_groups: Array = []
	var fallback_damage := 5.0
	var _age := 0.0
	var _angle := 0.0  # how far round they've gone
	var _cooldown := WhirlingAxes.HIT_COOLDOWN
	var _last_hit := {}  # "axe index:enemy id" -> time of last hit

	func _ready() -> void:
		z_index = 1
		position = Vector2(0, -6)  # round his middle, not his feet

	func _physics_process(delta: float) -> void:
		_age += delta
		var speed: float = weapon.get_animation_speed() if is_instance_valid(weapon) and weapon.get_wielder() != null else 1.0
		_angle += delta * WhirlingAxes.ORBIT_SPEED * speed
		_cooldown = WhirlingAxes.HIT_COOLDOWN / speed
		if _age >= WhirlingAxes.DURATION + FADE or not is_instance_valid(source) or source.health <= 0.0:
			queue_free()
			return
		if _age <= WhirlingAxes.DURATION:
			_hit_touching()
		queue_redraw()

	func _current_radius() -> float:
		var r := radius * clampf(_age / GROW, 0.0, 1.0)
		if _age > WhirlingAxes.DURATION:
			r *= 1.0 + (_age - WhirlingAxes.DURATION) / FADE * 0.6  # fly off as they fade
		return r

	func _axe_offset(i: int) -> Vector2:
		var angle := _angle + TAU * i / WhirlingAxes.AXES
		# Flattened a little: a circle on the ground seen at an angle.
		return Vector2(cos(angle), sin(angle) * 0.75) * _current_radius()

	func _hit_touching() -> void:
		var hit_radius := WhirlingAxes.AXE_HIT_RADIUS
		for i in WhirlingAxes.AXES:
			var at := global_position + _axe_offset(i)
			for c in BaseCharacter.find_living_near(get_tree(), target_groups, at, hit_radius):
				var key := "%d:%d" % [i, c.get_instance_id()]
				if _age - float(_last_hit.get(key, -10.0)) < _cooldown:
					continue
				_last_hit[key] = _age
				var damage := fallback_damage
				var crit := false
				if is_instance_valid(weapon) and weapon.get_wielder() != null:
					damage = weapon.get_damage()
					crit = weapon._last_roll_crit
					weapon.hit(c, damage)
				else:
					c.take_damage(damage, SkillTags.Tag.PHYSICAL, crit)

	func _draw() -> void:
		var alpha := 1.0
		if _age > WhirlingAxes.DURATION:
			alpha = clampf(1.0 - (_age - WhirlingAxes.DURATION) / FADE, 0.0, 1.0)
		var size := AXE.get_size()
		for i in WhirlingAxes.AXES:
			var at := _axe_offset(i)
			# A faint blur arc behind each axe.
			for k in range(1, 4):
				var back := Vector2(cos(_angle + TAU * i / WhirlingAxes.AXES - k * 0.12),
					sin(_angle + TAU * i / WhirlingAxes.AXES - k * 0.12) * 0.75) * _current_radius()
				draw_circle(back, 5.0 - k, Color(0.85, 0.9, 1.0, 0.18 * alpha / k))
			draw_set_transform(at, _age * SPIN + i, Vector2.ONE)
			draw_texture(AXE, -size / 2.0, Color(1, 1, 1, alpha))
			draw_set_transform(Vector2.ZERO)
