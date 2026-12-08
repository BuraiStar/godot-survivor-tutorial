extends Enemy
class_name Reaper
## Boss: the Reaper. Floats around you, then stops to pick an attack (and
## pauses again after each one). Everything he does is shown first with a
## red warning on the floor (see Telegraph):
##   Dash Swing   - a wide line shows his path while he raises his scythe;
##                  he slashes and dashes along it with the scythe out:
##                  everyone he passes through on the way is cut (once).
##                  He goes past you to the end of the line, then follows
##                  through.
##   Heavy Swing  - (when you get close) he raises the scythe and holds it
##                  for HEAVY_HOLD seconds while the arc it will cut shows
##                  on the floor, then slashes. Or instead he retreats.
##   Death Flames - stands still for FLAME_TIME seconds, raising pillars of
##                  green death fire out of the floor (red circles first).
##   Scythe Throw - throws his scythe to a spot past you, where it keeps
##                  spinning; he floats somewhere else, then recalls it and
##                  it flies back to his hand through anything in the way.
##   Summons      - two Death Skeletons that beep and explode near you
##                  (DeathSkeleton), or 4-6 small scythes flying in from
##                  outside the room straight at you (SpectralScythe); the
##                  pillars of his hall (Arena REAPER_CIRCLE) stop them.

enum State { FLOAT, PAUSE, DASH_WINDUP, DASH, SWING, HEAVY_WINDUP, HEAVY_SWING,
	RETREAT, FLAMES, THROW, RELOCATE, RECALL, SUMMON }

const SHEET := "res://assets/characters/enemies/reaper.json"
const SLASH_SHEET := "res://assets/vfx/reaper_slash.json"
## The art is 128x128 with the Reaper about 60 pixels tall in it.
const SPRITE_SCALE := 0.8

## Damage of each attack before the boss and difficulty multipliers.
const DASH_DAMAGE := 6.0
const HEAVY_DAMAGE := 10.0
const FLAME_DAMAGE := 5.0
const SCYTHE_DAMAGE := 5.0
const SMALL_SCYTHE_DAMAGE := 3.0
## Death Skeletons' blast uses this share of his damage multiplier.
const SKELETON_DAMAGE_SHARE := 0.6

## Floating: circles you about this far away, for a while, then attacks.
const ORBIT_DISTANCE := 130.0
const FLOAT_TIME := Vector2(1.2, 2.2)
## Standing still before choosing an attack, and after one.
const PAUSE_BEFORE := 0.45
const PAUSE_AFTER := 0.7
## You this close: he heavy-swings or retreats (at most every CLOSE_COOLDOWN s).
const CLOSE_DISTANCE := 55.0
const CLOSE_COOLDOWN := 3.0

const DASH_WINDUP := 0.5
const DASH_SPEED := 340.0
const DASH_MAX_LENGTH := 260.0
## He dashes this far past where you stood.
const DASH_OVERSHOOT := 50.0
## The scythe's reach while dashing: a circle this big around him, a little
## ahead of him. The warning line is this wide.
const DASH_HIT_RADIUS := 22.0
const DASH_HIT_AHEAD := 8.0
## The follow-through after the dash (end of the animation).
const DASH_RECOVERY := 0.3

const HEAVY_HOLD := 1.0
const HEAVY_ARC_RADIUS := 85.0
const HEAVY_ARC_HALF_ANGLE := PI * 0.45

const RETREAT_SPEED := 260.0
const RETREAT_TIME := 0.45

const FLAME_TIME := 3.0
const FLAME_INTERVAL := 0.5
const FLAME_WARNING := 0.9
const FLAME_RADIUS := 16.0
## Pillars per wave: one where you stand, the rest around you.
const FLAMES_PER_WAVE := 3
const FLAME_SPREAD := 90.0

