extends Node2D
class_name StageProp
## An obstacle or decoration from assets/environment/stage/objects/<name>/,
## drawn facing one of 8 directions. Its position is the bottom middle of
## its base, so in the y-sorted world you walk behind it or in front of it.
## The arena owns its collision (blocked squares). Props don't block light
## (cast shadows from sprites looked wrong); a soft contact shadow sits
## under each one.

const ROOT := "res://assets/environment/stage/objects/"
const DIRECTIONS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

## texture path -> bottom of its visible pixels (rows of empty margin cut).
static var _bottoms := {}
## texture path -> its visible pixels' rectangle.
static var _used := {}

var prop_name := ""
var direction := "south"
var shadow_size := Vector2(14, 5)
## Fence pieces: the position is the middle of the fence line on the
## ground (between its two posts), not the bottom of the sprite.
var anchor_middle := false


static func make(name_: String, direction_: String, shadow: Vector2) -> StageProp:
	var prop := StageProp.new()
	prop.prop_name = name_
	prop.direction = direction_
	prop.shadow_size = shadow
	return prop


func _ready() -> void:
	var path := ROOT + prop_name + "/" + direction + ".png"
	if not ResourceLoader.exists(path):
		path = ROOT + prop_name + "/south.png"  # one-facing props (pots, chests)
	var texture: Texture2D = load(path)
	if not _bottoms.has(path):
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		_bottoms[path] = image.get_used_rect().end.y
		_used[path] = image.get_used_rect()
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = Vector2(-texture.get_width() / 2.0, -float(_bottoms[path]) + 2.0)
	if anchor_middle:
		# The posts stand about 24 px tall; the fence's foot runs 6 px
		# above the sprite's bottom edge.
		var used: Rect2i = _used[path]
		var foot := Vector2(used.get_center().x, used.end.y - 6.0)
		if direction != "south" and direction != "north":
			foot.y = (used.position.y + 24.0 + used.end.y - 6.0) / 2.0
		sprite.offset = -foot
	add_child(sprite)
	queue_redraw()


func _draw() -> void:
	if shadow_size == Vector2.ZERO:
		return
	# A soft contact shadow under the base.
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		points.append(Vector2(cos(a) * shadow_size.x, sin(a) * shadow_size.y - 1.0))
	draw_colored_polygon(points, Color(0, 0, 0, 0.35))
