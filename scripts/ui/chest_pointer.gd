extends Control
class_name ChestPointer
## Arrows that lead you to unopened chests (gold) and to events you haven't
## started yet (in the event's colour). Off screen: an arrow at the screen
## edge pointing towards it. On screen: a small bobbing arrow above chests.

const EDGE_MARGIN := 22.0
## Extra room at the top (objective text) and bottom (orbs, exp bar).
const TOP_MARGIN := 34.0
const BOTTOM_MARGIN := 74.0
const CHEST_COLOUR := Color(1.0, 0.82, 0.3)

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## [node, colour, is_chest] for everything worth pointing at.
func _get_targets() -> Array:
	var targets := []
	for chest in get_tree().get_nodes_in_group("chest"):
		if not chest.opened:
			targets.append([chest, CHEST_COLOUR, true])
	for encounter in get_tree().get_nodes_in_group("encounter"):
		if encounter.state == Encounter.State.DORMANT:
			targets.append([encounter, encounter.get_colour(), false])
	return targets


func _draw() -> void:
	var screen := get_viewport_rect().size
	var inner := Rect2(Vector2(EDGE_MARGIN, TOP_MARGIN), screen - Vector2(EDGE_MARGIN * 2.0, TOP_MARGIN + BOTTOM_MARGIN))
	for target in _get_targets():
		var node: Node2D = target[0]
		var colour: Color = target[1]
		var on_screen := node.get_global_transform_with_canvas().origin
		if inner.has_point(on_screen):
			if target[2]:
				var bob := sin(_time * 5.0) * 2.0
				_draw_arrow(on_screen + Vector2(0, -20 + bob), Vector2.DOWN, colour, 5.0)
			continue
		# Off screen: put the arrow where the line from the centre leaves the screen.
		var middle := inner.get_center()
		var direction := middle.direction_to(on_screen)
		var scale_x := (inner.size.x / 2.0) / maxf(absf(direction.x), 0.001)
		var scale_y := (inner.size.y / 2.0) / maxf(absf(direction.y), 0.001)
		var at := middle + direction * minf(scale_x, scale_y)
		var pulse := 1.0 + 0.12 * sin(_time * 6.0)
		_draw_arrow(at, direction, colour, 7.0 * pulse)
		if target[2]:
			draw_rect(Rect2(at - direction * 12.0 - Vector2(3, 2), Vector2(6, 4)), colour)  # tiny chest icon


func _draw_arrow(tip: Vector2, direction: Vector2, colour: Color, size: float) -> void:
	var back := tip - direction * size * 1.4
	var side := direction.orthogonal() * size * 0.7
	var points := PackedVector2Array([tip, back + side, back - side])
	draw_colored_polygon(points, colour)
	draw_polyline(PackedVector2Array([tip, back + side, back - side, tip]), Color(0, 0, 0, 0.8), 1.0)