## The scythe lands this far past you.
const THROW_PAST := 90.0
const THROW_RELEASE := 0.4
const RELOCATE_SPEED := 160.0
const RELOCATE_MIN_TIME := 1.0
const RELOCATE_MAX_TIME := 1.8
const RELOCATE_MIN_DISTANCE := 70.0
## Gives up waiting for the scythe after this long (it then vanishes).
const RECALL_MAX_TIME := 3.0

const SKELETON_COOLDOWN := 15.0
const SCYTHES_COOLDOWN := 9.0
const SMALL_SCYTHES := Vector2i(4, 6)
const SMALL_SCYTHE_WARNING := 0.75
const SUMMON_TIME := 0.5

var state := State.FLOAT
var _timer := 0.0
## Where he wants to go this frame (length = speed / move_speed).
var _move := Vector2.ZERO
## Locked direction of the attack he is doing.
var _aim := Vector2.RIGHT
var _orbit_sign := 1.0
var _attack_next := false
var _last_attack := ""
var _close_cooldown := 0.0
var _skeleton_cooldown := 6.0
var _scythes_cooldown := 4.0
var _dash_from := Vector2.ZERO
var _dash_length := 0.0
## Who this dash already cut (each only once per dash).
var _dash_hit: Array = []
var _flame_wave := 0.0
var _scythe: ThrownScythe
var _released := false
var _summon_kind := ""
var _ghost_timer := 0.0


func _init() -> void:
	super()
	character_name = "Reaper"
	max_health = 32.0
	move_speed = 70.0
	exp_reward = 20.0
	sheet_json = SHEET


func _ready() -> void:
	super()
	if sprite != null:
		sprite.scale = Vector2.ONE * SPRITE_SCALE
		sprite.modulate = Color.WHITE  # his own colours, not the red boss tint
		sprite.position = Vector2(0, -14)  # his base (the smoke) sits on his position
	_orbit_sign = 1.0 if randf() < 0.5 else -1.0
	_enter(State.FLOAT)


func get_space_radius() -> float:
	return 14.0


func get_hover_radius() -> float:
	return 22.0


## Where his scythe hand is (the thrown scythe returns there).
func get_hand_position() -> Vector2:
	var side := -1.0 if sprite != null and sprite.flip_h else 1.0
	return global_position + Vector2(10.0 * side, -26.0)


func get_move_direction() -> Vector2:
	return _move


## Dashing (and backing off) he goes straight through you and his
## skeletons instead of keeping his space.
func apply_separation(walk: Vector2) -> Vector2:
	if state == State.DASH or state == State.RETREAT:
		return walk
	return super(walk)


func get_facing_x() -> float:
	if state in [State.DASH_WINDUP, State.DASH, State.SWING, State.HEAVY_WINDUP, State.HEAVY_SWING]:
		return _aim.x
	var player := get_chase_target()
	if player != null:
		return player.global_position.x - global_position.x
	return velocity.x


func _physics_process(delta: float) -> void:
	if health > 0.0:
		_think(delta)
	super(delta)


# --- The brain -----------------------------------------------------------------

func _enter(new_state: State, time: float = 0.0) -> void:
	state = new_state
	_timer = time
	_move = Vector2.ZERO


