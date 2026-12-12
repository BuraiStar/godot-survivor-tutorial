extends Node2D
class_name DamageNumber
## A number that pops out of an enemy when it's hit: it jumps up in a random
## direction, falls back down, and fades out. Coloured by damage type;
## critical strikes are bigger and end with "!".

const LIFETIME := 0.9
const GRAVITY := 260.0

## Damage type (SkillTags.Tag) -> colour.
const COLOURS := {
	SkillTags.Tag.PHYSICAL: Color(0.95, 0.95, 0.95),
	SkillTags.Tag.FIRE: Color(1.0, 0.35, 0.2),
	SkillTags.Tag.COLD: Color(0.5, 0.85, 1.0),
	SkillTags.Tag.LIGHTNING: Color(1.0, 0.95, 0.3),
	SkillTags.Tag.CHAOS: Color(0.45, 1.0, 0.35),  # poison
}

## Budget: past this many numbers on screen, only crits (and text like
## "Blocked!") still pop up, so huge fights stay readable and fast.
const MAX_ON_SCREEN := 60
static var on_screen := 0

var _velocity := Vector2.ZERO
var _age := 0.0


## Creates a number at a world position, added to parent.
static func spawn(parent: Node, at: Vector2, amount: float, damage_type: int, crit: bool) -> void:
	if not crit and on_screen >= MAX_ON_SCREEN:
		return
	spawn_text(parent, at, str(maxi(roundi(amount), 1)) + ("!" if crit else ""),
		COLOURS.get(damage_type, COLOURS[SkillTags.Tag.PHYSICAL]), 14 if crit else 10)


## Any short text that pops up the same way, e.g. "Blocked!".
static func spawn_text(parent: Node, at: Vector2, text: String, colour: Color, font_size: int = 10) -> void:
	var number := DamageNumber.new()
	on_screen += 1
	var label := Label.new()
	label.text = text
	label.modulate = colour
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(60, 16)
	label.position = Vector2(-30, -8)
	number.add_child(label)
	number.position = at + Vector2(randf_range(-4, 4), -8)
	number.z_index = 20  # above everything in the world
	# Jump up and to a random side.
	number._velocity = Vector2(randf_range(-45, 45), randf_range(-110, -80))
	parent.add_child(number)


func _exit_tree() -> void:
	on_screen -= 1


func _process(delta: float) -> void:
	_age += delta
	_velocity.y += GRAVITY * delta
	position += _velocity * delta
	# Solid for the first half, then fades out.
	modulate.a = clampf(2.0 * (1.0 - _age / LIFETIME), 0.0, 1.0)
	if _age >= LIFETIME:
		queue_free()
