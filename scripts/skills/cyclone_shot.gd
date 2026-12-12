extends Weapon
class_name CycloneShot
## Skill gem (Ranger), MODIFIABLE: its first support socket holds an arrow
## skill that is shot straight at enemies (Power Shot, Split Shot, Guiding
## Arrow, Barrage...; not AERIAL ones like Arrow Barrage or Mines).
## She shoots an arrow wrapped in wind; after TRAVEL px it bursts into a
## ball of wind that hovers there for BALL_TIME seconds and fires the held
## skill (with this slot's other supports) at the nearest enemy every
## FIRE_INTERVAL seconds, at DAMAGE_SHARE of its damage.
## Does nothing on its own (no skill gem in the first socket = no shot).

const TRAVEL := 75.0
const ARROW_SPEED := 380.0
const BALL_TIME := 2.0
const FIRST_SHOT := 0.15
const FIRE_INTERVAL := 0.4
## The ball shoots at enemies this close to it.
const FIRE_RANGE := 200.0
const DAMAGE_SHARE := 0.5
## At most this many balls at once: a new one sends the oldest away.
const MAX_BALLS := 2
## The ball floats this high above its spot on the ground.
const HOVER := 10.0
const SPIN_SHEET := "res://assets/vfx/cyclone.json"
const WIND := Color(0.78, 1.0, 0.86)

var _held: ProjectileWeapon  # the held skill, fired from the balls
var _held_gem: SkillGem
var _held_supports: Array[SupportGem] = []
var _share: SupportGem  # the hidden "x DAMAGE_SHARE damage" on the held skill
var _balls: Array[WindBall] = []


func _init() -> void:
	weapon_name = "Cyclone Shot"
	tags = [SkillTags.Tag.MODIFIABLE, SkillTags.Tag.ATTACK, SkillTags.Tag.PROJECTILE,
		SkillTags.Tag.BOW, SkillTags.Tag.DURATION]
	inner_skill_filter = "direct_arrow"
	required_weapon_types = [Item.WeaponType.BOW]
	uses_weapon_damage = true  # attack speed from the bow
	damage_effectiveness = 0.0  # its own arrow only carries the wind
	weapon_speed_multiplier = 0.5
	attack_type = AttackType.RANGED
	attack_range = 220.0
	mana_cost = 6.0


func tick(delta: float) -> void:
	_balls = _balls.filter(func(b): return is_instance_valid(b))
	_update_held()
	if _held == null:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
		return  # no arrow skill held: nothing to shoot
	super(delta)


func _exit_tree() -> void:
	if is_instance_valid(_held):
		_held.queue_free()
	_held = null


## The skill slot this Cyclone Shot is in.
func _get_slot() -> SkillSlot:
	var wielder := get_wielder()
	if wielder == null or not ("skill_slots" in wielder):
		return null
	for slot in wielder.skill_slots:
		if slot.weapon_node == self:
			return slot
	return null


func get_held_gem() -> SkillGem:
	var slot := _get_slot()
	return slot.support_gems[0] as SkillGem if slot != null else null


## Keeps a copy of the held skill (on the wielder, so it uses their stats,
## but never firing on its own) in step with the gems in the slot.
func _update_held() -> void:
	var inner := get_held_gem()
	var supports: Array[SupportGem] = []
	if inner != null:
		for gem in support_gems:
			if gem.can_support(inner.get_tags()):
				supports.append(gem)
	if inner == _held_gem and supports == _held_supports and (inner == null or is_instance_valid(_held)):
		return
	if is_instance_valid(_held):
		_held.queue_free()
	_held = null
	_held_gem = inner
	_held_supports = supports
	if inner == null:
		return
	var node := inner.create_weapon_node()
	if not node is ProjectileWeapon:
		node.free()
		return
	_held = node
	_held.weapon_name = "%s (Cyclone Shot)" % inner.item_name
	_held.auto_attack = false  # only the wind balls fire it
	if _share == null:
		_share = SupportGem.new()
		_share.damage_multiplier = DAMAGE_SHARE
	var held_supports: Array[SupportGem] = supports.duplicate()
	held_supports.append(_share)
	_held.support_gems = held_supports
	_held.set_meta("gem", inner)
	get_wielder().add_child(_held)
	_held.update_palette()