func _think(delta: float) -> void:
	_timer -= delta
	_close_cooldown -= delta
	_skeleton_cooldown -= delta
	_scythes_cooldown -= delta
	var player := get_chase_target()
	if player == null:
		_move = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	# Safety net: the scythe gone (or left waiting) while he does something else.
	if animator != null and animator.base_override != "" and not is_instance_valid(_scythe):
		catch_scythe()
	elif is_instance_valid(_scythe) and _scythe.is_waiting() and state != State.RELOCATE and state != State.RECALL:
		_scythe.recall()
	match state:
		State.FLOAT:
			_move = _orbit(to_player)
			if distance < CLOSE_DISTANCE and _close_cooldown <= 0.0:
				_close_cooldown = CLOSE_COOLDOWN
				if randf() < 0.5:
					_start_heavy(to_player)
				else:
					_enter(State.RETREAT, RETREAT_TIME)
					_aim = -to_player.normalized()
			elif _timer <= 0.0:
				_attack_next = true
				_enter(State.PAUSE, PAUSE_BEFORE)
		State.PAUSE:
			if _timer <= 0.0:
				if _attack_next:
					_attack_next = false
					_choose_attack(to_player)
				else:
					_enter(State.FLOAT, randf_range(FLOAT_TIME.x, FLOAT_TIME.y))
		State.RETREAT:
			_move = _aim * RETREAT_SPEED / move_speed
			_leave_ghosts(delta)
			if _timer <= 0.0:
				# Backed off: follow up with something from range.
				_attack_next = true
				_last_attack = "dash"  # not straight back in
				_enter(State.PAUSE, 0.2)
		State.DASH_WINDUP:
			if _timer <= 0.0:
				_dash_from = global_position
				_dash_hit.clear()
				_enter(State.DASH, _dash_length / DASH_SPEED + 0.15)
				# The heavy swing's slash, held while he dashes.
				_play("dash_slash")
		State.DASH:
			_move = _aim * DASH_SPEED / move_speed
			_leave_ghosts(delta)
			_dash_cut()
			var travelled := global_position.distance_to(_dash_from)
			if _timer <= 0.0 or travelled >= _dash_length:
				_play("dash_slash_end")
				_enter(State.SWING, DASH_RECOVERY)
		State.SWING:
			if _timer <= 0.0:
				_enter(State.PAUSE, PAUSE_AFTER)
		State.HEAVY_WINDUP:
			if _timer <= 0.0:
				_play("heavy_strike")
				_cut_arc(HEAVY_ARC_RADIUS, HEAVY_ARC_HALF_ANGLE, HEAVY_DAMAGE, 1.15)
				_enter(State.PAUSE, PAUSE_AFTER + 0.2)
		State.FLAMES:
			_flame_wave -= delta
			if _flame_wave <= 0.0 and _timer > FLAME_WARNING * 0.5:
				_flame_wave = FLAME_INTERVAL
				_flame_wave_at(player)
			if _timer <= 0.0:
				_play("cast_end")
				_enter(State.PAUSE, PAUSE_AFTER)
		State.THROW:
			if not _released and _timer <= 0.0:
				_released = true
				_throw_scythe(player)
				_enter(State.RELOCATE, RELOCATE_MAX_TIME)
				_pick_relocation(player)
		State.RELOCATE:
			var to_spot := _relocate_to - global_position
			_move = to_spot.normalized() * RELOCATE_SPEED / move_speed if to_spot.length() > 6.0 else Vector2.ZERO
			var settled := _timer <= RELOCATE_MAX_TIME - RELOCATE_MIN_TIME and (to_spot.length() <= 6.0 or _timer <= 0.0)
			var scythe_ready := not is_instance_valid(_scythe) or _scythe.is_waiting()
			if settled and scythe_ready:
				_enter(State.RECALL, RECALL_MAX_TIME)
				_play("recall")
				if is_instance_valid(_scythe):
					_scythe.recall()
		State.RECALL:
			if not is_instance_valid(_scythe) or _timer <= 0.0:
				catch_scythe()
		State.SUMMON:
			if not _released and _timer <= SUMMON_TIME * 0.4:
				_released = true
				if _summon_kind == "skeletons":
					_summon_skeletons()
				else:
					_summon_scythes(player)
			if _timer <= 0.0:
				_play("cast_end")
				_enter(State.PAUSE, PAUSE_AFTER)


## Circling you at ORBIT_DISTANCE: in or out to the right distance, and
## sideways around you.
func _orbit(to_player: Vector2) -> Vector2:
	var distance := to_player.length()
	if distance < 0.01:
		return Vector2.ZERO
	var inward := to_player / distance * clampf((distance - ORBIT_DISTANCE) / 40.0, -1.0, 1.0)
	var around := to_player.orthogonal().normalized() * _orbit_sign * 0.8
	var walk := inward + around
	# Bumped into a wall or pillar: circle the other way.
	if get_slide_collision_count() > 0 and randf() < 0.05:
		_orbit_sign = -_orbit_sign
	return walk.normalized() if walk.length() > 1.0 else walk


