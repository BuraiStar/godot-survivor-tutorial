extends Enemy
class_name ZombieLord
## Boss: the Zombie Lord. A huge, slow zombie king who lumbers after you,
## then stops to pick an attack (and pauses after each one). His attacks
## are shown first with a red warning on the floor (see Telegraph):
##   Tackle       - a wide line shows his path while he crouches; he charges
##                  along it leading with his arm, and whoever he hits is
##                  hurt and thrown TACKLE_KNOCKBACK pixels away from him.
##   Swipe        - (when you're close) a wide arm swipe in front of him.
##   Ceiling Smash- pounds the floor SMASH_COUNT times; each blow knocks
##                  pieces of the ceiling loose: red circles around you
##                  (and one right on you), then falling rocks (CeilingRock).
##   Summon Roar  - roars up 4-7 zombies, more as he gets hurt: always one
##                  rare, 1-2 magic and 2-4 normal ones.
##   Rally Roar   - enrages his zombies: faster moving and attacking.
##   Rage         - at half health (once): a roar whose shockwave throws
##                  you back, and from then on he's enraged himself
##                  (moves and attacks faster, shorter pauses).
## A duel room: no other enemies spawn, only what he summons.

enum State { WALK, PAUSE, TACKLE_WINDUP, TACKLE, RECOVER, SWIPE_WINDUP,
	SMASH_RAISE, SMASHING, ROAR }

const SHEET := "res://assets/characters/enemies/zombie_lord.json"
const SHOCKWAVE_SHEET := "res://assets/vfx/roar_shockwave.json"
const IMPACT_SHEET := "res://assets/vfx/tackle_impact.json"
const SLASH_SHEET := "res://assets/vfx/reaper_slash.json"
## Art is 128x128 with his feet at the bottom.
const SPRITE_SCALE := 0.72
const FEET_Y := 124.0

## Damage before the boss and difficulty multipliers.
const TACKLE_DAMAGE := 7.0
const SWIPE_DAMAGE := 6.0
const ROCK_DAMAGE := 5.0

## Walking after you this long, then he attacks.
const WALK_TIME := Vector2(1.4, 2.4)
const PAUSE_BEFORE := 0.45
const PAUSE_AFTER := 0.8
## Closer than this: he swipes (at most every SWIPE_COOLDOWN seconds).
const CLOSE_DISTANCE := 48.0
const SWIPE_COOLDOWN := 2.5

const TACKLE_WINDUP := 0.75
const TACKLE_SPEED := 320.0
const TACKLE_MAX_LENGTH := 240.0
const TACKLE_OVERSHOOT := 30.0
const TACKLE_HIT_RADIUS := 20.0
const TACKLE_HIT_AHEAD := 12.0
## Thrown this far, away from where he hit you, over this long.
const TACKLE_KNOCKBACK := 200.0
const TACKLE_KNOCKBACK_TIME := 0.35
const RECOVER_TIME := 0.55

const SWIPE_WINDUP := 1.0  # 2x the original 0.5 s
const SWIPE_RADIUS := 130.0  # 2.5x the original 52
const SWIPE_HALF_ANGLE := PI * 0.4

## Raising the fists, then this many blows (the smash_loop animation each).
const SMASH_RAISE := 0.9
const SMASH_COUNT := 3
const SMASH_BLOW_TIME := 0.6
## When in each blow's animation the fists hit the floor.
const SMASH_IMPACT_AT := 0.25
## Rocks per blow: one right on you, one where you're heading, the rest around.
const ROCKS_PER_BLOW := 5
const ROCK_SPREAD := 130.0
const ROCK_RADIUS := 15.0
const ROCK_WARNING := 1.0

const ROAR_TIME := 1.1
const SUMMON_COOLDOWN := 18.0
const RALLY_COOLDOWN := 14.0
## His zombies' enrage from the rally roar.
const RALLY_TIME := 8.0
const RALLY_SPEED := 1.6
const RALLY_ATTACK := 1.6
## The half-health roar: shockwave reach and push, and his own enrage.
const RAGE_AT := 0.5
const SHOCKWAVE_RADIUS := 120.0
const SHOCKWAVE_KNOCKBACK := 140.0
const RAGE_SPEED := 1.35
const RAGE_ATTACK := 1.4
## Enraged, his wind-ups and pauses take this share of the time.
const RAGE_TIME_SCALE := 0.7

