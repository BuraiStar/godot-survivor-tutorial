extends Weapon
class_name Earthquake
## Skill gem (Barbarian): a heavy overhead slam into the ground. Where the
## axe lands, a tremor sets off underground: a rumbling mound of dirt that
## runs to the target and erupts under it (stone spikes and rocks), hitting
## everything within BLAST_RADIUS. It then runs on to the nearest enemy it
## hasn't gone for yet (within CHAIN_RANGE) and erupts again, up to
## ERUPTIONS times in all. Not melee: the tremor does the hitting.
## Needs an axe, sword or mace; uses its damage.

const ERUPTIONS := 4
## How fast the tremor runs under the ground (game px a second).
const SPEED := 210.0
## How far from an eruption it looks for the next enemy.
const CHAIN_RANGE := 120.0
const BLAST_RADIUS := 22.0
## Pause after each eruption before running on.
const PAUSE := 0.12
## Where the axe hits the ground, from his centre (facing right), game px.
const BLADE_OFFSET := Vector2(11, 4)
const IMPACT_SHEET := "res://assets/vfx/slam_impact.json"

var _tremors := 0


func _init() -> void:
	weapon_name = "Earthquake"
	tags = [SkillTags.Tag.ATTACK, SkillTags.Tag.SLAM, SkillTags.Tag.AREA]
	required_weapon_types = [Item.WeaponType.AXE, Item.WeaponType.SWORD, Item.WeaponType.MACE]
	uses_weapon_damage = true
	damage_effectiveness = 1.0  # per eruption
	weapon_speed_multiplier = 0.45
	attack_type = AttackType.AOE
	attack_range = 150.0
	mana_cost = 8.0
	cast_animation = "slam"


## A tremor is still running (an Ancestral Slam clone waits for it).
func is_busy() -> bool:
	return _tremors > 0


func get_radius() -> float:
	return BLAST_RADIUS * get_attack_size()


func attack(target: BaseCharacter) -> void:
	_start(target, target.global_position)


func attack_at(at: Vector2) -> void:
	_start(null, at)


func _start(target: BaseCharacter, aim_at: Vector2) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var side := signf(aim_at.x - wielder.global_position.x)
	if side == 0.0:
		side = -1.0 if wielder.sprite != null and wielder.sprite.flip_h else 1.0
	var start := wielder.global_position + Vector2(BLADE_OFFSET.x * side, BLADE_OFFSET.y)
	var world := wielder.get_parent()
	# The axe bites into the ground.
	var impact := IceFx.burst(world, IMPACT_SHEET, start + Vector2(0, Tremor.GROUND_DROP), 0.22, get_palette())
	if impact != null:
		impact.z_index = -1
	var tremor := Tremor.new()
	tremor.weapon = self
	tremor.position = start
	tremor.target = target
	tremor.goal = aim_at
	_tremors += 1
	world.add_child(tremor)


func _tremor_done() -> void:
	_tremors = maxi(_tremors - 1, 0)


## Erupts at `at`: hits everyone in the blast, main target first for
## Volcano Eruption (it always gets its volcano).
func _erupt(at: Vector2, main: BaseCharacter) -> void:
	var wielder := get_wielder()
	if wielder == null or wielder.get_parent() == null:
		return
	var world := wielder.get_parent()
	var size := get_attack_size()
	var radius := get_radius()
	var hits: Array = []
	for other in wielder.get_opponents():
		if other.global_position.distance_to(at) <= radius:
			hits.append(other)
			hit(other, get_damage())
	hits = Weapon.sort_by_distance(hits, at)
	if is_instance_valid(main) and hits.has(main):
		hits.erase(main)
		hits.push_front(main)
	trigger_volcano(hits)
	# Stone spikes burst out of the ground, throwing rocks every way.
	var aim := Vector2.RIGHT.rotated(randf() * TAU)
	Quake.QuakeCluster.spawn(world, at, aim, randi() % 2, size)  # the two upright clusters
	for i in 3:
		Quake.QuakeDebris.spawn(world, at, Vector2.RIGHT.rotated(randf() * TAU))
	var burst := IceFx.burst(world, IMPACT_SHEET, at + Vector2(0, Tremor.GROUND_DROP), radius * 2.0 / 96.0, get_palette())
	if burst != null:
		burst.z_index = -1