func _choose_attack(to_player: Vector2) -> void:
	var options := [["dash", 3.0], ["flames", 2.0], ["throw", 2.0]]
	if _scythes_cooldown <= 0.0:
		options.append(["scythes", 2.0])
	if _skeleton_cooldown <= 0.0 and get_tree().get_nodes_in_group("death_skeleton").is_empty():
		options.append(["skeletons", 2.5])
	if to_player.length() < CLOSE_DISTANCE * 1.5:
		options.append(["heavy", 3.0])
	var total := 0.0
	for option in options:
		if option[0] == _last_attack:
			option[1] *= 0.2  # rarely the same twice in a row
		total += option[1]
	var roll := randf() * total
	var chosen: String = options[0][0]
	for option in options:
		roll -= option[1]
		if roll <= 0.0:
			chosen = option[0]
			break
	_last_attack = chosen
	start_attack(chosen)


## Starts an attack by name (also used by tests): dash, heavy, flames,
## throw, skeletons, scythes, retreat.
func start_attack(attack: String) -> void:
	var player := get_chase_target()
	if player == null:
		return
	var to_player := player.global_position - global_position
	match attack:
		"dash":
			_aim = to_player.normalized()
			_dash_length = clampf(to_player.length() + DASH_OVERSHOOT, 60.0, DASH_MAX_LENGTH)
			_enter(State.DASH_WINDUP, DASH_WINDUP)
			# The path, as wide as the scythe's reach, to where the reach ends.
			Telegraph.line(get_parent(), global_position, _aim,
				_dash_length + DASH_HIT_AHEAD + DASH_HIT_RADIUS, DASH_HIT_RADIUS * 2.0, DASH_WINDUP)
			# Raises the scythe like the heavy swing (fully up as the dash starts).
			_play("heavy_raise", DASH_WINDUP)
		"heavy":
			_start_heavy(to_player)
		"flames":
			_enter(State.FLAMES, FLAME_TIME)
			_flame_wave = 0.0
			_play("cast")
		"throw":
			_enter(State.THROW, THROW_RELEASE)
			_released = false
			_play("throw")
		"skeletons", "scythes":
			_summon_kind = attack
			if attack == "skeletons":
				_skeleton_cooldown = SKELETON_COOLDOWN
			else:
				_scythes_cooldown = SCYTHES_COOLDOWN
			_enter(State.SUMMON, SUMMON_TIME)
			_released = false
			_play("cast")
		"retreat":
			_aim = -to_player.normalized()
			_enter(State.RETREAT, RETREAT_TIME)


func _start_heavy(to_player: Vector2) -> void:
	_aim = to_player.normalized()
	_enter(State.HEAVY_WINDUP, HEAVY_HOLD)
	Telegraph.arc(get_parent(), global_position, _aim, HEAVY_ARC_RADIUS, HEAVY_ARC_HALF_ANGLE, HEAVY_HOLD)
	_play("heavy_raise")


## fit_time > 0: sped up to finish within that many seconds.
func _play(tag: String, fit_time: float = 0.0) -> void:
	if animator != null:
		animator.play_action(tag, fit_time)


func _leave_ghosts(delta: float) -> void:
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = 0.05
		_spawn_dash_ghost()


# --- Attacks -------------------------------------------------------------------

## Dashing: the scythe cuts everyone it passes (each once per dash).
func _dash_cut() -> void:
	var reach_centre := global_position + _aim * DASH_HIT_AHEAD
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if _dash_hit.has(target):
			continue
		if reach_centre.distance_to(target.global_position) <= DASH_HIT_RADIUS:
			_dash_hit.append(target)
			target.take_damage(DASH_DAMAGE * damage_multiplier, SkillTags.Tag.PHYSICAL)
			Lighting.flash(get_parent(), target.global_position, DeathFlame.COLOUR, 50.0, 0.2)


