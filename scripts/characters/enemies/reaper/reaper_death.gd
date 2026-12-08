extends Node2D
class_name ReaperDeath
## The Reaper's death, old-school style: he screams and starts to crack
## with green light, then shakes in place for SHAKE_TIME seconds while green
## fireballs pop one after another all over his body. From the moment the
## convulsion starts he also rises and turns white, slowly at first and then
## faster (ease-in cubic); the animation plays on to its brightest frame and
## holds it, and the moment he's fully white and fully up he bursts into
## green particles. His shadow stays on the ground, shrinking as he rises.

const SHEET := "res://assets/characters/enemies/reaper.json"
const POP_SHEET := "res://assets/vfx/green_flame_pop.json"
const FPS := 10.0
## The two frames he convulses between (indices within the "death" tag).
const LOOP_A := 6
const LOOP_B := 7
const LOOP_FPS := 9.0
const SHAKE_TIME := 1.5
## Seconds between fireball pops while he shakes (and afterwards, sparser).
const POP_EVERY := 0.045
const POP_EVERY_AFTER := 0.12
## The last frame (index within the "death" tag), held for HOLD_TIME before
## he bursts. He has risen RISE_HEIGHT pixels by then.
const ASCEND_FRAME := 11
const HOLD_TIME := 0.5
const RISE_HEIGHT := 40.0
const BURST_COLOURS := [Color(1, 1, 1), Color(0.75, 1.0, 0.6), Color(0.3, 0.95, 0.35), Color(0.05, 0.45, 0.15, 0.0)]
## Turns the drawn frame towards white by `whiten` (0 to 1).
const WHITEN_SHADER := """
shader_type canvas_item;
uniform float whiten = 0.0;
void fragment() {
	vec4 c = COLOR;  // already the texture times the modulate
	COLOR = vec4(mix(c.rgb, vec3(1.0), whiten), c.a);
}
"""

var sprite_scale := 0.8
var flip := false
var _frames: Array[Texture2D] = []
var _pop_frames: Array = []
## Points on his body (in frame pixels, from the frame's centre) to pop fire at.
var _body_points: PackedVector2Array = []
var _time := 0.0
var _pop_timer := 0.0
var _shake := Vector2.ZERO
var _shake_timer := 0.0
var _shadow: CharacterShadow


## `shadow` is the Reaper's own shadow: one like it is kept on the same spot.
static func spawn(world: Node, at: Vector2, scale_: float, flip_: bool, shadow: CharacterShadow = null) -> ReaperDeath:
	var death := ReaperDeath.new()
	death.position = at
	death.sprite_scale = scale_
	death.flip = flip_
	if shadow != null:
		death._shadow = CharacterShadow.new()
		death._shadow.radius = shadow.radius
		death._shadow.position = shadow.global_position - at
		death.add_child(death._shadow)
	world.add_child.call_deferred(death)
	return death


func _ready() -> void:
	var shader := Shader.new()
	shader.code = WHITEN_SHADER
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = shader
	_frames.assign(HeroAnimator.sheet_frames(SHEET, "death")["frames"])
	_pop_frames = HeroAnimator.sheet_frames(POP_SHEET)["frames"]
	if _frames.size() > LOOP_B:
		_body_points = _opaque_points(_frames[LOOP_A])


## Phase lengths: the lead-in up to the convulsion, the shaking, then the
## rest of the frames and the hold.
func _intro_time() -> float:
	return (LOOP_B + 1) / FPS


func _outro_time() -> float:
	return _play_on_time() + HOLD_TIME


## The frames between the convulsion and the ascent.
func _play_on_time() -> float:
	return maxf(_ascend_frame() - LOOP_B, 0) / FPS


func _ascend_frame() -> int:
	return mini(ASCEND_FRAME, _frames.size() - 1)


## How far he has risen and whitened: 0 when the convulsion starts, 1 at
## the very end, eased in (cubic) so it starts slow and finishes fast.
func _ascent() -> float:
	var t := clampf((_time - _intro_time()) / (SHAKE_TIME + _outro_time()), 0.0, 1.0)
	return t * t * t


