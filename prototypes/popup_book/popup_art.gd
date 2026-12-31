extends RefCounted
class_name PopupArt
## Shared art for the three pop-up book prototypes: the floor, the props
## (with their 8 facings) and the hero / zombie animation frames.

const OBJECTS := "res://assets/environment/stage/objects/"
const FLOOR_TILE := "res://assets/environment/stage/tilesets/gloom_path/tile_00.png"
const HERO_SHEET := "res://assets/characters/heroes/ranger_anim/ranger_sheet.json"
const ZOMBIE_SHEET := "res://assets/characters/enemies/zombie.json"
## Facings in the order of the angle they're seen from (0 = from the south,
## going counter-clockwise when looking down).
const DIRS := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]

static var _base_cache := {}
static var _sheets := {}


static func prop_texture(prop: String, dir: String = "south") -> Texture2D:
	var path := OBJECTS + prop + "/" + dir + ".png"
	if not ResourceLoader.exists(path):
		path = OBJECTS + prop + "/south.png"
	return load(path)


## How many transparent rows sit under the art, so it can stand on its base.
static func bottom_padding(texture: Texture2D) -> int:
	var key := texture.resource_path if texture.resource_path != "" else str(texture.get_instance_id())
	if _base_cache.has(key):
		return _base_cache[key]
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var pad := 0
	for y in range(image.get_height() - 1, -1, -1):
		var solid := false
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.2:
				solid = true
				break
		if solid:
			break
		pad += 1
	_base_cache[key] = pad
	return pad


## The floor of the demo room as one image.
static func floor_image(size: Vector2i) -> Image:
	var tile: Image = (load(FLOOR_TILE) as Texture2D).get_image()
	if tile.is_compressed():
		tile.decompress()
	tile.convert(Image.FORMAT_RGBA8)
	var variants: Array[Image] = [tile]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var ts := tile.get_width()
	for y in ceili(size.y / float(ts)):
		for x in ceili(size.x / float(ts)):
			var v: Image = variants[rng.randi() % variants.size()]
			image.blit_rect(v, Rect2i(0, 0, ts, ts), Vector2i(x * ts, y * ts))
	return image


## {frames: Array of Texture2D, tags: {name: Vector2i}, fps, faces_left}
static func sheet(json_path: String) -> Dictionary:
	if _sheets.has(json_path):
		return _sheets[json_path]
	var animator := HeroAnimator._read_sheet(json_path)
	var info := {"frames": animator._frames, "tags": animator._tags, "fps": animator.fps,
		"faces_left": animator.faces_left}
	animator.free()
	_sheets[json_path] = info
	return info


static func frame(info: Dictionary, tag: String, t: float) -> Texture2D:
	var tags: Dictionary = info["tags"]
	var span: Vector2i = tags.get(tag, tags.get("move", tags.get("run", Vector2i.ZERO)))
	var count := span.y - span.x + 1
	var index := span.x + int(t * float(info["fps"])) % maxi(count, 1)
	return info["frames"][index]


## A caption in the corner of the screen saying which option this is.
static func caption(parent: Node, text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	var label := Label.new()
	label.text = text
	label.position = Vector2(8, 6)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	layer.add_child(label)
	parent.add_child(layer)
