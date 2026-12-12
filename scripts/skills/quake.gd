extends Weapon
class_name Quake
## Skill gem (Barbarian): an upward axe swing that tears the ground open.
## As the axe starts rising (the cast's release frame), WAVES waves of stone
## spikes burst out of the ground in a cone toward the target, WAVE_GAP
## seconds apart: the first wave is 1 cluster, the next 2, ... up to 5,
## each wave further out and wider. Each wave hits an enemy at most once
## (overlapping clusters of the same wave don't hit twice), so an enemy
## caught by waves 1, 2 and 3 is hit 3 times. Flying rock debris is only
## for show. Needs an axe, sword or mace; uses its damage.

const WAVES := 5
const WAVE_GAP := 0.1
## Distance (game px) of wave k (1..WAVES) from the hero: FIRST + STEP * k.
const WAVE_FIRST := 16.0
const WAVE_STEP := 20.0
## Sideways spacing of the clusters within a wave.
const CLUSTER_SPACING := 18.0
## An enemy this close to a cluster is hit by its wave.
const CLUSTER_RADIUS := 15.0
## The spikes are drawn this far below the wave's spots (game px), on the
## ground level of the axe blade's bottom when Quake goes off (the spots
## themselves stay level with the characters' centres, which hits and the
## world's y-sorting use).
const GROUND_DROP := 16.0
## Knockback (away from the hero): a wave knocks back with this chance x
## the enemy's own knockback chance (bosses never). Low, as an enemy can be
## hit by several waves.
const KNOCKBACK_CHANCE := 0.25
const KNOCKBACK_DISTANCE := 24.0
## The hit lands as the spikes break the surface.
const HIT_DELAY := 0.05

const SHEETS := ["res://assets/vfx/quake_a.json", "res://assets/vfx/quake_b.json", "res://assets/vfx/quake_c.json"]
## Lowest opaque row of each sheet's 64x64 art (where it meets the ground).
const BASE_ROWS := [51, 58, 56]
const DEBRIS_SHEET := "res://assets/vfx/quake_debris.json"
## Same pixel size as the hero's art: 1 art px = 2/3 game px.
const ART_SCALE := 2.0 / 3.0


func _init() -> void:
	weapon_name = "Quake"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.MELEE, SkillTags.Tag.AREA, SkillTags.Tag.SLAM, SkillTags.Tag.PHYSICAL]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 0.6  # per wave
	weapon_speed_multiplier = 0.5
	attack_type = AttackType.MELEE
	attack_range = 110.0
	mana_cost = 6.0
	cast_animation = "quake"
	animation_speed = 1.5  # a snappy uppercut (attack speed adds to it)


var _waves_pending := 0


## Its waves are still coming (an Ancestral Slam clone waits for them).
func is_busy() -> bool:
	return _waves_pending > 0


func get_attack_range() -> float:
	return super() * get_attack_size()


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var world := wielder.get_parent()
	var origin := wielder.global_position
	var aim := origin.direction_to(at)
	if aim == Vector2.ZERO:
		aim = Vector2.LEFT if wielder.sprite != null and wielder.sprite.flip_h else Vector2.RIGHT
	var size := get_attack_size()
	_waves_pending += WAVES
	for k in range(1, WAVES + 1):
		var spots: Array[Vector2] = []
		var side := aim.orthogonal()
		for j in k:
			var along := (WAVE_FIRST + WAVE_STEP * k) * size
			var across := (j - (k - 1) / 2.0) * CLUSTER_SPACING * size
			var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
			spots.append(origin + aim * along + side * across + jitter)
		var when := WAVE_GAP * (k - 1)
		var last := k == WAVES
		if when <= 0.0:
			_wave(spots, aim, size, world, last)
		else:
			get_tree().create_timer(when, false, true).timeout.connect(_wave.bind(spots, aim, size, world, last))


## One wave bursts out: its clusters appear, and a moment later everything
## touching any of them is hit (once for the whole wave).
func _wave(spots: Array[Vector2], aim: Vector2, size: float, world: Node, last: bool) -> void:
	if not is_instance_valid(self) or get_wielder() == null or not is_instance_valid(world):
		_waves_pending -= 1
		return
	for spot in spots:
		var pick := randi() % SHEETS.size()
		QuakeCluster.spawn(world, spot, aim, pick, size)
	get_tree().create_timer(HIT_DELAY, false, true).timeout.connect(_hit_wave.bind(spots, size, last))


func _hit_wave(spots: Array[Vector2], size: float, last: bool) -> void:
	_waves_pending -= 1
	if not is_instance_valid(self) or get_wielder() == null:
		return
	var radius := CLUSTER_RADIUS * size
	var centre := Vector2.ZERO
	for spot in spots:
		centre += spot / spots.size()
	var hits: Array = []
	for other in get_wielder().get_opponents():
		if not is_instance_valid(other) or other.health <= 0.0:
			continue
		for spot in spots:
			if other.global_position.distance_to(spot) <= radius:
				hits.append(other)
				hit(other, get_damage())
				_knock(other)
				break  # once per wave
	# Volcano Eruption: each wave counts as a slam hit.
	trigger_volcano(Weapon.sort_by_distance(hits, centre))
	# Super Slam: the earth ring goes off round the last (widest) wave.
	if last:
		var reach := (WAVES - 1) / 2.0 * CLUSTER_SPACING * size + radius
		trigger_super_slam(centre, centre + Vector2(0, GROUND_DROP), reach)


