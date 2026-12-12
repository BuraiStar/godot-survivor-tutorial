extends Node2D
class_name ThrownScythe
## The Reaper's thrown scythe: flies to a spot past you, stays there
## spinning, and when he calls it back it flies to his hand, cutting
## anyone in the way (going, waiting and coming back). Spectral: walls
## and pillars don't stop it.

enum Phase { FLYING, WAITING, RETURNING }

## One still picture of the scythe, spun in code (turns per second).
const ART := preload("res://assets/vfx/reaper_scythe.png")
const SPIN_SPEED := 2.5
const ART_SCALE := 0.55
const FLY_SPEED := 300.0
const RETURN_START_SPEED := 90.0
const RETURN_MAX_SPEED := 460.0
const RETURN_ACCELERATION := 700.0
const HIT_RADIUS := 17.0
## The same target can only be cut again after this long.
const HIT_COOLDOWN := 0.6
## Gives up and vanishes after this long (if something went wrong).
const MAX_LIFETIME := 12.0

var reaper: Reaper
var target := Vector2.ZERO
var damage := 10.0
var phase := Phase.FLYING
var _speed := FLY_SPEED
var _time := 0.0
var _last_hit := {}  # target -> time of its last cut


func _ready() -> void:
	z_index = 2
	Lighting.attach_glow(self, DeathFlame.COLOUR, 50.0)


func is_waiting() -> bool:
	return phase == Phase.WAITING


## Fly back to the Reaper's hand.
func recall() -> void:
	phase = Phase.RETURNING
	_speed = RETURN_START_SPEED


func _physics_process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(reaper) or reaper.health <= 0.0 or _time > MAX_LIFETIME:
		_vanish()
		return
	match phase:
		Phase.FLYING:
			global_position = global_position.move_toward(target, FLY_SPEED * delta)
			if global_position.distance_to(target) < 1.0:
				phase = Phase.WAITING
		Phase.RETURNING:
			_speed = minf(_speed + RETURN_ACCELERATION * delta, RETURN_MAX_SPEED)
			var hand := reaper.get_hand_position()
			global_position = global_position.move_toward(hand, _speed * delta)
			if global_position.distance_to(hand) < 8.0:
				reaper.catch_scythe()
				queue_free()
				return
	_cut()
	queue_redraw()


func _cut() -> void:
	for victim in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if global_position.distance_to(victim.global_position) > HIT_RADIUS:
			continue
		if _time - _last_hit.get(victim, -INF) < HIT_COOLDOWN:
			continue
		_last_hit[victim] = _time
		victim.take_damage(damage, SkillTags.Tag.PHYSICAL)


func _vanish() -> void:
	set_physics_process(false)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)


func _draw() -> void:
	draw_circle(Vector2(0, 12), 12.0, Color(0, 0, 0, 0.25))  # shadow
	# Spins clockwise; a faint green blur ring shows the blade's sweep.
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 32, Color(DeathFlame.COLOUR, 0.18), 3.0)
	var size := ART.get_size() * ART_SCALE
	draw_set_transform(Vector2.ZERO, _time * TAU * SPIN_SPEED)
	draw_texture_rect(ART, Rect2(-size / 2.0, size), false)