## The scythe cuts everyone inside the arc in front of him.
func _cut_arc(radius: float, half_angle: float, damage: float, effect_scale: float) -> void:
	var world := get_parent()
	if world == null:
		return
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if Telegraph.in_arc(target.global_position, global_position, _aim, radius, half_angle):
			target.take_damage(damage * damage_multiplier, SkillTags.Tag.PHYSICAL)
	var slash := HeroAnimator.sheet_frames(SLASH_SHEET)
	# The crescent fills most of its 64x64 frame: about the arc's radius across.
	var fx := VfxBurst.spawn(world, global_position + _aim * radius * 0.5, slash["frames"], 18.0, radius * 1.1 / 64.0 * effect_scale)
	if fx != null:
		fx.rotation = _aim.angle()
	Lighting.flash(world, global_position + _aim * radius * 0.5, DeathFlame.COLOUR, radius * 2.0, 0.25)


func _flame_wave_at(player: BaseCharacter) -> void:
	var world := get_parent()
	var arena := Arena.current
	for i in FLAMES_PER_WAVE:
		var at := player.global_position
		if i > 0:
			at += Vector2.RIGHT.rotated(randf() * TAU) * randf_range(FLAME_RADIUS * 2.0, FLAME_SPREAD)
		if arena != null and not arena.is_walkable(at, 4.0):
			continue
		DeathFlame.spawn(world, at, FLAME_RADIUS, FLAME_WARNING, FLAME_DAMAGE * damage_multiplier)


func _throw_scythe(player: BaseCharacter) -> void:
	var from := get_hand_position()
	var past := (player.global_position - from).normalized() * THROW_PAST
	var target := player.global_position + past
	# Keep it inside the room.
	var arena := Arena.current
	if arena != null:
		var limit := arena.get_play_radius() - 30.0
		if arena.layout == MapNode.Layout.REAPER_CIRCLE and target.length() > limit:
			target = target.limit_length(limit)
	_scythe = ThrownScythe.new()
	_scythe.reaper = self
	_scythe.target = target
	_scythe.damage = SCYTHE_DAMAGE * damage_multiplier
	_scythe.position = from
	get_parent().add_child(_scythe)
	if animator != null:
		animator.base_override = "idle_empty"
		animator.stop_action()


var _relocate_to := Vector2.ZERO


## Somewhere on your other side from where the scythe will wait (give or
## take a bit), so when he recalls it, it flies back through you.
func _pick_relocation(player: BaseCharacter) -> void:
	var from_scythe := player.global_position - _scythe.target if is_instance_valid(_scythe) else Vector2.ZERO
	if from_scythe.length() < 1.0:
		from_scythe = global_position - player.global_position
	var away := from_scythe.normalized() if from_scythe != Vector2.ZERO else Vector2.UP
	# A few spots up to ~45 degrees off that line; he really moves (not just
	# a step), so he picks one of those at least RELOCATE_MIN_DISTANCE away.
	var spots: Array[Vector2] = []
	var farthest := global_position
	for turn in [-0.8, -0.45, 0.45, 0.8]:
		var candidate: Vector2 = player.global_position + away.rotated(turn) * ORBIT_DISTANCE
		if candidate.distance_to(global_position) >= RELOCATE_MIN_DISTANCE:
			spots.append(candidate)
		if candidate.distance_to(global_position) > farthest.distance_to(global_position):
			farthest = candidate
	var spot: Vector2 = spots.pick_random() if not spots.is_empty() else farthest
	var arena := Arena.current
	if arena != null:
		if arena.layout == MapNode.Layout.REAPER_CIRCLE:
			spot = spot.limit_length(arena.get_play_radius() - 40.0)
		spot = arena.find_open_spot(spot, 14.0)
	_relocate_to = spot