func _process(delta: float) -> void:
	if _frames.is_empty():
		queue_free()
		return
	_time += delta
	var shaking := _time >= _intro_time() and _time < _intro_time() + SHAKE_TIME
	var after := _time >= _intro_time() + SHAKE_TIME
	if after and _time >= _intro_time() + SHAKE_TIME + _outro_time():
		_burst()
		queue_free()
		return
	# Shake: jumps to a new offset every few hundredths of a second.
	_shake_timer -= delta
	if _shake_timer <= 0.0:
		_shake_timer = 0.04
		var strength := 2.5 if shaking else 1.0
		_shake = Vector2(randf_range(-strength, strength), randf_range(-strength * 0.5, strength * 0.5)).round()
	# Fireballs popping all over him.
	if _time >= _intro_time() - 0.3:
		_pop_timer -= delta
		if _pop_timer <= 0.0:
			_pop_timer = POP_EVERY if not after else POP_EVERY_AFTER
			if _time < _intro_time() + SHAKE_TIME + _play_on_time():
				_pop()
	if _shadow != null:
		var ascent := _ascent()
		_shadow.scale = Vector2.ONE * (1.0 - 0.5 * ascent)
		_shadow.modulate.a = 1.0 - 0.6 * ascent
	queue_redraw()


func _frame_index() -> int:
	if _time < _intro_time():
		return mini(int(_time * FPS), _frames.size() - 1)
	var shaking_for := _time - _intro_time()
	if shaking_for < SHAKE_TIME:
		return LOOP_A if int(shaking_for * LOOP_FPS) % 2 == 0 else LOOP_B
	return mini(LOOP_B + 1 + int((shaking_for - SHAKE_TIME) * FPS), _ascend_frame())


## Where his body is now (he rises from where he died).
func _rise() -> Vector2:
	return Vector2(0, -RISE_HEIGHT * _ascent())


## Green particles bursting out of him, plus fast bright sparks.
func _burst() -> void:
	var world := get_parent()
	if world == null:
		return
	var at := global_position + _rise() + Vector2(0, -4)
	var colours := Gradient.new()
	colours.offsets = PackedFloat32Array([0.0, 0.15, 0.55, 1.0])
	colours.colors = PackedColorArray(BURST_COLOURS)
	# [amount, lifetime, speed min, speed max, size min, size max, damping]
	for spec in [[70, 0.9, 40.0, 150.0, 2.0, 4.5, 110.0], [40, 0.6, 120.0, 260.0, 1.0, 2.0, 200.0]]:
		var burst := CPUParticles2D.new()
		burst.one_shot = true
		burst.explosiveness = 1.0
		burst.amount = spec[0]
		burst.lifetime = spec[1]
		burst.direction = Vector2.UP
		burst.spread = 180.0
		burst.initial_velocity_min = spec[2]
		burst.initial_velocity_max = spec[3]
		burst.damping_min = spec[6]
		burst.damping_max = spec[6]
		burst.gravity = Vector2(0, -30)  # drifts upward like the soul it is
		burst.scale_amount_min = spec[4]
		burst.scale_amount_max = spec[5]
		burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		burst.emission_sphere_radius = 14.0 * sprite_scale
		burst.color_ramp = colours
		burst.position = at
		burst.z_index = 6
		burst.finished.connect(burst.queue_free)
		world.add_child(burst)
		burst.emitting = true


func _pop() -> void:
	if _body_points.is_empty() or _pop_frames.is_empty():
		return
	var point := _body_points[randi() % _body_points.size()]
	if flip:
		point.x = -point.x
	var size := randf_range(0.35, 0.65)
	# The flame's base sits on the point, so lift it by half its height.
	var at := global_position + point * sprite_scale + Vector2(0, -10.0 * size)
	var fx := VfxBurst.spawn(get_parent(), at, _pop_frames, randf_range(13.0, 17.0), size)
	if fx != null:
		fx.z_index = 6


func _draw() -> void:
	var frame := _frames[_frame_index()]
	var size := frame.get_size() * sprite_scale
	var ascent := _ascent()
	(material as ShaderMaterial).set_shader_parameter("whiten", ascent)
	draw_set_transform(_shake + _rise(), 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect(frame, Rect2(-size / 2.0, size), false)


## Every few pixels of the frame that his body covers (from the centre).
static func _opaque_points(texture: Texture2D) -> PackedVector2Array:
	var points := PackedVector2Array()
	var image := texture.get_image()
	if image == null:
		return points
	var half := Vector2(image.get_width(), image.get_height()) / 2.0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			if image.get_pixel(x, y).a > 0.5:
				points.append(Vector2(x, y) - half)
	return points