var state := State.WALK
var _timer := 0.0
var _move := Vector2.ZERO
var _aim := Vector2.RIGHT
var _attack_next := false
var _last_attack := ""
var _swipe_cooldown := 0.0
var _summon_cooldown := 5.0
var _rally_cooldown := 8.0
var _raged := false
var _roar_kind := ""
var _tackle_from := Vector2.ZERO
var _tackle_length := 0.0
var _tackle_hit: Array = []
var _blows_left := 0
var _blow_time := 0.0
var _blow_landed := false
var _ghost_timer := 0.0


func _init() -> void:
	super()
	character_name = "Zombie Lord"
	max_health = 36.0
	move_speed = 36.0
	exp_reward = 20.0
	sheet_json = SHEET


func _ready() -> void:
	super()
	if sprite != null:
		sprite.scale = Vector2.ONE * SPRITE_SCALE
		sprite.modulate = Color.WHITE  # his own colours, not the red boss tint
		sprite.position = Vector2(0, -(FEET_Y - 64.0) * SPRITE_SCALE)
	_enter(State.WALK, randf_range(WALK_TIME.x, WALK_TIME.y))


func get_space_radius() -> float:
	return 18.0


func get_hover_radius() -> float:
	return 26.0


func get_move_direction() -> Vector2:
	return _move


## Charging (and only then) he ploughs straight through you.
func apply_separation(walk: Vector2) -> Vector2:
	if state == State.TACKLE:
		return walk
	return super(walk)


func get_facing_x() -> float:
	if state in [State.TACKLE_WINDUP, State.TACKLE, State.RECOVER, State.SWIPE_WINDUP]:
		return _aim.x
	var player := get_chase_target()
	if player != null:
		return player.global_position.x - global_position.x
	return velocity.x


## Enraged he winds up and rests for less time.
func _scaled(time: float) -> float:
	return time * (RAGE_TIME_SCALE if _raged else 1.0)


func _physics_process(delta: float) -> void:
	if health > 0.0 and not is_frozen() and not is_stunned():
		_think(delta)
	super(delta)


func take_damage(amount: float, damage_type: int = SkillTags.Tag.PHYSICAL, crit: bool = false) -> void:
	super(amount, damage_type, crit)
	# Half health: the rage roar, right away (after a tackle in progress).
	if not _raged and health > 0.0 and health <= max_health * RAGE_AT and state != State.TACKLE:
		_start_roar("rage")


# --- The brain -----------------------------------------------------------------

func _enter(new_state: State, time: float = 0.0) -> void:
	state = new_state
	_timer = time
	_move = Vector2.ZERO


