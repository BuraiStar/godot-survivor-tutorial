extends Node2D
class_name ReaperDeath
## The Reaper's death, old-school style: he screams and starts to crack
## with green light, then shakes in place for SHAKE_TIME seconds while green
## fireballs pop one after another all over his body. Then the animation
## plays on to its brightest frame, where he turns white and drifts upward
## as he fades away.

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
## The frame he ascends on (index within the "death" tag), and how long he
## takes to whiten, rise RISE_HEIGHT pixels and fade out.
const ASCEND_FRAME := 11
const ASCEND_TIME := 1.4
const RISE_HEIGHT := 34.0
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


static func spawn(world: Node, at: Vector2, scale_: float, flip_: bool) -> ReaperDeath:
	var death := ReaperDeath.new()
	death.position = at
	death.sprite_scale = scale_
	death.flip = flip_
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


## Phase lengths: the lead-in up to the convulsion, the shaking, the fade.
func _intro_time() -> float:
	return (LOOP_B + 1) / FPS


func _outro_time() -> float:
	return _play_on_time() + ASCEND_TIME


## The frames between the convulsion and the ascent.
func _play_on_time() -> float:
	return maxf(_ascend_frame() - LOOP_B, 0) / FPS


func _ascend_frame() -> int:
	return mini(ASCEND_FRAME, _frames.size() - 1)


## 0 until he starts to ascend, then up to 1 when he's gone.
func _ascent() -> float:
	var t := _time - _intro_time() - SHAKE_TIME - _play_on_time()
	return clampf(t / ASCEND_TIME, 0.0, 1.0) if t > 0.0 else 0.0


func _process(delta: float) -> void:
	if _frames.is_empty():
		queue_free()
		return
	_time += delta
	var shaking := _time >= _intro_time() and _time < _intro_time() + SHAKE_TIME
	var after := _time >= _intro_time() + SHAKE_TIME
	if after and _time >= _intro_time() + SHAKE_TIME + _outro_time():
		queue_free()
		return
	# Shake: jumps to a new offset every few hundredths of a second.
	_shake_timer -= delta
	if _shake_timer <= 0.0:
		_shake_timer = 0.04
		var strength := 2.5 if shaking else (1.0 if not after else (0.6 if _ascent() <= 0.0 else 0.0))
		_shake = Vector2(randf_range(-strength, strength), randf_range(-strength * 0.5, strength * 0.5)).round()
	# Fireballs popping all over him.
	if _time >= _intro_time() - 0.3:
		_pop_timer -= delta
		if _pop_timer <= 0.0:
			_pop_timer = POP_EVERY if not after else POP_EVERY_AFTER
			if _ascent() <= 0.0:
				_pop()
	queue_redraw()


func _frame_index() -> int:
	if _time < _intro_time():
		return mini(int(_time * FPS), _frames.size() - 1)
	var shaking_for := _time - _intro_time()
	if shaking_for < SHAKE_TIME:
		return LOOP_A if int(shaking_for * LOOP_FPS) % 2 == 0 else LOOP_B
	return mini(LOOP_B + 1 + int((shaking_for - SHAKE_TIME) * FPS), _ascend_frame())


## Fully there until he ascends, then fades out over the second half of it.
func _alpha() -> float:
	return clampf(1.0 - (_ascent() - 0.4) / 0.6, 0.0, 1.0)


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
	(material as ShaderMaterial).set_shader_parameter("whiten", clampf(ascent / 0.6, 0.0, 1.0) * 0.9)
	var rise := Vector2(0, -RISE_HEIGHT * ascent * ascent)  # speeds up as he goes
	draw_set_transform(_shake + rise, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture_rect(frame, Rect2(-size / 2.0, size), false, Color(1, 1, 1, _alpha()))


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
