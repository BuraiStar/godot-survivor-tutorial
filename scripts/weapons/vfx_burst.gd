extends Node2D
class_name VfxBurst
## A one-shot animated effect (e.g. a fireball's explosion): plays its
## frames once where it was spawned, then removes itself.

var frames: Array[Texture2D] = []
var frames_per_second := 12.0
## Drawn this far from its position (e.g. sorted by y at one spot but drawn
## lower, on the ground).
var draw_offset := Vector2.ZERO
var sprite_scale := 0.5
## Seconds the last frame stays after playing (fading out over its last
## second), e.g. a boss's body after its death animation. 0 = gone at once.
var hold_time := 0.0
var _time := 0.0

## Effects budget: "optional" effects (the many small hit sparks and zaps)
## are skipped while this many effects are already playing, so huge fights
## don't drown in them. Big effects (explosions, novas) always play.
static var MAX_OPTIONAL := 50  # set by the Graphics quality option
static var playing := 0


static func spawn(world: Node, at: Vector2, frames_: Array, fps: float, scale_: float,
		optional: bool = false) -> VfxBurst:
	if frames_.is_empty() or (optional and playing >= MAX_OPTIONAL):
		return null
	var fx := VfxBurst.new()
	playing += 1  # counted now: it's added to the world at the end of the frame
	fx.frames.assign(frames_)
	fx.frames_per_second = fps
	fx.sprite_scale = scale_
	fx.position = at
	fx.z_index = 5  # over characters
	world.add_child.call_deferred(fx)
	return fx


func _exit_tree() -> void:
	playing -= 1


func _process(delta: float) -> void:
	var before := int(_time * frames_per_second)
	_time += delta
	var now := int(_time * frames_per_second)
	var length := frames.size() / frames_per_second
	if _time >= length + hold_time:
		queue_free()
	elif now != before or _time >= length:
		queue_redraw()


func _draw() -> void:
	var index := mini(int(_time * frames_per_second), frames.size() - 1)
	if index < 0:
		return
	var frame := frames[index]
	var size := frame.get_size() * sprite_scale
	var left := frames.size() / frames_per_second + hold_time - _time  # seconds until it's gone
	var alpha := clampf(left, 0.0, 1.0) if hold_time > 0.0 else 1.0
	draw_texture_rect(frame, Rect2(draw_offset - size / 2.0, size), false, Color(1, 1, 1, alpha), false)
