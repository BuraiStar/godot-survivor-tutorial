extends Node2D
class_name StunStars
## Little stars circling over a stunned character's head until the stun
## wears off.

const STARS := 3
const RADIUS := Vector2(8.0, 3.0)
const SPIN := 6.0

var character: BaseCharacter
var _time := 0.0
var _height := 16.0
## The top of the head, from the sprite's centre, in unscaled sprite pixels:
## the stars follow the sprite when it's lifted, scaled or tipped (Punt).
var _head := 16.0


static func attach(character_: BaseCharacter) -> void:
	for child in character_.get_children():
		if child is StunStars:
			return
	var stars := StunStars.new()
	stars.character = character_
	character_.add_child(stars)


static var _unshaded: CanvasItemMaterial
static var _tops := {}


func _ready() -> void:
	z_index = 3
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # visible in the dark
	material = _unshaded
	# Just over the top of the sprite (one frame of it, if it's a sheet).
	var sprite := character.sprite
	if sprite != null and sprite.texture != null:
		var frame_size := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
		# (pixels read back once per texture: a stun build stuns dozens a second)
		var key := [sprite.texture, sprite.hframes, sprite.vframes]
		var top = _tops.get(key)
		if top == null:
			top = 0.0
			var image := sprite.texture.get_image()
			if image != null:
				var frame := image.get_region(Rect2i(Vector2i.ZERO, Vector2i(frame_size)))
				if not frame.is_invisible():
					top = float(frame.get_used_rect().position.y)
			_tops[key] = top
		_head = frame_size.y / 2.0 - top


func _process(delta: float) -> void:
	if not is_instance_valid(character) or character.health <= 0.0 or not character.is_stunned():
		queue_free()
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var centre := Vector2(0, -_height)
	var sprite := character.sprite if is_instance_valid(character) else null
	if sprite != null:
		var head := Vector2(0, -(_head + 4.0 / maxf(absf(sprite.scale.y), 0.01)) * absf(sprite.scale.y))
		centre = sprite.position + head.rotated(sprite.rotation)
	for i in STARS:
		var angle := _time * SPIN + TAU * i / STARS
		var at := Vector2(cos(angle) * RADIUS.x, sin(angle) * RADIUS.y).round() + centre.round()
		var back := sin(angle) < 0.0  # the far side of the circle: dimmer
		var colour := Color(1.0, 0.92, 0.35, 0.55 if back else 1.0)
		# A 5-pixel plus with a bright middle.
		draw_rect(Rect2(at + Vector2(-2, 0), Vector2(5, 1)), colour)
		draw_rect(Rect2(at + Vector2(0, -2), Vector2(1, 5)), colour)
		draw_rect(Rect2(at, Vector2.ONE), Color(1, 1, 0.9, colour.a))
