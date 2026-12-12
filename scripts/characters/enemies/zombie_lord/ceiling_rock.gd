extends Node2D
class_name CeilingRock
## A piece of the ceiling the Zombie Lord's smash knocks loose. A red
## warning circle shows where it lands, with the rock's shadow growing
## inside it; the rock drops in during the last FALL_TIME seconds, hurts
## whoever stands in the circle, and shatters into stone particles and dust.

const ROCKS := [
	preload("res://assets/vfx/ceiling_rock_1.png"),
	preload("res://assets/vfx/ceiling_rock_2.png"),
	preload("res://assets/vfx/ceiling_rock_3.png"),
	preload("res://assets/vfx/ceiling_rock_4.png"),
	preload("res://assets/vfx/ceiling_rock_5.png"),
]
const DUST_SHEET := "res://assets/vfx/slam_impact.json"
## The rock falls from this high above the circle, in the last FALL_TIME seconds.
const FALL_HEIGHT := 240.0
const FALL_TIME := 0.35
## Stone colours for the shatter particles.
const STONE := [Color(0.55, 0.5, 0.45), Color(0.4, 0.37, 0.34), Color(0.68, 0.64, 0.58), Color(0.3, 0.28, 0.27)]

var radius := 16.0
var warning := 1.0
var damage := 10.0
var _rock: Texture2D
var _rock_scale := 0.6
var _spin := 0.0
var _time := 0.0
var _landed := false


static func spawn(world: Node, at: Vector2, radius_: float, warning_: float, damage_: float) -> CeilingRock:
	var rock := CeilingRock.new()
	rock.position = at
	rock.radius = radius_
	rock.warning = maxf(warning_, FALL_TIME)
	rock.damage = damage_
	world.add_child(rock)
	return rock


func _ready() -> void:
	z_index = 3  # the falling rock is drawn over characters
	_rock = ROCKS.pick_random()
	# About as wide as the circle.
	_rock_scale = radius * 2.0 / maxf(_rock.get_width(), _rock.get_height()) * 1.1
	_spin = randf_range(-2.0, 2.0)


func _process(delta: float) -> void:
	_time += delta
	if not _landed and _time >= warning:
		_land()
	if _landed and _time >= warning + 0.1:
		queue_free()
	queue_redraw()


func _land() -> void:
	_landed = true
	var world := get_parent()
	for target in BaseCharacter.find_living(get_tree(), BaseCharacter.ENEMY_TARGET_GROUPS):
		if global_position.distance_to(target.global_position) <= radius + 4.0:
			target.is_ground_damage = true
			target.take_damage(damage, SkillTags.Tag.PHYSICAL)
			target.is_ground_damage = false
	var dust := HeroAnimator.sheet_frames(DUST_SHEET)
	VfxBurst.spawn(world, global_position, dust["frames"], 16.0, radius * 2.0 / 70.0)
	_shatter(world)


## Stone chips flying up and out, falling back down and fading.
func _shatter(world: Node) -> void:
	var chips := CPUParticles2D.new()
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.amount = 16
	chips.lifetime = 0.55
	chips.direction = Vector2.UP
	chips.spread = 80.0
	chips.initial_velocity_min = 50.0
	chips.initial_velocity_max = 120.0
	chips.gravity = Vector2(0, 380)
	chips.scale_amount_min = 1.5
	chips.scale_amount_max = 3.5
	chips.angular_velocity_min = -300.0
	chips.angular_velocity_max = 300.0
	chips.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	chips.emission_sphere_radius = radius * 0.5
	var colours := Gradient.new()
	colours.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	colours.colors = PackedColorArray(STONE)
	chips.color_initial_ramp = colours
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	chips.color_ramp = fade
	chips.position = global_position
	chips.z_index = 3
	chips.finished.connect(chips.queue_free)
	world.add_child(chips)
	chips.emitting = true


func _draw() -> void:
	if _landed:
		return
	var progress := clampf(_time / warning, 0.0, 1.0)
	var red := Telegraph.COLOUR
	# Warning circle (on the floor) and the rock's shadow growing in it.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))  # flattened: on the ground
	draw_circle(Vector2.ZERO, radius, Color(red, 0.14))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, Color(red, 0.85), 1.5)
	draw_circle(Vector2.ZERO, radius * (0.25 + 0.75 * progress), Color(0, 0, 0, 0.25 + 0.25 * progress))
	draw_set_transform(Vector2.ZERO)
	# The rock dropping in.
	var fall := clampf((_time - (warning - FALL_TIME)) / FALL_TIME, 0.0, 1.0)
	if fall <= 0.0:
		return
	var height := FALL_HEIGHT * (1.0 - fall * fall)  # speeds up as it falls
	var size := _rock.get_size() * _rock_scale
	draw_set_transform(Vector2(0, -height - size.y * 0.3), _spin * fall, Vector2.ONE)
	draw_texture_rect(_rock, Rect2(-size / 2.0, size), false)