func _think(delta: float) -> void:
	_timer -= delta
	_swipe_cooldown -= delta
	_summon_cooldown -= delta
	_rally_cooldown -= delta
	var player := get_chase_target()
	if player == null:
		_move = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	if not _raged and health <= max_health * RAGE_AT and state in [State.WALK, State.PAUSE]:
		_start_roar("rage")
		return
	match state:
		State.WALK:
			_move = _walk_direction(to_player)
			if distance < CLOSE_DISTANCE and _swipe_cooldown <= 0.0:
				_start_swipe(to_player)
			elif _timer <= 0.0:
				_attack_next = true
				_enter(State.PAUSE, _scaled(PAUSE_BEFORE))
		State.PAUSE:
			if _timer <= 0.0:
				if _attack_next:
					_attack_next = false
					_choose_attack(to_player)
				else:
					_enter(State.WALK, randf_range(WALK_TIME.x, WALK_TIME.y))
		State.TACKLE_WINDUP:
			if _timer <= 0.0:
				_tackle_from = global_position
				_tackle_hit.clear()
				_enter(State.TACKLE, _tackle_length / TACKLE_SPEED + 0.15)
				_play("tackle_charge")
		State.TACKLE:
			_move = _aim * TACKLE_SPEED / move_speed
			_leave_ghosts(delta)
			var hit := _tackle_cut()
			var travelled := global_position.distance_to(_tackle_from)
			if hit or _timer <= 0.0 or travelled >= _tackle_length:
				_enter(State.RECOVER, _scaled(RECOVER_TIME))
				if animator != null:
					animator.stop_action()
		State.RECOVER:
			if _timer <= 0.0:
				_enter(State.PAUSE, _scaled(PAUSE_AFTER))
		State.SWIPE_WINDUP:
			if _timer <= 0.0:
				_play("swipe_hit")
				_swipe_cut()
				_enter(State.PAUSE, _scaled(PAUSE_AFTER))
		State.SMASH_RAISE:
			if _timer <= 0.0:
				_blows_left = SMASH_COUNT
				_start_blow()
				_enter(State.SMASHING)
		State.SMASHING:
			_blow_time += delta
			if not _blow_landed and _blow_time >= SMASH_BLOW_TIME * SMASH_IMPACT_AT:
				_blow_landed = true
				_drop_rocks(player)
			if _blow_time >= SMASH_BLOW_TIME:
				_blows_left -= 1
				if _blows_left > 0:
					_start_blow()
				else:
					_enter(State.PAUSE, _scaled(PAUSE_AFTER))
		State.ROAR:
			if _timer <= ROAR_TIME * 0.5 and _roar_kind != "":
				var kind := _roar_kind
				_roar_kind = ""
				_roar_effect(kind, player)
			if _timer <= 0.0:
				_play("roar_end")
				_enter(State.PAUSE, _scaled(PAUSE_AFTER))


## Lumbers straight at you (around walls with the room's paths).
func _walk_direction(to_player: Vector2) -> Vector2:
	if to_player.length() < CLOSE_DISTANCE * 0.6:
		return Vector2.ZERO
	var arena := Arena.current
	if arena != null and not arena.has_line_of_sight(global_position, global_position + to_player):
		var around := arena.get_flow_direction(global_position)
		if around != Vector2.ZERO:
			return around
	return to_player.normalized()


func _choose_attack(to_player: Vector2) -> void:
	var options := [["tackle", 3.0], ["smash", 2.5]]
	var minions := _living_minions()
	if _summon_cooldown <= 0.0 and minions < 4:
		options.append(["summon", 3.0])
	if _rally_cooldown <= 0.0 and minions >= 2:
		options.append(["rally", 2.5])
	if to_player.length() < CLOSE_DISTANCE * 1.4 and _swipe_cooldown <= 0.0:
		options.append(["swipe", 3.0])
	var total := 0.0
	for option in options:
		if option[0] == _last_attack:
			option[1] *= 0.2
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


## Starts an attack by name (also used by tests): tackle, swipe, smash,
## summon, rally, rage.
func start_attack(attack: String) -> void:
	var player := get_chase_target()
	if player == null:
		return
	var to_player := player.global_position - global_position
	match attack:
		"tackle":
			_aim = to_player.normalized()
			_tackle_length = clampf(to_player.length() + TACKLE_OVERSHOOT, 60.0, TACKLE_MAX_LENGTH)
			var windup := _scaled(TACKLE_WINDUP)
			_enter(State.TACKLE_WINDUP, windup)
			Telegraph.line(get_parent(), global_position, _aim,
				_tackle_length + TACKLE_HIT_AHEAD + TACKLE_HIT_RADIUS, TACKLE_HIT_RADIUS * 2.0, windup)
			_play("tackle_windup", windup)
		"swipe":
			_start_swipe(to_player)
		"smash":
			_enter(State.SMASH_RAISE, _scaled(SMASH_RAISE))
			_play("smash_raise", _scaled(SMASH_RAISE))
		"summon", "rally", "rage":
			_start_roar(attack)


