extends Node2D
class_name SpectralScythe
## A small ghostly scythe the Reaper summons from outside the room: after a
## short warning (a red line along its path) it flies straight on until
## it's far out of the room again. One cut and it's gone. The stone
## pillars stop it (hide behind them).

## The Reaper's scythe picture, small, ghostly green and spinning.
const ART := ThrownScythe.ART
const TINT := Color(0.6, 1.0, 0.7, 0.9)
const SPEED := 175.0
const HIT_RADIUS := 9.0
const SPIN_SPEED := 3.0
const ART_SCALE := 0.28

var direction := Vector2.RIGHT
var damage := 6.0
## Seconds before it starts flying (the warning line shows meanwhile).
var delay := 0.7
## Freed after flying this far.
var max_distance := 1200.0
## How far the red warning line reaches (0 = its whole flight).
var warning_length := 0.0
var _time := 0.0
var _flown := 0.0


static func spawn(world: Node, at: Vector2, direction_: Vector2, damage_: float, delay_: float, distance: float,
		warning_length_: float = 0.0) -> SpectralScythe:
	var scythe := SpectralScythe.new()
	scythe.position = at
	scythe.direction = direction_.normalized()
	scythe.damage = damage_
	scythe.delay = delay_
	scythe.max_distance = distance
	scythe.warning_length = warning_length_
	world.add_child(scythe)
	return scythe


func _ready() -> void:
	z_index = 2
	Lighting.attach_glow(self, DeathFlame.COLOUR, 30.0)
	var length := warning_length if warning_length > 0.0 else max_distance
	Telegraph.line(get_parent(), global_position, direction, length, 8.0, delay)


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time < delay:
		return
	var step := direction * SPEED * delta
	global_position += step
	_flown += step.length()
	if _flown > max_distance:
		queue_free()
		return
	var arena := Arena.current
	if arena != null:
		for pillar in arena.get_pillars():
			if global_position.distance_to(pillar) < Arena.PILLAR_RADIUS + 3.0:
				_shatter()
				return
	for victim in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if global_position.distance_to(victim.global_position) <= HIT_RADIUS:
			victim.take_damage(damage, SkillTags.Tag.PHYSICAL)
			_shatter()
			return


func _shatter() -> void:
	var burst := HeroAnimator.sheet_frames(DeathSkeleton.BLAST_SHEET)
	VfxBurst.spawn(get_parent(), global_position, burst["frames"], 16.0, 0.35, true)
	queue_free()


func _draw() -> void:
	# Fades in during the warning, then spins along its path.
	modulate.a = clampf(_time / maxf(delay, 0.01) * 1.5, 0.2, 1.0)
	var size := ART.get_size() * ART_SCALE
	draw_set_transform(Vector2.ZERO, _time * TAU * SPIN_SPEED)
	draw_texture_rect(ART, Rect2(-size / 2.0, size), false, TINT)