func _knock(other: BaseCharacter) -> void:
	if other.health <= 0.0:
		return
	var away := get_wielder().global_position.direction_to(other.global_position)
	if away == Vector2.ZERO:
		away = Vector2.RIGHT.rotated(randf() * TAU)
	other.try_knockback(KNOCKBACK_CHANCE, away, KNOCKBACK_DISTANCE)


## One cluster of stone spikes: rises, holds and sinks back (16 frames at
## the sheet's speed), throwing DEBRIS rocks toward the aim after a few frames.
class QuakeCluster extends Node2D:
	const DEBRIS := 3
	const DEBRIS_AFTER_FRAMES := 3
	var frames: Array = []
	var fps := 24.0
	var base_row := 56
	var flip := false
	var aim := Vector2.RIGHT
	var size := 1.0
	var _time := 0.0
	var _threw := false

	static func spawn(world: Node, at: Vector2, aim_: Vector2, kind: int, size_: float) -> void:
		var look := HeroAnimator.sheet_frames(Quake.SHEETS[kind])
		if look["frames"].is_empty():
			return
		var cluster := QuakeCluster.new()
		cluster.frames = look["frames"]
		cluster.fps = look["fps"]
		cluster.base_row = Quake.BASE_ROWS[kind]
		cluster.flip = aim_.x < 0.0 and kind == 2  # the leaning one leans away from the hero
		cluster.aim = aim_
		cluster.size = size_
		# Placed level with the characters' centres (like they are), so the
		# y-sorted world draws it behind a hero standing in front of it and in
		# front of one behind it; drawn GROUND_DROP lower, on the ground.
		cluster.position = at
		world.add_child(cluster)

	func _process(delta: float) -> void:
		_time += delta
		var frame := int(_time * fps)
		if frame >= frames.size():
			queue_free()
			return
		if not _threw and frame >= DEBRIS_AFTER_FRAMES:
			_threw = true
			for i in DEBRIS:
				QuakeDebris.spawn(get_parent(), position, aim)
		queue_redraw()

	func _draw() -> void:
		var frame: Texture2D = frames[mini(int(_time * fps), frames.size() - 1)]
		var scale_ := Quake.ART_SCALE * size
		var drawn := frame.get_size() * scale_
		# Its base row sits on the spot.
		var rect := Rect2(Vector2(-drawn.x / 2.0, Quake.GROUND_DROP - (base_row + 1) * scale_), drawn)
		if flip:
			rect.position.x += rect.size.x
			rect.size.x = -rect.size.x
		draw_texture_rect(frame, rect, false)


## A rock thrown out of a cluster: flies off toward the aim at a random
## angle (from a low skim at 10 degrees to a steep 80 degree lob), falls
## back down and fades. Only for show: it never hits anything.
class QuakeDebris extends Node2D:
	const GRAVITY := 600.0
	const FADE := 0.15
	var texture: Texture2D
	var ground_velocity := Vector2.ZERO
	var height := 0.0
	var rise := 0.0
	var spin := 0.0
	var _landed_for := -1.0

	static func spawn(world: Node, at: Vector2, aim: Vector2) -> void:
		var rocks: Array = HeroAnimator.sheet_frames(Quake.DEBRIS_SHEET, "rocks")["frames"]
		if rocks.is_empty():
			return
		var rock := QuakeDebris.new()
		rock.texture = rocks.pick_random()
		var elevation := deg_to_rad(randf_range(10.0, 80.0))
		var speed := randf_range(170.0, 250.0)
		var heading := aim.rotated(randf_range(-0.45, 0.45))
		rock.ground_velocity = heading * speed * cos(elevation)
		rock.rise = speed * sin(elevation)
		rock.height = randf_range(4.0, 10.0)
		rock.spin = randf_range(-12.0, 12.0)
		rock.position = at  # y-sorted like the clusters (drawn GROUND_DROP lower)
		world.add_child(rock)

	func _process(delta: float) -> void:
		position += ground_velocity * delta
		if _landed_for < 0.0:
			rise -= GRAVITY * delta
			height += rise * delta
			rotation += spin * delta
			if height <= 0.0:
				height = 0.0
				_landed_for = 0.0
		else:
			ground_velocity *= exp(-delta * 12.0)  # skids to a stop
			_landed_for += delta
			modulate.a = 1.0 - _landed_for / FADE
			if _landed_for >= FADE:
				queue_free()
		queue_redraw()

	func _draw() -> void:
		var drawn := texture.get_size() * Quake.ART_SCALE
		draw_set_transform(Vector2(0, Quake.GROUND_DROP - height).rotated(-rotation), 0.0, Vector2.ONE)
		draw_texture_rect(texture, Rect2(-drawn / 2.0, drawn), false)