func _start_swipe(to_player: Vector2) -> void:
	_swipe_cooldown = SWIPE_COOLDOWN
	_aim = to_player.normalized()
	var windup := _scaled(SWIPE_WINDUP)
	_enter(State.SWIPE_WINDUP, windup)
	Telegraph.arc(get_parent(), global_position, _aim, SWIPE_RADIUS, SWIPE_HALF_ANGLE, windup)
	_play("swipe_windup", windup)


func _start_roar(kind: String) -> void:
	if kind == "rage":
		_raged = true  # only once
	elif kind == "summon":
		_summon_cooldown = SUMMON_COOLDOWN
	elif kind == "rally":
		_rally_cooldown = RALLY_COOLDOWN
	_roar_kind = kind
	_enter(State.ROAR, ROAR_TIME)
	_play("roar", ROAR_TIME * 0.5)
	if kind == "rage":
		# The shockwave's reach shows while he draws breath.
		Telegraph.circle(get_parent(), global_position, SHOCKWAVE_RADIUS, ROAR_TIME * 0.5)


func _start_blow() -> void:
	_blow_time = 0.0
	_blow_landed = false
	_play("smash_loop", SMASH_BLOW_TIME)


func _play(tag: String, fit_time: float = 0.0) -> void:
	if animator != null:
		animator.play_action(tag, fit_time)


func _leave_ghosts(delta: float) -> void:
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer = 0.05
		_spawn_dash_ghost()


func _living_minions() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("lord_minion"):
		if node is Enemy and node.health > 0.0:
			count += 1
	return count


# --- Attacks -------------------------------------------------------------------

## Charging: his arm hits whoever it reaches (once each), throwing them
## away from the point of contact. Returns true if he hit someone (the
## tackle stops on the body it slams into).
func _tackle_cut() -> bool:
	var reach := global_position + _aim * TACKLE_HIT_AHEAD
	var hit := false
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if _tackle_hit.has(target) or reach.distance_to(target.global_position) > TACKLE_HIT_RADIUS:
			continue
		_tackle_hit.append(target)
		hit = true
		target.take_damage(TACKLE_DAMAGE * damage_multiplier, SkillTags.Tag.PHYSICAL)
		# Away from where his arm met them (straight on: along the charge).
		var away := target.global_position - global_position
		if away.length() < 4.0 or away.normalized().dot(_aim) < 0.3:
			away = _aim
		target.apply_knockback(away, TACKLE_KNOCKBACK, 0.0, false, TACKLE_KNOCKBACK_TIME)
		var impact := HeroAnimator.sheet_frames(IMPACT_SHEET)
		VfxBurst.spawn(get_parent(), reach.lerp(target.global_position, 0.5), impact["frames"], 18.0, 0.8)
		Lighting.flash(get_parent(), target.global_position, Color(1.0, 0.9, 0.5), 70.0, 0.25)
	return hit


func _swipe_cut() -> void:
	var world := get_parent()
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if Telegraph.in_arc(target.global_position, global_position, _aim, SWIPE_RADIUS, SWIPE_HALF_ANGLE):
			target.take_damage(SWIPE_DAMAGE * damage_multiplier, SkillTags.Tag.PHYSICAL)
	var slash := HeroAnimator.sheet_frames(SLASH_SHEET)
	var fx := VfxBurst.spawn(world, global_position + _aim * SWIPE_RADIUS * 0.5 + Vector2(0, -10), slash["frames"], 18.0, SWIPE_RADIUS * 1.1 / 64.0)
	if fx != null:
		fx.rotation = _aim.angle()
		fx.modulate = Color(0.85, 0.95, 0.7)  # a pale rotten-green claw swipe, not the Reaper's


