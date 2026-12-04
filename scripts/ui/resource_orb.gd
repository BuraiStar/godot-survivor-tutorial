extends Control
class_name ResourceOrb
## A round "orb" (like Diablo / Path of Exile) that fills from the bottom up:
## health bottom-left, mana bottom-right. The health orb can also show
## energy shield as a blue half orb over its right side.

const RADIUS := 32.0
const SEGMENTS := 48

var fill_colour := Color(0.75, 0.1, 0.12)
## 0 to 1.
var fill := 1.0
## Energy shield overlay (0 to 1). Hidden if show_overlay is false.
var show_overlay := false
var overlay_fill := 0.0
var overlay_colour := Color(0.3, 0.6, 1.0, 0.92)

var _value_label: Label
var _overlay_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * RADIUS * 2.0
	size = custom_minimum_size

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_label = _make_label(box, Color(0.75, 0.9, 1.0))
	_value_label = _make_label(box, Color.WHITE)


## current/maximum go in the middle of the orb; overlay_* is the energy shield.
func set_values(current: float, maximum: float, overlay_current: float = 0.0, overlay_maximum: float = 0.0) -> void:
	fill = clampf(current / maxf(maximum, 0.001), 0.0, 1.0)
	_value_label.text = "%d/%d" % [ceili(current), roundi(maximum)]
	show_overlay = overlay_maximum > 0.0
	overlay_fill = clampf(overlay_current / maxf(overlay_maximum, 0.001), 0.0, 1.0)
	_overlay_label.visible = show_overlay
	_overlay_label.text = "%d/%d" % [ceili(overlay_current), roundi(overlay_maximum)]
	queue_redraw()


func _draw() -> void:
	var centre := Vector2.ONE * RADIUS
	draw_circle(centre, RADIUS, Color(0.05, 0.04, 0.05, 0.85))  # empty glass
	_draw_fill(centre, fill, fill_colour, false)
	if show_overlay:
		_draw_fill(centre, overlay_fill, overlay_colour, true)
		# Thin line splitting the two halves.
		draw_line(centre + Vector2(0, -RADIUS), centre + Vector2(0, RADIUS), Color(0.7, 0.85, 1.0, 0.5), 1.0)
	# Shine, then the rim.
	draw_circle(centre + Vector2(-RADIUS * 0.35, -RADIUS * 0.45), RADIUS * 0.22, Color(1, 1, 1, 0.12))
	draw_arc(centre, RADIUS, 0.0, TAU, SEGMENTS, Color(0.55, 0.45, 0.3), 2.0)


## Draws the part of the circle below the fill level (only the right half if half_only).
func _draw_fill(centre: Vector2, amount: float, colour: Color, half_only: bool) -> void:
	if amount <= 0.0:
		return
	var circle := PackedVector2Array()
	for i in SEGMENTS:
		circle.append(centre + Vector2.RIGHT.rotated(TAU * i / SEGMENTS) * (RADIUS - 1.0))
	var top := centre.y + RADIUS - 2.0 * RADIUS * amount
	var left := centre.x if half_only else centre.x - RADIUS
	var right := centre.x + RADIUS
	var area := PackedVector2Array([
		Vector2(left, top), Vector2(right, top),
		Vector2(right, centre.y + RADIUS), Vector2(left, centre.y + RADIUS)])
	for shape in Geometry2D.intersect_polygons(circle, area):
		draw_colored_polygon(shape, colour)
	# Brighter surface line on top of the liquid.
	if amount < 1.0:
		var half_width := sqrt(maxf(RADIUS * RADIUS - pow(top - centre.y, 2.0), 0.0))
		var line_start := centre.x if half_only else centre.x - half_width
		draw_line(Vector2(line_start, top), Vector2(centre.x + half_width, top), colour.lightened(0.4), 1.0)


static func _make_label(parent: Control, colour: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = colour
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	parent.add_child(label)
	return label
