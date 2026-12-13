extends Weapon
class_name LightningStrike
## Skill gem (Barbarian): two crackling slashes cut diagonally through an
## enemy, SLICE_GAP seconds apart (the second crosses the first, making an
## X). Each slash deals lightning damage to everything along it and can
## shock. Needs an axe, sword or mace.

const SLICE_LENGTH := 145.0  # before attack size
const SLICE_WIDTH := 17.0  # enemies this close to the slash's line are hit
const FIRST_SLICE := 0.05
const SLICE_GAP := 0.3
const BOLT := Color(0.7, 0.85, 1.0)


func _init() -> void:
	weapon_name = "Lightning Strike"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.LIGHTNING]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.05  # per slash
	weapon_speed_multiplier = 0.5
	attack_type = AttackType.MELEE
	attack_range = 110.0
	mana_cost = 7.0
	attack_animation = "attack"
	plays_out_in_full = true


func get_play_out_time() -> float:
	return FIRST_SLICE + SLICE_GAP + 0.1


func attack(target: BaseCharacter) -> void:
	_start(target.global_position, target)


func attack_at(at: Vector2) -> void:
	_start(at, null)


func _start(at: Vector2, target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var strike := Strike.new()
	strike.weapon = self
	strike.source = wielder
	strike.target = target
	strike.aim_at = at
	strike.length = SLICE_LENGTH * get_attack_size()
	wielder.get_parent().add_child(strike)


## Runs the two slashes, then frees itself when their light has faded.
class Strike extends Node2D:
	var weapon: LightningStrike
	var source: BaseCharacter
	var target: BaseCharacter
	var aim_at := Vector2.ZERO
	var length := 100.0
	var _age := 0.0
	var _done := 0

	func _physics_process(delta: float) -> void:
		_age += delta
		if _done == 0 and _age >= LightningStrike.FIRST_SLICE:
			_done = 1
			_slice(1.0)
		elif _done == 1 and _age >= LightningStrike.FIRST_SLICE + LightningStrike.SLICE_GAP:
			_done = 2
			if is_instance_valid(source) and source.animator != null and source.animator.has_animation("attack2"):
				source.animator.play_action("attack2", 0.2, 1.0, true)
			_slice(-1.0)
			queue_free()

	## slope 1: top-left to bottom-right; -1: bottom-left to top-right.
	func _slice(slope: float) -> void:
		if not is_instance_valid(source) or source.health <= 0.0 or source.get_parent() == null:
			return
		if is_instance_valid(target) and target.health > 0.0:
			aim_at = target.global_position
		var facing := signf(aim_at.x - source.global_position.x)
		if facing == 0.0:
			facing = 1.0
		var along := Vector2(facing, slope).normalized()  # cuts down and across, the way he faces
		var a := aim_at - along * length / 2.0
		var b := aim_at + along * length / 2.0
		var world := source.get_parent()
		var fx := SlashFx.new()
		fx.from = a
		fx.to = b
		world.add_child(fx)
		Sfx.play_at("imp_thunder", aim_at, -5.0, 0.1, 0.1)
		Lighting.flash(world, aim_at, LightningStrike.BOLT, length * 1.1, 0.2)
		var look := HeroAnimator.sheet_frames(["res://assets/vfx/zap_a.json", "res://assets/vfx/zap_b.json", "res://assets/vfx/zap_c.json"].pick_random())
		for c in BaseCharacter.find_living_near(get_tree(), source.get_target_groups(), aim_at, length / 2.0 + LightningStrike.SLICE_WIDTH):
			var p := Geometry2D.get_closest_point_to_segment(c.global_position, a, b)
			if p.distance_to(c.global_position) > LightningStrike.SLICE_WIDTH:
				continue
			if is_instance_valid(weapon) and weapon.get_wielder() != null:
				weapon.hit(c, weapon.get_damage())
			VfxBurst.spawn(world, c.global_position, look["frames"], look["fps"], 0.6, true)


## One slash: a white-hot cut that races across, with lightning crackling
## along it, fading fast.
class SlashFx extends Node2D:
	const DRAW := 0.06
	const LIFE := 0.32
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var _age := 0.0
	var _zig := PackedVector2Array()

	func _ready() -> void:
		z_index = 4
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_rebuild()

	func _rebuild() -> void:
		_zig = PackedVector2Array()
		var side := (to - from).orthogonal().normalized()
		var steps := 10
		for i in steps + 1:
			var k := float(i) / steps
			var jitter := 0.0 if i == 0 or i == steps else randf_range(-7.0, 7.0)
			_zig.append(from.lerp(to, k) + side * jitter)

	func _process(delta: float) -> void:
		var before := int(_age / 0.05)
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		if int(_age / 0.05) != before:
			_rebuild()  # the lightning flickers
		queue_redraw()

	func _draw() -> void:
		var grow := clampf(_age / DRAW, 0.0, 1.0)
		var fade := clampf(1.0 - (_age - DRAW) / (LIFE - DRAW), 0.0, 1.0)
		var end := from.lerp(to, grow)
		# Glow, then the hot core.
		draw_line(from, end, Color(0.45, 0.65, 1.0, 0.35 * fade), 11.0)
		draw_line(from, end, Color(0.85, 0.93, 1.0, 0.9 * fade), 3.5)
		draw_line(from, end, Color(1, 1, 1, fade), 1.0)
		var shown := PackedVector2Array()
		for i in _zig.size():
			if float(i) / (_zig.size() - 1) <= grow:
				shown.append(_zig[i])
		if shown.size() >= 2:
			draw_polyline(shown, Color(0.75, 0.9, 1.0, 0.85 * fade), 1.5)
