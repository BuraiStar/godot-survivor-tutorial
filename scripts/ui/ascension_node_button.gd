extends Control
class_name AscensionNodeButton
## One node of the Ascension tree. Bright when owned, outlined when you can
## buy it, dark when locked. Class nodes are diamonds.

signal hovered(id: String)
signal clicked(id: String)

const SIZES := {Ascension.Size.SMALL: 12.0, Ascension.Size.NOTABLE: 17.0, Ascension.Size.KEYSTONE: 23.0}

var node_id: String


func _ready() -> void:
	var node: Dictionary = Ascension.get_nodes()[node_id]
	var diameter: float = SIZES[node["size"]]
	custom_minimum_size = Vector2(diameter, diameter)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): hovered.emit(node_id))


func _get_tooltip(_at: Vector2) -> String:
	return Ascension.describe(node_id)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(node_id)
		accept_event()


func _draw() -> void:
	var node: Dictionary = Ascension.get_nodes()[node_id]
	var colour: Color = node["colour"]
	var centre := size / 2.0
	var radius := size.x / 2.0
	var owned := Ascension.is_owned(node_id)
	var available := Ascension.is_available(node_id)
	var fill := colour if owned else (colour.darkened(0.55) if available else Color(0.18, 0.17, 0.2))
	var outline := Color.WHITE if owned else (Color(1.0, 0.85, 0.45) if Ascension.can_buy(node_id) else Color(0.4, 0.4, 0.45))
	if node["class"] != "":
		var points := PackedVector2Array([centre + Vector2(0, -radius), centre + Vector2(radius, 0),
			centre + Vector2(0, radius), centre + Vector2(-radius, 0)])
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, outline, 1.0)
	else:
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius - 0.5, 0.0, TAU, 24, outline, 1.0)
		if node["size"] == Ascension.Size.KEYSTONE:
			draw_arc(centre, radius - 4.0, 0.0, TAU, 24, outline, 1.0)
