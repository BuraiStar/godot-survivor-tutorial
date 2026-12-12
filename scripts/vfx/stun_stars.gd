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


static func attach(character_: BaseCharacter) -> void:
	for child in character_.get_children():
		if child is StunStars:
			return
	var stars := StunStars.new()
	stars.character = character_
	character_.add_child(stars)


func _ready() -> void:
	z_index = 3
	material = CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # visible in the dark
	# Just over the top of the sprite.
	if character.sprite != null and character.sprite.texture != null:
		var image := character.sprite.texture.get_image()
		var top := 0.0
		if image != null:
			top = image.get_used_rect().position.y
		var size := character.sprite.texture.get_size()
		_height = (size.y / 2.0 - top) * absf(character.sprite.scale.y) - character.sprite.position.y + 4.0


func _process(delta: float) -> void:
	if not is_instance_valid(character) or character.health <= 0.0 or not character.is_stunned():
		queue_free()
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	for i in STARS:
		var angle := _time * SPIN + TAU * i / STARS
		var at := Vector2(cos(angle) * RADIUS.x, sin(angle) * RADIUS.y - _height).round()
		var back := sin(angle) < 0.0  # the far side of the circle: dimmer
		var colour := Color(1.0, 0.92, 0.35, 0.55 if back else 1.0)
		# A 5-pixel plus with a bright middle.
		draw_rect(Rect2(at + Vector2(-2, 0), Vector2(5, 1)), colour)
		draw_rect(Rect2(at + Vector2(0, -2), Vector2(1, 5)), colour)
		draw_rect(Rect2(at, Vector2.ONE), Color(1, 1, 0.9, colour.a))
