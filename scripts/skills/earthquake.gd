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
const SPEED := 330.0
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
	Sfx.play_at("imp_slam", at, -4.0, 0.1, 0.06)
	var burst := IceFx.burst(world, IMPACT_SHEET, at + Vector2(0, Tremor.GROUND_DROP), radius * 2.0 / 96.0, get_palette())
	if burst != null:
		burst.z_index = -1


## The rumbling mound of dirt running under the ground. Kept level with the
## characters' centres (the world y-sorts it there) and drawn GROUND_DROP
## lower, on the ground. Leaves a trail of cracks and dust.
class Tremor extends Node2D:
	const GROUND_DROP := 11.0
	const CLODS := 8
	const MARK_SPACING := 4.0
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
		add_to_group(&"tremors")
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
		# Heave the ground every few px along the way, however far this frame went.
		var dir := to_goal.normalized()
		if _last_crack == Vector2.INF:
			_last_crack = global_position
			_trail.add(global_position + Vector2(0, GROUND_DROP), dir)
		while global_position.distance_to(_last_crack) >= MARK_SPACING:
			_last_crack = _last_crack.move_toward(global_position, MARK_SPACING)
			_trail.add(_last_crack + Vector2(0, GROUND_DROP), dir)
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
		# Enemies another tremor (the hero's or an Ancestral Slam clone's) is
		# already heading for are only taken if there is nobody else.
		var taken := {}
		for tremor in get_tree().get_nodes_in_group(&"tremors"):
			if tremor != self and is_instance_valid(tremor.target):
				taken[tremor.target] = true
		var best_sq := Earthquake.CHAIN_RANGE * Earthquake.CHAIN_RANGE
		var spare: BaseCharacter = null
		var spare_sq := best_sq
		for other in weapon.get_wielder().get_opponents():
			if _visited.has(other):
				continue
			var d := global_position.distance_squared_to(other.global_position)
			if taken.has(other):
				if d <= spare_sq:
					spare_sq = d
					spare = other
			elif d <= best_sq:
				best_sq = d
				target = other
		if target == null:
			target = spare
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
		# The head of the tunnel: the ground heaves up over it, bucking as it digs.
		var heave := 4.0 + sin(_time * 31.0) * 1.2 + sin(_time * 17.0) * 0.8
		_ellipse(base + Vector2(0, 1.0), Vector2(10.0, 3.6), Color(0.08, 0.05, 0.04, 0.45))
		_ellipse(base + Vector2(0, -heave * 0.45), Vector2(8.0, 2.4 + heave * 0.45), DIRT_DARK)
		_ellipse(base + Vector2(0, -heave * 0.7), Vector2(6.0, 1.8 + heave * 0.3), DIRT)
		_ellipse(base + Vector2(-0.8, -heave), Vector2(3.5, 1.2), DIRT_LIGHT)
		# A crack splitting the top of the bump.
		draw_line(base + Vector2(-3.5, -heave * 0.9), base + Vector2(3.0, -heave * 1.05),
			Color(0.12, 0.08, 0.06), 1.0)
		# Clods of dirt bouncing up and down on it.
		for i in CLODS:
			var x := (i - (CLODS - 1) / 2.0) * 1.9
			var hop := absf(sin(_time * 26.0 + i * 1.9)) * (4.0 - absf(x) * 0.35)
			var colour := DIRT_LIGHT if i % 3 == 0 else (DIRT if i % 3 == 1 else DIRT_DARK)
			var s := 2.0 if i % 2 == 0 else 1.0
			draw_rect(Rect2((base + Vector2(x, -heave - hop)).round(), Vector2(s, s)), colour)

	func _ellipse(centre: Vector2, radius: Vector2, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 12:
			var a := TAU * i / 12.0
			points.append(centre + Vector2(cos(a) * radius.x, sin(a) * radius.y))
		draw_colored_polygon(points, color)


## The ground the tremor has tunnelled under: it bulges up into a ridge as the
## tremor passes, slabs of earth tilt up either side, pebbles get thrown up,
## then it settles down to a low scar and fades.
class TremorTrail extends Node2D:
	const LIFE := 0.7
	const RISE := 0.05     # seconds to heave up to full height
	const SETTLE := 0.25   # by when it has sunk back to a low scar
	const PEAK := 5.0      # px the ridge rises
	const SCAR := 0.35     # of the peak, what is left raised
	const GRAVITY := 260.0
	const DIRT_DARK := Color8(58, 40, 30)
	const DIRT := Color8(104, 74, 52)
	const DIRT_LIGHT := Color8(146, 112, 80)
	const CRACK := Color(0.12, 0.08, 0.06)
	var _marks: Array[Dictionary] = []
	var _pebbles: Array[Dictionary] = []
	var _done := false

	func add(at: Vector2, along: Vector2) -> void:
		var side := along.orthogonal()
		if side.y < 0.0 or (is_zero_approx(side.y) and side.x < 0.0):
			side = -side  # always the side nearer the camera
		_marks.append({"at": at, "along": along, "side": side, "age": 0.0,
			"width": randf_range(0.7, 1.3), "jag": randf_range(-1.0, 1.0),
			"slab": (randi() % 2 * 2 - 1) if randf() < 0.45 else 0,
			"slab_size": randf_range(2.4, 4.0), "tilt": randf_range(0.6, 1.0),
			"crumbs": [Vector2(randf_range(-2, 2), randf_range(0.9, 1.3)),
				Vector2(randf_range(-2, 2), -randf_range(0.9, 1.3))]})
		for i in 2 if randf() < 0.5 else 1:
			var out := side * (1.0 if randf() < 0.5 else -1.0)
			_pebbles.append({"at": at, "vel": out * randf_range(12.0, 34.0) + along * randf_range(-10.0, 10.0),
				"h": 2.0, "vh": randf_range(45.0, 85.0), "size": 1.0 if randf() < 0.6 else 2.0,
				"colour": [DIRT_LIGHT, DIRT, DIRT_DARK][randi() % 3]})

	func finish() -> void:
		_done = true

	func _process(delta: float) -> void:
		for mark in _marks:
			mark["age"] += delta
		_marks = _marks.filter(func(m): return m["age"] < LIFE)
		for p in _pebbles:
			p["at"] += p["vel"] * delta
			p["vh"] -= GRAVITY * delta
			p["h"] += p["vh"] * delta
		_pebbles = _pebbles.filter(func(p): return p["h"] > 0.0)
		if _done and _marks.is_empty() and _pebbles.is_empty():
			queue_free()
			return
		queue_redraw()

	## How far up the ground is pushed (0..1) this long after the tremor passed.
	static func lift(age: float) -> float:
		if age < RISE:
			return smoothstep(0.0, RISE, age)
		return lerpf(1.0, SCAR, smoothstep(RISE, SETTLE, age))

	## A 4-point piece of the ridge. Drawn as two triangles, so a piece
	## that twists where the tremor turns sharply can't fail to triangulate.
	func _quad(points: PackedVector2Array, colour: Color) -> void:
		draw_primitive(points, PackedColorArray([colour, colour, colour, colour]), PackedVector2Array())

	func _draw() -> void:
		var n := _marks.size()
		# Per mark: the two feet of the bulge and its crest, pushed up from below.
		var back := PackedVector2Array()
		var front := PackedVector2Array()
		var crest := PackedVector2Array()
		var alpha := PackedFloat32Array()
		for mark in _marks:
			var l := lift(mark["age"])
			var at: Vector2 = mark["at"]
			var side: Vector2 = mark["side"]
			var w: float = (3.0 + 2.0 * l) * mark["width"]
			back.append(at - side * w)
			front.append(at + side * w)
			crest.append(at - Vector2(0, PEAK * l * mark["width"]) + side * 0.6)
			alpha.append(_alpha(mark))
		for i in n - 1:
			var a := minf(alpha[i], alpha[i + 1])
			if _marks[i]["at"].distance_squared_to(_marks[i + 1]["at"]) > 400.0:
				continue  # a new leg starting somewhere else
			# Churned soil and shadow round the bulge, then its far and near slopes.
			var sh := Vector2(0, 1.2)
			var widen := 1.3
			_quad(PackedVector2Array([
				crest[i] + (back[i] - crest[i]) * widen + sh, crest[i + 1] + (back[i + 1] - crest[i + 1]) * widen + sh,
				crest[i + 1] + (front[i + 1] - crest[i + 1]) * widen + sh, crest[i] + (front[i] - crest[i]) * widen + sh]),
				Color(0.07, 0.05, 0.04, 0.35 * a))
			_quad(PackedVector2Array([back[i], back[i + 1], crest[i + 1], crest[i]]), Color(DIRT, a))
			_quad(PackedVector2Array([crest[i], crest[i + 1], front[i + 1], front[i]]), Color(DIRT_DARK, a))
		# Light catching the crest, and the split running along it.
		for i in n - 1:
			if _marks[i]["at"].distance_squared_to(_marks[i + 1]["at"]) > 400.0:
				continue
			var a := minf(alpha[i], alpha[i + 1])
			draw_line(crest[i] - Vector2(0, 0.8), crest[i + 1] - Vector2(0, 0.8), Color(DIRT_LIGHT, a), 1.0)
			var j0: Vector2 = crest[i] + _marks[i]["side"] * float(_marks[i]["jag"]) * 0.7
			var j1: Vector2 = crest[i + 1] + _marks[i + 1]["side"] * float(_marks[i + 1]["jag"]) * 0.7
			draw_line(j0, j1, Color(CRACK, 0.85 * a * lift(_marks[i]["age"])), 1.0)
		# Now and then a slab of floor broken off and tipped up against the bulge,
		# and crumbs of earth along its feet.
		for i in n:
			var mark: Dictionary = _marks[i]
			var a: float = alpha[i]
			var l := lift(mark["age"])
			var along: Vector2 = mark["along"]
			var side: Vector2 = mark["side"]
			for c in 2:
				var crumb: Vector2 = mark["crumbs"][c]
				var foot := front[i] if c == 0 else back[i]
				var pos := foot + along * crumb.x + side * crumb.y
				draw_rect(Rect2(pos.round(), Vector2.ONE), Color(DIRT_LIGHT if c == 1 else DIRT, a))
			var s: int = mark["slab"]
			if s == 0:
				continue
			var tip: float = mark["tilt"] * l
			var size: float = mark["slab_size"]
			var base := (front[i] if s > 0 else back[i]) + side * s * 0.8
			var p0 := base - along * size
			var p1 := base + along * size
			var up := Vector2(0, -(1.5 + size * 0.6) * tip) - side * s * 1.2 * tip
			draw_colored_polygon(PackedVector2Array([p0, p1, p1 + up, p0 + up]),
				Color(DIRT_DARK if s > 0 else DIRT, a))
			draw_line(p0 + up, p1 + up, Color(DIRT_LIGHT, a), 1.0)
		for p in _pebbles:
			var pos: Vector2 = p["at"] - Vector2(0, p["h"])
			draw_rect(Rect2(pos.round(), Vector2.ONE * p["size"]), p["colour"])

	func _alpha(mark: Dictionary) -> float:
		return 1.0 - smoothstep(LIFE * 0.55, LIFE, mark["age"])

	func _tint(c: Color, a: float) -> Color:
		return Color(c, a)

	func _ellipse(centre: Vector2, radius: Vector2, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 12:
			var ang := TAU * i / 12.0
			points.append(centre + Vector2(cos(ang) * radius.x, sin(ang) * radius.y))
		draw_colored_polygon(points, color)
