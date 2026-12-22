extends Weapon
class_name EarthWall
## Skill gem (Barbarian): he stamps and a wall of stone bursts out of the
## ground beside the biggest group of enemies near his target (on its left
## or right, at random). Enemies where it rises are shoved out of its way
## and stunned. After a moment it topples over onto the group, crushing
## everything it lands on and stunning what survives.
## Needs an axe, sword or mace.

## Wall size before attack size: its length (along the ground), how tall it
## stands (= how far it reaches when it falls) and how thick it is.
const LENGTH := 120.0
const HEIGHT := 112.0
const THICKNESS := 34.0
## Looks for a group within this of the target; neighbours this close count.
const SEARCH := 130.0
const GROUP_RADIUS := 65.0
## Enemies on its foot line are thrown this far sideways, in a little hop.
const PUSH := 46.0
const PUSH_TIME := 0.3
const PUSH_HOP := 16.0
const PUSH_STUN := 1.2
const CRUSH_STUN := 1.5


func _init() -> void:
	weapon_name = "Earth Wall"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 2.4
	weapon_speed_multiplier = 0.35
	attack_type = AttackType.MELEE
	attack_range = 230.0
	mana_cost = 12.0
	cast_animation = "quake"


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var groups := wielder.get_target_groups()
	var group := Crowd.densest(get_tree(), groups, at, SEARCH, GROUP_RADIUS)
	var centre: Vector2 = group["point"] if group["point"] != Vector2.INF else at
	var size := get_attack_size()
	var wall := Wall.new()
	wall.weapon = self
	wall.source = wielder
	wall.side = 1.0 if randf() < 0.5 else -1.0  # 1: stands on the left, falls right
	wall.length = LENGTH * size
	wall.height = HEIGHT * size
	wall.thickness = THICKNESS * size
	wall.damage = get_damage()
	wall.crit = _last_roll_crit
	wall.elements = get_elements()
	wall.damage_type = get_main_damage_type()
	wall.target_groups = groups
	wall.palette = get_palette()
	# Its foot is far enough from the group's middle that, fallen, it covers it.
	wall.position = centre - Vector2(wall.side * wall.height * 0.45, 0)
	wielder.get_parent().add_child(wall)