func attack(target: BaseCharacter) -> void:
	attack_at(target.global_position)


func attack_at(at: Vector2) -> void:
	var wielder := get_wielder()
	var arrow := CycloneArrow.new()
	arrow.weapon = self
	arrow.direction = wielder.global_position.direction_to(at)
	if arrow.direction == Vector2.ZERO:
		arrow.direction = Vector2.RIGHT
	wielder.get_parent().add_child(arrow)
	arrow.global_position = wielder.global_position


## The arrow has gone TRAVEL px: a wind ball forms where it is.
func _burst(at: Vector2) -> void:
	var wielder := get_wielder()
	if wielder == null:
		return
	if _balls.size() >= MAX_BALLS:
		_balls.pop_front().finish()
	var ball := WindBall.new()
	ball.weapon = self
	wielder.get_parent().add_child(ball)
	ball.global_position = at + Vector2(0, HOVER)  # y-sorted by its spot on the ground
	_balls.append(ball)


## A ball fires the held skill from where it hovers at the nearest enemy.
## False if nobody is in range.
func _fire_from(origin: Vector2) -> bool:
	if not is_instance_valid(_held) or get_wielder() == null:
		return false
	var best: BaseCharacter = null
	var best_sq := FIRE_RANGE * FIRE_RANGE
	for other in get_wielder().get_opponents():
		var d := origin.distance_squared_to(other.global_position)
		if d < best_sq:
			best = other
			best_sq = d
	if best == null:
		return false
	_held.fire_origin = origin
	_held.attack(best)
	_held.fire_origin = Vector2.INF
	return true


## For the skill panel: "Wind ball fires Power Shot (50%)".
func describe(_character: BaseCharacter) -> String:
	var inner := get_held_gem()
	if inner == null:
		return "   Put a direct arrow skill in its first socket."
	return "   Wind ball fires %s every %.1fs for %ds (%d%% damage)" % [
		inner.item_name, FIRE_INTERVAL, BALL_TIME, roundi(DAMAGE_SHARE * 100)]


## The arrow she shoots: wrapped in wind, it flies TRAVEL px (or until a
## wall), then bursts into a wind ball.
class CycloneArrow extends Node2D:
	var weapon: CycloneShot
	var direction := Vector2.RIGHT
	var _travelled := 0.0
	var _time := 0.0

	func _ready() -> void:
		rotation = direction.angle()
		z_index = 2

	func _process(delta: float) -> void:
		_time += delta
		var step := ARROW_SPEED * delta
		var next := global_position + direction * minf(step, TRAVEL - _travelled)
		if Arena.current != null and Arena.current.is_blocked(next):
			_burst()
			return
		global_position = next
		_travelled += step
		if _travelled >= TRAVEL:
			_burst()
			return
		queue_redraw()

	func _burst() -> void:
		if is_instance_valid(weapon):
			weapon._burst(global_position)
		queue_free()

	func _draw() -> void:
		# The arrow.
		draw_line(Vector2(-7, 0), Vector2(5, 0), Color(0.55, 0.4, 0.25), 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(7, 0), Vector2(4, -1.8), Vector2(4, 1.8)]), Color(0.85, 0.85, 0.9))
		draw_line(Vector2(-7, 0), Vector2(-9, -2), WIND, 1.0)
		draw_line(Vector2(-7, 0), Vector2(-9, 2), WIND, 1.0)
		# Wind coiling round it and streaming off behind.
		for k in 2:
			var phase := _time * 26.0 + k * PI
			var points := PackedVector2Array()
			for i in 9:
				var x := 4.0 - i * 2.2
				points.append(Vector2(x, sin(phase - i * 0.9) * (2.5 + i * 0.25)))
			draw_polyline(points, Color(WIND, 0.75 - k * 0.2), 1.0)
		for i in 3:
			var x := -10.0 - fmod(_time * 120.0 + i * 7.0, 20.0)
			draw_line(Vector2(x, -3 + i * 3), Vector2(x - 4, -3 + i * 3), Color(WIND, 0.45), 1.0)


