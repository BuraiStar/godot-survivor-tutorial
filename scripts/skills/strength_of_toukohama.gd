extends Weapon
class_name StrengthOfToukohama
## Skill gem (Barbarian): he vanishes and reappears behind an enemy, as far
## past it as he was in front (up to MAX_BEHIND px), and the earth explodes
## under the enemy: massive damage in a large area.
## Needs an axe, sword or mace.

const MIN_BEHIND := 30.0  # always appears at least this far past it
const MAX_BEHIND := 70.0  # and at most this far
const RADIUS := 86.0  # before attack size
const BLAST_DELAY := 0.1  # after he appears
const SHEET_BACK := "res://assets/vfx/super_slam_back.json"
const SHEET_FRONT := "res://assets/vfx/super_slam_front.json"
const IMPACT_SHEET := "res://assets/vfx/slam_impact.json"
const DEBRIS_SHEETS := ["res://assets/vfx/quake_a.json", "res://assets/vfx/quake_b.json", "res://assets/vfx/quake_c.json"]
const EARTH := Color(1.0, 0.78, 0.5)


func _init() -> void:
	weapon_name = "Strength of Toukohama"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 3.0
	weapon_speed_multiplier = 0.3
	attack_type = AttackType.MELEE
	attack_range = 150.0
	mana_cost = 14.0
	attack_animation = "dash"
	plays_out_in_full = true
	skill_priority = 9


func get_play_out_time() -> float:
	return BLAST_DELAY + 0.05


func find_target() -> BaseCharacter:
	var wielder := get_wielder()
	if wielder == null or wielder.is_leaping():
		return null
	return super()


func attack(target: BaseCharacter) -> void:
	_dash(target.global_position, target)


func attack_at(at: Vector2) -> void:
	_dash(at, null)


func _dash(at: Vector2, target: BaseCharacter) -> void:
	var wielder := get_wielder()
	var offset := at - wielder.global_position
	var direction := offset.normalized() if offset.length() > 1.0 else Vector2(wielder.get_facing_x() if wielder.get_facing_x() != 0.0 else 1.0, 0)
	var land := at + direction * clampf(offset.length(), MIN_BEHIND, MAX_BEHIND)
	var ally := wielder as Ally
	var blast := Blast.new()
	blast.weapon = self
	blast.source = wielder
	blast.target = target
	blast.at = at
	blast.radius = RADIUS * get_attack_size()
	blast.palette = get_palette()
	wielder.get_parent().add_child(blast)
	if ally != null and ally.move_mode == Ally.Move.STILL:
		blast.go()  # totems can't dash: just the explosion
		return
	# Vanish: a fading copy of him where he stood, a puff of dust.
	var world := wielder.get_parent()
	var ghost := AfterImages.new()
	ghost.source = wielder
	world.add_child(ghost)
	ghost.snapshot()
	var dust := HeroAnimator.sheet_frames(IMPACT_SHEET)
	VfxBurst.spawn(world, wielder.global_position + Vector2(0, 6), dust["frames"], dust["fps"], 0.45, true)
	AscFx.flash(world, wielder.global_position, "implode", EARTH, 16.0, 0.2)
	# Appear behind it, turned to face it.
	if Arena.current != null:
		land = Arena.current.find_open_spot(land, 7.0)
	wielder.global_position = land
	wielder.velocity = Vector2.ZERO
	wielder.lock_facing(-signf(direction.x) if absf(direction.x) > 0.1 else -1.0)
	AscFx.flash(world, land, "ring", EARTH, 14.0, 0.2)
	blast.go()