## The wall: rises (shoving), stands, topples (crushing), lies cracked, crumbles.
## Drawn as a slab hinged on its foot line (vertical, through position):
## standing you see its top and the end facing you; as it tips over its
## broad face turns up until it lies flat over the ground it fell on.
class Wall extends Node2D:
	const RISE := 0.3
	const STAND := 0.35
	const FALL := 0.3
	const LIE := 0.45
	const CRUMBLE := 0.35
	const DUST_SHEET := "res://assets/vfx/slam_impact.json"
	const DEBRIS_SHEETS := ["res://assets/vfx/quake_a.json", "res://assets/vfx/quake_b.json", "res://assets/vfx/quake_c.json"]
	const ROCK_DARK := Color8(58, 44, 38)
	const ROCK := Color8(98, 78, 64)
	const ROCK_LIGHT := Color8(138, 112, 90)
	const ROCK_TOP := Color8(162, 136, 108)
	const CRACK := Color8(36, 26, 24)

	var weapon: Weapon
	var source: BaseCharacter
	var side := 1.0
	var length := 120.0
	var height := 86.0
	var thickness := 14.0
	var damage := 0.0
	var crit := false
	var elements: Array = []
	var damage_type: int = SkillTags.Tag.PHYSICAL
	var target_groups: Array = []
	var palette: SkillPalette
	var _age := 0.0
	var _landed := false
	var _pushed := {}  # instance id -> true (shoved once)
	var _hops: Array = []  # [character, seconds into its hop]
	var _bricks: Array[Vector3] = []  # crack lines across the face: u, v, length

	func _ready() -> void:
		z_index = 6  # in front of the crowd it towers over
		for i in 9:
			_bricks.append(Vector3(randf(), randf(), randf_range(0.15, 0.35)))
		var look := HeroAnimator.sheet_frames(DEBRIS_SHEETS.pick_random())
		for i in 3:
			var at := global_position + Vector2(0, (i - 1) * length * 0.35)
			VfxBurst.spawn(get_parent(), at, look["frames"], look["fps"], 0.55, true)

	func _physics_process(delta: float) -> void:
		_age += delta
		if _age < RISE + 0.05:
			_shove()
		_update_hops(delta)
		if not _landed and _age >= RISE + STAND + FALL:
			_landed = true
			_crash()
		if _age >= RISE + STAND + FALL + LIE + CRUMBLE:
			queue_free()
		queue_redraw()

	## Anyone standing where it rises is pushed off its foot line (to
	## whichever side they're on) and stunned.
	func _shove() -> void:
		var reach := thickness / 2.0 + 14.0
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, global_position, length / 2.0 + reach):
			var offset := c.global_position - global_position
			if absf(offset.x) > reach or absf(offset.y) > length / 2.0 or _pushed.has(c.get_instance_id()):
				continue
			_pushed[c.get_instance_id()] = true
			var away := signf(offset.x) if absf(offset.x) > 0.5 else -side
			c.apply_knockback(Vector2(away, 0), EarthWall.PUSH, 0.0, false, EarthWall.PUSH_TIME)
			c.apply_stun(EarthWall.PUSH_STUN)
			_hops.append([c, 0.0])
			var dust := HeroAnimator.sheet_frames(DUST_SHEET)
			VfxBurst.spawn(get_parent(), c.global_position, dust["frames"], dust["fps"], 0.35, true)

	## Shoved enemies are flung up a little and land beside the wall.
	func _update_hops(delta: float) -> void:
		for i in range(_hops.size() - 1, -1, -1):
			var c: BaseCharacter = _hops[i][0]
			_hops[i][1] += delta
			var t: float = _hops[i][1] / EarthWall.PUSH_TIME
			if not is_instance_valid(c) or c.health <= 0.0 or t >= 1.0:
				if is_instance_valid(c):
					c.air_lift = 0.0
				_hops.remove_at(i)
				continue
			c.air_lift = sin(PI * t) * EarthWall.PUSH_HOP

	func _exit_tree() -> void:
		for h in _hops:
			if is_instance_valid(h[0]):
				h[0].air_lift = 0.0

	## Lands flat: everything under it is crushed and stunned.
	func _crash() -> void:
		var world := get_parent()
		var area := Rect2(global_position.x + minf(0.0, side * height), global_position.y - length / 2.0 - 6.0,
			height, length + 12.0)
		for c in BaseCharacter.find_living_near(get_tree(), target_groups, area.get_center(), maxf(height, length) * 0.75):
			if not area.has_point(c.global_position):
				continue
			c.take_damage(damage, damage_type, crit)
			Weapon.apply_ailments(c, damage, elements, crit)
			c.apply_stun(EarthWall.CRUSH_STUN)
			if is_instance_valid(source) and source.health > 0.0:
				source.on_hit(c, damage, weapon if is_instance_valid(weapon) else null, crit)
		var look := HeroAnimator.sheet_frames(DUST_SHEET)
		for i in 3:
			var at := area.get_center() + Vector2(0, (i - 1) * length * 0.33)
			SkillPalette.apply(VfxBurst.spawn(world, at, look["frames"], look["fps"], 0.8, i != 1), palette)
		Lighting.flash(world, area.get_center(), Color(1.0, 0.85, 0.6), length * 1.2, 0.3)

	## 0 standing .. 1 flat (falls faster and faster).
	func _tilt() -> float:
		var t := clampf((_age - RISE - STAND) / FALL, 0.0, 1.0)
		return t * t

	func _draw() -> void:
		var rise := clampf(_age / RISE, 0.0, 1.0)
		rise = 1.0 - (1.0 - rise) * (1.0 - rise)  # bursts up, slows at the top
		var alpha := 1.0
		var end := RISE + STAND + FALL + LIE
		if _age > end:
			alpha = clampf(1.0 - (_age - end) / CRUMBLE, 0.0, 1.0)
		var angle := _tilt() * PI / 2.0
		var h := height * rise
		var top_offset := Vector2(side * h * sin(angle), -h * cos(angle))
		var y0 := -length / 2.0
		var y1 := length / 2.0
		var half_t := thickness / 2.0
		# Ground shadow / scar along its foot.
		draw_rect(Rect2(-half_t - 2.0, y0 - 2.0, thickness + 4.0, length + 4.0), Color(0, 0, 0, 0.3 * alpha))
		# Broad face (shows as it tips over).
		var face := PackedVector2Array([Vector2(0, y0), Vector2(0, y1), Vector2(0, y1) + top_offset, Vector2(0, y0) + top_offset])
		if absf(top_offset.x) > 0.5:
			draw_colored_polygon(face, _shade(ROCK, alpha))
			for b in _bricks:
				var a := Vector2(0, lerpf(y0, y1, b.y)) + top_offset * b.x
				var c := a + top_offset * b.z * 0.4 + Vector2(0, length * 0.05)
				draw_line(a, c, _shade(CRACK, alpha * 0.8), 1.0)
		# The end facing us (from the ground at its near end up to its top).
		var cap := PackedVector2Array([Vector2(-half_t, y1), Vector2(half_t, y1),
			Vector2(half_t, y1) + top_offset, Vector2(-half_t, y1) + top_offset])
		draw_colored_polygon(cap, _shade(ROCK_DARK, alpha))
		# Its top edge (the far long edge once it's down).
		var top := PackedVector2Array([Vector2(-half_t, y0) + top_offset, Vector2(half_t, y0) + top_offset,
			Vector2(half_t, y1) + top_offset, Vector2(-half_t, y1) + top_offset])
		draw_colored_polygon(top, _shade(ROCK_TOP, alpha))
		draw_line(Vector2(-half_t, y0) + top_offset, Vector2(-half_t, y1) + top_offset, _shade(ROCK_LIGHT, alpha), 1.0)
		# Outline.
		var outline := PackedVector2Array([Vector2(-half_t, y1), Vector2(half_t, y1), Vector2(half_t, y1) + top_offset,
			Vector2(half_t, y0) + top_offset, Vector2(-half_t, y0) + top_offset, Vector2(-half_t, y1) + top_offset, Vector2(-half_t, y1)])
		draw_polyline(outline, _shade(CRACK, alpha), 1.0)
		if _landed and _age > RISE + STAND + FALL + 0.05:
			# Cracks spreading over it as it lies there.
			var k := clampf((_age - RISE - STAND - FALL) / LIE, 0.0, 1.0)
			for i in 4:
				var y := lerpf(y0, y1, (i + 0.5) / 4.0)
				draw_line(Vector2(0, y), Vector2(side * height * k, y + 6.0 * sin(i * 2.0)), _shade(CRACK, alpha), 1.0)

	func _shade(colour: Color, alpha: float) -> Color:
		return Color(colour, colour.a * alpha)
