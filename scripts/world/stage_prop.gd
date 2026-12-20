extends Node2D
class_name StageProp
## An obstacle or decoration from assets/environment/stage/objects/<name>/,
## drawn facing one of 8 directions. Its position is the bottom middle of
## its base, so in the y-sorted world you walk behind it or in front of it.
## The arena owns its collision (blocked squares). Light is blocked by the
## sprite's own outline (traced from its opaque pixels), not its squares,
## so a statue or tree throws a statue- or tree-shaped shadow.

const ROOT := "res://assets/environment/stage/objects/"
const DIRECTIONS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

## texture path -> bottom of its visible pixels (rows of empty margin cut).
static var _bottoms := {}
## texture path -> outline polygons (texture pixels), traced once.
static var _outlines := {}
## Outlines smaller than this (pixels squared) are skipped (twigs, sparks).
const MIN_OUTLINE_AREA := 30.0

var prop_name := ""
var direction := "south"
var shadow_size := Vector2(14, 5)
## Obstacles block light; walk-over decoration (candles, bones) doesn't.
var casts_shadow := false


static func make(name_: String, direction_: String, shadow: Vector2) -> StageProp:
	var prop := StageProp.new()
	prop.prop_name = name_
	prop.direction = direction_
	prop.shadow_size = shadow
	return prop


func _ready() -> void:
	var path := ROOT + prop_name + "/" + direction + ".png"
	var texture: Texture2D = load(path)
	if not _bottoms.has(path):
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		_bottoms[path] = image.get_used_rect().end.y
		_outlines[path] = _trace(image)
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = Vector2(-texture.get_width() / 2.0, -float(_bottoms[path]) + 2.0)
	add_child(sprite)
	if casts_shadow:
		for outline: PackedVector2Array in _outlines[path]:
			var polygon := OccluderPolygon2D.new()
			# Like the walls: only the far side casts, so the lit face stays lit.
			polygon.cull_mode = OccluderPolygon2D.CULL_COUNTER_CLOCKWISE
			var points := PackedVector2Array()
			for point in outline:
				points.append(point + sprite.offset)
			polygon.polygon = Arena._clockwise(points)
			var occluder := LightOccluder2D.new()
			occluder.occluder = polygon
			add_child(occluder)
	queue_redraw()


## The sprite's opaque pixels as a few simplified outline polygons.
static func _trace(image: Image) -> Array[PackedVector2Array]:
	var bits := BitMap.new()
	bits.create_from_image_alpha(image, 0.5)
	var result: Array[PackedVector2Array] = []
	for outline in bits.opaque_to_polygons(Rect2i(Vector2i.ZERO, image.get_size()), 1.5):
		var area := 0.0
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			area += a.x * b.y - b.x * a.y
		if outline.size() >= 3 and absf(area) / 2.0 >= MIN_OUTLINE_AREA:
			result.append(outline)
	return result


func _draw() -> void:
	# A soft contact shadow under the base.
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		points.append(Vector2(cos(a) * shadow_size.x, sin(a) * shadow_size.y - 1.0))
	draw_colored_polygon(points, Color(0, 0, 0, 0.35))
