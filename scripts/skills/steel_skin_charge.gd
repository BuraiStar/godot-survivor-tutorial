extends Weapon
class_name SteelSkinCharge
## Skill gem (Barbarian): his skin turns to steel and he charges at an
## enemy. For SKIN_TIME seconds he takes 50% less damage and has a shield
## (SHIELD_SHARE of his life) that soaks up hits before his life. The
## charge throws everyone in his path aside and hits them.
## Recast once the steel skin wears off. Needs an axe, sword or mace.

const SKIN_TIME := 5.0
const DAMAGE_TAKEN := 0.5
const SHIELD_SHARE := 0.25  # of max life
const CHARGE_TIME := 0.24
const MAX_CHARGE := 170.0
const OVERSHOOT := 26.0  # charges through the target
const PATH_RADIUS := 18.0
const SHOVE := 38.0
const STEEL := Color(0.78, 0.84, 0.92)

var _skin: SteelSkin


func _init() -> void:
	weapon_name = "Steel Skin Charge"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.DURATION, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.2
	weapon_speed_multiplier = 0.4
	attack_type = AttackType.MELEE
	attack_range = 170.0
	mana_cost = 10.0
	attack_animation = "dash"
	plays_out_in_full = true
	skill_priority = 8


func get_play_out_time() -> float:
	return CHARGE_TIME


## Waits for the steel skin to wear off (and never charges mid-air).
func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null or wielder.is_leaping() or is_instance_valid(_skin):
		return null
	return super()


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	# Steel skin.
	_skin = SteelSkin.new()
	_skin.shield = wielder.max_health * SHIELD_SHARE
	wielder.add_child(_skin)
	AscFx.flash(world, wielder.global_position, "ring", STEEL, 22.0, 0.3)
	# The charge.
	var offset := at - wielder.global_position
	var direction := offset.normalized() if offset.length() > 1.0 else Vector2(wielder.get_facing_x() if wielder.get_facing_x() != 0.0 else 1.0, 0)
	var distance := minf(offset.length() + OVERSHOOT, MAX_CHARGE)
	var ally := wielder as Ally
	if ally != null and ally.move_mode == Ally.Move.STILL:
		distance = 0.0
	var to := wielder.global_position + direction * distance
	if Arena.current != null:
		# Stop short of walls.
		var step := 8.0
		var reach := 0.0
		while reach + step <= distance and Arena.current.is_walkable(wielder.global_position + direction * (reach + step), 7.0):
			reach += step
		to = wielder.global_position + direction * reach
	wielder.lock_facing(signf(direction.x) if absf(direction.x) > 0.1 else 1.0)
	var charge := Charge.new()
	charge.weapon = self
	charge.source = wielder
	charge.direction = direction
	world.add_child(charge)
	wielder.leap_to(to, CHARGE_TIME, 3.0)


## Follows him through the charge, throwing aside and hitting whoever he
## runs into (each once), and leaves a streak of steel behind.
class Charge extends Node2D:
	var weapon: SteelSkinCharge
	var source: BaseCharacter
	var direction := Vector2.RIGHT
	var _age := 0.0
	var _hit := {}
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		z_index = 1

	func _physics_process(delta: float) -> void:
		_age += delta
		if not is_instance_valid(source) or _age > SteelSkinCharge.CHARGE_TIME + 0.25:
			queue_free()
			return
		if _age <= SteelSkinCharge.CHARGE_TIME + 0.02:
			_trail.push_front(source.global_position)
			_run_over()
		elif not _trail.is_empty():
			_trail.pop_back()
		if _trail.size() > 10:
			_trail.pop_back()
		queue_redraw()

	func _run_over() -> void:
		for c in BaseCharacter.find_living_near(get_tree(), source.get_target_groups(), source.global_position, SteelSkinCharge.PATH_RADIUS):
			if _hit.has(c.get_instance_id()):
				continue
			_hit[c.get_instance_id()] = true
			if is_instance_valid(weapon) and weapon.get_wielder() != null:
				weapon.hit(c, weapon.get_damage())
			# Thrown off to whichever side of his path it was on.
			var d := c.global_position - source.global_position
			var aside := direction.orthogonal() * (1.0 if direction.cross(d) >= 0.0 else -1.0)
			if randf() < c.knockback_chance:
				c.apply_knockback((aside * 0.85 + direction * 0.5).normalized(), SteelSkinCharge.SHOVE, 0.0, false, 0.18)
			AscFx.flash(get_parent(), c.global_position, "circle", SteelSkinCharge.STEEL, 8.0, 0.15)

	func _draw() -> void:
		for i in range(1, _trail.size()):
			var f := 1.0 - float(i) / _trail.size()
			var a := _trail[i - 1] - global_position + Vector2(0, -10)
			var b := _trail[i] - global_position + Vector2(0, -10)
			draw_line(a, b, Color(0.85, 0.9, 1.0, 0.55 * f), 9.0 * f)
			draw_line(a + Vector2(0, 8), b + Vector2(0, 8), Color(0.75, 0.7, 0.6, 0.3 * f), 5.0 * f)


## The steel skin on him: half damage taken and a shield for SKIN_TIME
## seconds; whatever is left of the shield goes when it wears off. Glints
## of steel play over him while it lasts.
class SteelSkin extends Node2D:
	var shield := 0.0
	var _age := 0.0
	var _owner: BaseCharacter
	var _given := 0.0

	func _ready() -> void:
		_owner = get_parent() as BaseCharacter
		z_index = 2
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		if _owner != null:
			_owner.damage_taken_multiplier *= SteelSkinCharge.DAMAGE_TAKEN
			_given = shield
			_owner.add_shield(shield)

	func _exit_tree() -> void:
		if _owner != null and is_instance_valid(_owner):
			_owner.damage_taken_multiplier /= SteelSkinCharge.DAMAGE_TAKEN
			# Takes back what's left of this skin's shield.
			var left := minf(_owner.shield, _given)
			if left > 0.0:
				_owner.shield -= left
				_owner.shield_changed.emit(_owner.shield)
		_owner = null

	func _process(delta: float) -> void:
		_age += delta
		if _age >= SteelSkinCharge.SKIN_TIME or _owner == null or _owner.health <= 0.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := clampf((SteelSkinCharge.SKIN_TIME - _age) / 0.4, 0.0, 1.0)
		var has_shield := _owner != null and _owner.shield > 0.0
		# A steel rim round him (brighter while the shield holds).
		draw_set_transform(Vector2(0, -12), 0.0, Vector2(1.0, 1.25))
		draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 32, Color(0.8, 0.88, 1.0, (0.55 if has_shield else 0.25) * fade), 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Glints sliding round.
		for i in 3:
			var a := _age * 2.5 + TAU * i / 3.0
			var at := Vector2(cos(a) * 14.0, -12.0 + sin(a) * 18.0)
			var s := 2.0 + sin(_age * 8.0 + i) * 1.0
			var col := Color(1, 1, 1, 0.8 * fade)
			draw_line(at + Vector2(-s, 0), at + Vector2(s, 0), col, 1.0)
			draw_line(at + Vector2(0, -s), at + Vector2(0, s), col, 1.0)