## The scythe is back in his hand (or gave up).
func catch_scythe() -> void:
	if is_instance_valid(_scythe) and _scythe.phase != ThrownScythe.Phase.RETURNING:
		_scythe.queue_free()
	_scythe = null
	if animator != null:
		animator.base_override = ""
		animator.stop_action()
	if state == State.RECALL or state == State.RELOCATE:
		_enter(State.PAUSE, PAUSE_AFTER)


func _summon_skeletons() -> void:
	var world := get_parent()
	var spawner := world.get_node_or_null("EnemySpawner") as EnemySpawner
	var blast := HeroAnimator.sheet_frames(DeathSkeleton.BLAST_SHEET)
	for side in [-1.0, 1.0]:
		var at := global_position + Vector2(24.0 * side, 10.0)
		if Arena.current != null:
			at = Arena.current.find_open_spot(at, 6.0)
		var skeleton: DeathSkeleton
		if spawner != null:
			skeleton = spawner.spawn(DeathSkeleton, at) as DeathSkeleton
		else:
			skeleton = DeathSkeleton.new()
			skeleton.position = at
			world.add_child(skeleton)
		skeleton.add_to_group("death_skeleton")
		skeleton.damage_multiplier = damage_multiplier * SKELETON_DAMAGE_SHARE
		VfxBurst.spawn(world, at, blast["frames"], 18.0, 0.6)


## 4-6 small scythes from outside the room (never on top of you), spread
## around you, each flying at where you are now.
func _summon_scythes(player: BaseCharacter) -> void:
	var world := get_parent()
	var count := randi_range(SMALL_SCYTHES.x, SMALL_SCYTHES.y)
	var target := player.global_position
	var start := randf() * TAU
	for i in count:
		var angle := start + TAU * i / count + randf_range(-0.25, 0.25)
		var from := _outside_point(target, Vector2.RIGHT.rotated(angle))
		var direction := (target + Vector2(randf_range(-10, 10), randf_range(-10, 10)) - from).normalized()
		var distance := from.distance_to(target) * 2.0 + 60.0
		SpectralScythe.spawn(world, from, direction, SMALL_SCYTHE_DAMAGE * damage_multiplier,
			SMALL_SCYTHE_WARNING + i * 0.12, distance, from.distance_to(target) + 70.0)


## Where a ray from point (inside the room) leaves the room, plus a bit.
## Rooms that aren't round: just off screen.
func _outside_point(point: Vector2, direction: Vector2) -> Vector2:
	var arena := Arena.current
	if arena == null or arena.layout != MapNode.Layout.REAPER_CIRCLE:
		return point + direction * 360.0
	# |point + d * t| = R  ->  t^2 + 2(p.d)t + |p|^2 - R^2 = 0
	var radius := arena.get_play_radius() + 30.0
	var b := point.dot(direction)
	var c := point.length_squared() - radius * radius
	var t := -b + sqrt(maxf(b * b - c, 0.0))
	return point + direction * t


# --- Looks -----------------------------------------------------------------------

func _flash() -> void:
	if sprite == null or health <= 0.0:
		return
	sprite.modulate = Color(3, 3, 3)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)


## His death: the robe dissolves into green smoke (played where he was).
func die() -> void:
	leaves_corpse = false  # the death animation is the body
	var world := get_parent()
	if world != null:
		var death := HeroAnimator.sheet_frames(SHEET, "death")
		var fx := VfxBurst.spawn(world, global_position + Vector2(0, -14), death["frames"], 10.0, SPRITE_SCALE)
		if fx != null:
			fx.z_index = 0
			fx.hold_time = 3.5  # the body lingers, then fades
			fx.scale.x = -1.0 if sprite != null and sprite.flip_h else 1.0
	if is_instance_valid(_scythe):
		_scythe.queue_free()
	for skeleton in get_tree().get_nodes_in_group("death_skeleton"):
		if skeleton is DeathSkeleton and skeleton.health > 0.0:
			skeleton.take_damage(skeleton.health + 1.0)
	super()
