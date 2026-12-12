extends Resource
class_name SkillPalette
## An alt colour for a skill's effects (like a fighting game's costume
## colours). The gradient goes from the colour for the darkest pixels
## (left) to the colour for the brightest (right); the gradient_map shader
## recolours every effect of the skill with it. Edit the .tres files in
## assets/palettes/ in the Godot editor; add new ones to PATHS.
## Index 0 is "Default": the original art, no shader.

const SHADER := preload("res://assets/shaders/gradient_map.gdshader")
const PATHS: Array[String] = [
	"res://assets/palettes/frost.tres",
	"res://assets/palettes/void.tres",
	"res://assets/palettes/toxic.tres",
	"res://assets/palettes/holy.tres",
	"res://assets/palettes/blood.tres",
	"res://assets/palettes/inferno.tres",
	"res://assets/palettes/shadow.tres",
]

@export var palette_name := ""
@export var gradient: Gradient

var _material: ShaderMaterial
static var _loaded: Array[SkillPalette] = []


## How many choices there are, "Default" included.
static func count() -> int:
	return PATHS.size() + 1


## The palette at an index (null for 0 = Default, or out of range).
static func by_index(index: int) -> SkillPalette:
	if _loaded.is_empty():
		for path in PATHS:
			_loaded.append(load(path))
	if index <= 0 or index > _loaded.size():
		return null
	return _loaded[index - 1]


static func display_name(index: int) -> String:
	var palette := by_index(index)
	return palette.palette_name if palette != null else "Default"


## Gives a node (projectile, effect...) the palette's look; null = original.
static func apply(node: CanvasItem, palette: SkillPalette) -> void:
	if node != null and palette != null:
		node.material = palette.get_material()


## One shared material per palette.
func get_material() -> ShaderMaterial:
	if _material == null:
		var texture := GradientTexture1D.new()
		texture.gradient = gradient
		texture.width = 256
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter("gradient", texture)
	return _material


## A colour from the gradient, for things drawn without the shader
## (lightning arcs, glow lights). 0 = darkest end, 1 = brightest.
func get_colour(at: float = 0.6) -> Color:
	return gradient.sample(at)