## One blow's rocks: one on you, one where you're going (if moving), the rest around you.
func _drop_rocks(player: BaseCharacter) -> void:
	var world := get_parent()
	var arena := Arena.current
	var spots: Array[Vector2] = [player.global_position]
	if player.velocity.length() > 20.0:
		spots.append(player.global_position + player.velocity * 0.7)  # where you're heading
	while spots.size() < ROCKS_PER_BLOW:
		spots.append(player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(ROCK_RADIUS * 2.5, ROCK_SPREAD))
	for spot in spots:
		if arena != null and not arena.is_walkable(spot, 4.0):
			continue
		CeilingRock.spawn(world, spot, ROCK_RADIUS, ROCK_WARNING, ROCK_DAMAGE * damage_multiplier)
	var dust := HeroAnimator.sheet_frames("res://assets/vfx/slam_impact.json")
	VfxBurst.spawn(world, global_position + Vector2(_aim.x * 14.0, 2.0), dust["frames"], 16.0, 0.7)
	Lighting.flash(world, global_position, Color(1.0, 0.85, 0.6), 90.0, 0.2)


func _roar_effect(kind: String, player: BaseCharacter) -> void:
	var world := get_parent()
	var wave := HeroAnimator.sheet_frames(SHOCKWAVE_SHEET)
	var wave_radius := SHOCKWAVE_RADIUS if kind == "rage" else 60.0
	VfxBurst.spawn(world, global_position, wave["frames"], 14.0, wave_radius * 2.0 / 80.0)
	match kind:
		"summon":
			_summon_zombies()
		"rally":
			for node in get_tree().get_nodes_in_group("lord_minion"):
				if node is Enemy and node.health > 0.0:
					node.enrage(RALLY_TIME, RALLY_SPEED, RALLY_ATTACK)
		"rage":
			for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
				var away := target.global_position - global_position
				if away.length() <= SHOCKWAVE_RADIUS:
					target.apply_knockback(away if away.length() > 1.0 else Vector2.DOWN, SHOCKWAVE_KNOCKBACK, 0.0, false, 0.3)
			enrage(INF, RAGE_SPEED, RAGE_ATTACK)
			Lighting.flash(world, global_position, Color(1.0, 0.3, 0.2), SHOCKWAVE_RADIUS * 2.0, 0.4)


## 4-7 zombies, more the more hurt he is: always 1 rare, 1-2 magic, 2-4 normal.
static func summon_counts(health_share: float) -> Dictionary:
	var magic := 1 if health_share > 0.5 else 2
	var normal := 2 if health_share > 0.66 else (3 if health_share > 0.33 else 4)
	return {"rare": 1, "magic": magic, "normal": normal}


func _summon_zombies() -> void:
	var world := get_parent()
	var spawner := world.get_node_or_null("EnemySpawner") as EnemySpawner
	var counts := summon_counts(health / max_health)
	var types: Array = []
	for i in counts["rare"]:
		types.append(Enemy.EnemyType.RARE)
	for i in counts["magic"]:
		types.append(Enemy.EnemyType.MAGIC)
	for i in counts["normal"]:
		types.append(Enemy.EnemyType.NORMAL)
	var dust := HeroAnimator.sheet_frames("res://assets/vfx/slam_impact.json")
	var start := randf() * TAU
	for i in types.size():
		var at := global_position + Vector2.RIGHT.rotated(start + TAU * i / types.size()) * randf_range(45.0, 70.0)
		if Arena.current != null:
			at = Arena.current.find_open_spot(at, 7.0)
		var zombie: Enemy
		if spawner != null:
			zombie = spawner.spawn(Zombie, at, types[i])
		else:
			zombie = Zombie.new()
			zombie.enemy_type = types[i]
			zombie.position = at
			world.add_child(zombie)
		zombie.add_to_group("lord_minion")
		VfxBurst.spawn(world, at, dust["frames"], 16.0, 0.45)


# --- Looks -----------------------------------------------------------------------

func _flash() -> void:
	if sprite == null or health <= 0.0:
		return
	sprite.modulate = Color(3, 3, 3)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)


func die() -> void:
	leaves_corpse = false  # the death animation is the body
	var world := get_parent()
	if world != null and sprite != null:
		var death := HeroAnimator.sheet_frames(SHEET, "death")
		var fx := VfxBurst.spawn(world, global_position + sprite.position, death["frames"], 10.0, SPRITE_SCALE)
		if fx != null:
			fx.z_index = 0
			fx.hold_time = 6.0  # the body lingers, then fades
			fx.scale.x = -1.0 if sprite.flip_h else 1.0
	super()