## The explosion on the enemy, when he has landed behind it.
class Blast extends Node2D:
	var weapon: StrengthOfToukohama
	var source: BaseCharacter
	var target: BaseCharacter
	var at := Vector2.ZERO
	var radius := 66.0
	var palette: SkillPalette
	var _wait := -1.0

	func go() -> void:
		if is_instance_valid(target) and target.health > 0.0:
			at = target.global_position
		_wait = StrengthOfToukohama.BLAST_DELAY

	func _physics_process(delta: float) -> void:
		if _wait < 0.0:
			if not is_instance_valid(source) or source.health <= 0.0:
				queue_free()
			return
		_wait -= delta
		if _wait <= 0.0:
			_explode()
			queue_free()

	func _explode() -> void:
		var world := get_parent()
		var scale_ := radius / 66.0
		var back := HeroAnimator.sheet_frames(StrengthOfToukohama.SHEET_BACK)
		var front := HeroAnimator.sheet_frames(StrengthOfToukohama.SHEET_FRONT)
		var ground := at + Vector2(0, 6)
		SkillPalette.apply(VfxBurst.spawn(world, ground, back["frames"], back["fps"], 1.35 * scale_), palette)
		var top := VfxBurst.spawn(world, ground, front["frames"], front["fps"], 1.35 * scale_)
		if top != null:
			top.z_index = 5
		SkillPalette.apply(top, palette)
		var impact := HeroAnimator.sheet_frames(StrengthOfToukohama.IMPACT_SHEET)
		SkillPalette.apply(VfxBurst.spawn(world, ground, impact["frames"], impact["fps"], 1.2 * scale_), palette)
		for i in 5:
			var look := HeroAnimator.sheet_frames(StrengthOfToukohama.DEBRIS_SHEETS.pick_random())
			var spot := at + Vector2.RIGHT.rotated(TAU * i / 5.0 + randf_range(-0.3, 0.3)) * radius * randf_range(0.45, 0.8)
			VfxBurst.spawn(world, spot, look["frames"], look["fps"], 0.55, true)
		Lighting.flash(world, at, StrengthOfToukohama.EARTH, radius * 2.8, 0.35)
		AscFx.flash(world, at, "ring", StrengthOfToukohama.EARTH, radius, 0.35)
		if not is_instance_valid(source) or source.health <= 0.0:
			return
		var hits: Array = []
		for c in BaseCharacter.find_living_near(get_tree(), source.get_target_groups(), at, radius):
			if is_instance_valid(weapon) and weapon.get_wielder() != null:
				weapon.hit(c, weapon.get_damage())
			hits.append(c)
		if is_instance_valid(weapon) and weapon.get_wielder() != null:
			weapon.trigger_super_slam(at, ground, radius)
			weapon.trigger_volcano(Weapon.sort_by_distance(hits, at))


## Fading copies of him along the dash.
class AfterImages extends Node2D:
	var source: BaseCharacter
	var _age := 0.0
	var _ghosts: Array = []  # [position, sprite, age, frame, flip]

	func _ready() -> void:
		z_index = 0

	## A copy of him as he is now.
	func snapshot() -> void:
		if is_instance_valid(source) and source.sprite != null and source.sprite.texture != null:
			_ghosts.append([source.global_position + source.sprite.position, source.sprite, _age, source.sprite.frame, source.sprite.flip_h])

	func _physics_process(delta: float) -> void:
		_age += delta
		_ghosts = _ghosts.filter(func(g): return _age - g[2] < 0.3)
		if _ghosts.is_empty() and _age > 0.1:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for g in _ghosts:
			var sprite: Sprite2D = g[1]
			if not is_instance_valid(sprite):
				continue
			var alpha: float = (1.0 - (_age - float(g[2])) / 0.3) * 0.6
			var texture := sprite.texture
			var frame_size := texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
			var frame: int = g[3]
			var coords := Vector2(frame % sprite.hframes, frame / sprite.hframes)
			var src := Rect2(coords * frame_size, frame_size)
			if sprite.region_enabled:
				src = sprite.region_rect
				frame_size = src.size
			var size := frame_size * sprite.scale.abs()
			var dst := Rect2(g[0] - global_position - size / 2.0, size)
			if g[4]:
				dst = Rect2(dst.position + Vector2(dst.size.x, 0), Vector2(-dst.size.x, dst.size.y))
			draw_texture_rect_region(texture, dst, src, Color(1.0, 0.85, 0.6, alpha))