## The ball of wind: forms, spins in the air firing the held skill, then
## blows itself out.
class WindBall extends Node2D:
	const GROW := 0.15
	const FADE := 0.3
	var weapon: CycloneShot
	var _time := 0.0
	var _next_shot := FIRST_SHOT
	var _end := BALL_TIME
	var _pulse := 0.0
	var _motes: Array = []
	var _look: Dictionary

	func _ready() -> void:
		_look = HeroAnimator.sheet_frames(SPIN_SHEET)
		for i in 7:
			_motes.append({"angle": randf() * TAU, "radius": randf_range(6.0, 11.0),
				"speed": randf_range(5.0, 8.0), "rise": randf_range(-5.0, 5.0)})
		Lighting.attach_glow(self, WIND, 18.0)

	## Sent away early (a newer ball took its place).
	func finish() -> void:
		_end = minf(_end, _time + FADE)

	func _process(delta: float) -> void:
		_time += delta
		_pulse = maxf(_pulse - delta * 4.0, 0.0)
		if _time >= _end:
			queue_free()
			return
		if _time >= _next_shot and _time < _end - FADE * 0.5:
			_next_shot += FIRE_INTERVAL
			if is_instance_valid(weapon) and weapon._fire_from(global_position - Vector2(0, HOVER)):
				_pulse = 1.0
		queue_redraw()

	func _draw() -> void:
		var grow := smoothstep(0.0, GROW, _time)
		var fade := 1.0 - smoothstep(_end - FADE, _end, _time)
		var size := grow * (0.6 + 0.4 * fade)
		var alpha := fade
		var centre := Vector2(0, -HOVER)
		# Its shadow and the dust it whips up on the ground.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 9.0 * size, Color(0, 0, 0, 0.25 * alpha))
		draw_arc(Vector2.ZERO, 12.0 * size, _time * 9.0, _time * 9.0 + 2.2, 10, Color(WIND, 0.35 * alpha), 1.0)
		draw_set_transform(Vector2.ZERO)
		# The spinning wind.
		var frames: Array = _look.get("frames", [])
		if not frames.is_empty():
			var frame: Texture2D = frames[int(_time * 16.0) % frames.size()]
			var draw_size := frame.get_size() * 0.42 * size * (1.0 + 0.15 * _pulse)
			draw_texture_rect(frame, Rect2(centre - draw_size / 2.0, draw_size), false, Color(WIND, 0.9 * alpha))
		# A bright core, and rings coiling round it.
		draw_circle(centre, 4.5 * size, Color(WIND, 0.25 * alpha))
		draw_circle(centre, 2.5 * size, Color(1, 1, 1, 0.6 * alpha))
		for k in 3:
			var start := _time * (10.0 + k * 3.0) + k * 2.1
			draw_set_transform(centre, 0.0, Vector2(1.0, 0.55))
			draw_arc(Vector2.ZERO, (6.0 + k * 3.0) * size, start, start + 2.4, 12, Color(1, 1, 1, (0.7 - k * 0.15) * alpha), 1.0)
			draw_set_transform(Vector2.ZERO)
		# Bits of leaf and dust caught in it.
		for mote in _motes:
			var a: float = mote["angle"] + _time * mote["speed"]
			var p := centre + Vector2(cos(a) * mote["radius"], sin(a) * mote["radius"] * 0.45 + mote["rise"]) * size
			draw_rect(Rect2(p.round(), Vector2.ONE), Color(0.75, 0.9, 0.6, alpha))
		# A puff each time it fires.
		if _pulse > 0.0:
			draw_arc(centre, (8.0 + 8.0 * (1.0 - _pulse)) * size, 0.0, TAU, 20, Color(1, 1, 1, 0.6 * _pulse * alpha), 1.0)
