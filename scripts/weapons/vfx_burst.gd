extends Node2D
class_name VfxBurst
## A one-shot animated effect (e.g. a fireball's explosion): plays its
## frames once where it was spawned, then removes itself.

var frames: Array[Texture2D] = []
var frames_per_second := 12.0
var sprite_scale := 0.5
var _time := 0.0

## Effects budget: "optional" effects (the many small hit sparks and zaps)
## are skipped while this many effects are already playing, so huge fights
## don't drown in them. Big effects (explosions, novas) always play.
const MAX_OPTIONAL := 50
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
	if now >= frames.size():
		queue_free()
	elif now != before:
		queue_redraw()


func _draw() -> void:
	var index := int(_time * frames_per_second)
	if index >= frames.size():
		return
	var frame := frames[index]
	var size := frame.get_size() * sprite_scale
	draw_texture_rect(frame, Rect2(-size / 2.0, size), false)
