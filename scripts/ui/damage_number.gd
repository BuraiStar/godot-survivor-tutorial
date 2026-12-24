extends Node2D
class_name DamageNumber
## Numbers that pop out of enemies when they're hit: each jumps up in a
## random direction, falls back down, and fades out. Coloured by damage
## type; critical strikes are bigger and end with "!".
##
## For speed there is ONE DamageNumber node per world (the room), which
## draws every number on screen itself, instead of a node and a Label for
## each number (big fights made and freed thousands a second).

const LIFETIME := 0.9
const GRAVITY := 260.0
const OUTLINE := 3
const OUTLINE_COLOUR := Color(0, 0, 0, 0.9)

## Damage type (SkillTags.Tag) -> colour.
const COLOURS := {
	SkillTags.Tag.PHYSICAL: Color(0.95, 0.95, 0.95),
	SkillTags.Tag.FIRE: Color(1.0, 0.35, 0.2),
	SkillTags.Tag.COLD: Color(0.5, 0.85, 1.0),
	SkillTags.Tag.LIGHTNING: Color(1.0, 0.95, 0.3),
	SkillTags.Tag.CHAOS: Color(0.45, 1.0, 0.35),  # poison
}

## Budget: past this many numbers on screen, only crits (and text like
## "Blocked!") still pop up, so huge fights stay readable and fast. Set by
## the Graphics quality option (GameSettings.apply_quality); 0 = numbers off
## (text like "Culled" still shows).
static var max_on_screen := 60
## Hard cap, crits and text included.
const HARD_CAP := 160
static var on_screen := 0

## One entry per number: [position, velocity, age, text, colour, font size].
var _numbers: Array = []
static var _layers := {}  # world -> its DamageNumber
static var _font: Font


## A number at a world position, in parent (the world).
static func spawn(parent: Node, at: Vector2, amount: float, damage_type: int, crit: bool) -> void:
	if not crit and on_screen >= max_on_screen:
		return
	if max_on_screen <= 0:
		return
	spawn_text(parent, at, str(maxi(roundi(amount), 1)) + ("!" if crit else ""),
		COLOURS.get(damage_type, COLOURS[SkillTags.Tag.PHYSICAL]), 14 if crit else 10)


## Any short text that pops up the same way, e.g. "Blocked!".
static func spawn_text(parent: Node, at: Vector2, text: String, colour: Color, font_size: int = 10) -> void:
	if parent == null or on_screen >= HARD_CAP:
		return
	var layer := _layer_for(parent)
	if layer == null:
		return
	on_screen += 1
	layer._numbers.append([at + Vector2(randf_range(-4, 4), -8),
		Vector2(randf_range(-45, 45), randf_range(-110, -80)), 0.0, text, colour, font_size])
	layer.set_process(true)


static func _layer_for(parent: Node) -> DamageNumber:
	var layer = _layers.get(parent)
	if layer != null and is_instance_valid(layer):
		return layer
	if not parent.is_inside_tree():
		return null
	layer = DamageNumber.new()
	layer.name = "DamageNumbers"
	layer.z_index = 20  # above everything in the world
	_layers[parent] = layer
	parent.add_child(layer)
	return layer


func _ready() -> void:
	if _font == null:
		_font = ThemeDB.fallback_font
		var theme_font = load("res://resources/themes/theme.tres")
		if theme_font is Theme and theme_font.default_font != null:
			_font = theme_font.default_font


func _exit_tree() -> void:
	on_screen = maxi(on_screen - _numbers.size(), 0)
	_numbers.clear()
	for key in _layers.keys():
		if _layers[key] == self or not is_instance_valid(key):
			_layers.erase(key)


func _process(delta: float) -> void:
	var kept: Array = []
	for number in _numbers:
		number[2] += delta
		if number[2] >= LIFETIME:
			continue
		number[1].y += GRAVITY * delta
		number[0] += number[1] * delta
		kept.append(number)
	on_screen = maxi(on_screen - (_numbers.size() - kept.size()), 0)
	_numbers = kept
	if _numbers.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for number in _numbers:
		var text: String = number[3]
		var size: int = number[5]
		var colour: Color = number[4]
		# Solid for the first half, then fades out.
		var alpha := clampf(2.0 * (1.0 - number[2] / LIFETIME), 0.0, 1.0)
		var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at: Vector2 = number[0] + Vector2(-width / 2.0, size * 0.4)
		draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, OUTLINE,
			Color(OUTLINE_COLOUR, OUTLINE_COLOUR.a * alpha))
		draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(colour, alpha))