## The rumbling mound of dirt running under the ground. Kept level with the
## characters' centres (the world y-sorts it there) and drawn GROUND_DROP
## lower, on the ground. Leaves a trail of cracks and dust.
class Tremor extends Node2D:
	const GROUND_DROP := 11.0
	const CLODS := 8
	const DIRT_DARK := Color8(58, 40, 30)
	const DIRT := Color8(104, 74, 52)
	const DIRT_LIGHT := Color8(146, 112, 80)
	var weapon: Earthquake
	var target: BaseCharacter
	var goal := Vector2.ZERO
	var _visited: Array = []
	var _eruptions := 0
	var _pause := 0.0
	var _time := 0.0
	var _trail: TremorTrail
	var _last_crack := Vector2.INF

	func _ready() -> void:
		_trail = TremorTrail.new()
		_trail.top_level = true
		_trail.z_index = -1  # on the floor
		add_child(_trail)

	func _process(delta: float) -> void:
		_time += delta
		if not is_instance_valid(weapon) or weapon.get_wielder() == null:
			_finish()
			return
		if _pause > 0.0:
			_pause -= delta
			queue_redraw()
			return
		if _eruptions >= Earthquake.ERUPTIONS:
			_finish()
			return
		# Homes in on the target (where it is now; where it was if it died).
		if is_instance_valid(target) and target.health > 0.0:
			goal = target.global_position
		var to_goal := goal - global_position
		var step := Earthquake.SPEED * delta
		if to_goal.length() <= step:
			global_position = goal
			_arrive()
		else:
			global_position += to_goal.normalized() * step
		if _last_crack == Vector2.INF or global_position.distance_to(_last_crack) >= 5.0:
			_last_crack = global_position
			_trail.add(global_position + Vector2(0, GROUND_DROP), to_goal.normalized())
		queue_redraw()

	func _arrive() -> void:
		_eruptions += 1
		if is_instance_valid(target):
			_visited.append(target)
		weapon._erupt(global_position, target if is_instance_valid(target) else null)
		_pause = Earthquake.PAUSE
		# On to the nearest enemy it hasn't gone for yet.
		target = null
		if _eruptions >= Earthquake.ERUPTIONS:
			return
		var best_sq := Earthquake.CHAIN_RANGE * Earthquake.CHAIN_RANGE
		for other in weapon.get_wielder().get_opponents():
			if _visited.has(other):
				continue
			var d := global_position.distance_squared_to(other.global_position)
			if d <= best_sq:
				best_sq = d
				target = other
		if target == null:
			_eruptions = Earthquake.ERUPTIONS  # nobody left in reach: it dies down

	func _finish() -> void:
		if is_instance_valid(weapon):
			weapon._tremor_done()
		set_process(false)
		# The trail stays behind and fades on its own.
		_trail.reparent(get_parent())
		_trail.finish()
		queue_free()

	func _draw() -> void:
		if _pause > 0.0:
			return  # it has burst out of the ground
		var base := Vector2(0, GROUND_DROP)
		# The mound.
		_ellipse(base, Vector2(7.0, 2.6), DIRT_DARK)
		_ellipse(base + Vector2(0, -0.8), Vector2(5.5, 2.0), DIRT)
		# Clods of dirt bouncing up and down on it.
		for i in CLODS:
			var x := (i - (CLODS - 1) / 2.0) * 1.7
			var hop := absf(sin(_time * 26.0 + i * 1.9)) * (3.5 - absf(x) * 0.35)
			var colour := DIRT_LIGHT if i % 3 == 0 else (DIRT if i % 3 == 1 else DIRT_DARK)
			var s := 2.0 if i % 2 == 0 else 1.0
			draw_rect(Rect2((base + Vector2(x, -1.5 - hop)).round(), Vector2(s, s)), colour)

	func _ellipse(centre: Vector2, radius: Vector2, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 12:
			var a := TAU * i / 12.0
			points.append(centre + Vector2(cos(a) * radius.x, sin(a) * radius.y))
		draw_colored_polygon(points, color)


## The cracks and dust the tremor leaves on the floor; they fade out.
class TremorTrail extends Node2D:
	const LIFE := 0.9
	var _marks: Array[Dictionary] = []
	var _done := false

	func add(at: Vector2, along: Vector2) -> void:
		var side := along.orthogonal()
		_marks.append({"at": at, "a": at - along * 3.0 + side * randf_range(-1.5, 1.5),
			"b": at + along * 3.0 + side * randf_range(-1.5, 1.5), "age": 0.0,
			"dust": at + side * randf_range(-5.0, 5.0)})

	func finish() -> void:
		_done = true

	func _process(delta: float) -> void:
		for mark in _marks:
			mark["age"] += delta
		_marks = _marks.filter(func(m): return m["age"] < LIFE)
		if _done and _marks.is_empty():
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		for mark in _marks:
			var k: float = mark["age"] / LIFE
			var alpha := 1.0 - k
			draw_line(mark["a"], mark["b"], Color(0.13, 0.09, 0.07, 0.8 * alpha), 1.0)
			# A puff of dust rising off the crack.
			var puff: Vector2 = mark["dust"] + Vector2(0, -6.0 * k)
			draw_rect(Rect2(puff.round(), Vector2.ONE * (1.0 + k)), Color(0.6, 0.48, 0.36, 0.6 * alpha))
