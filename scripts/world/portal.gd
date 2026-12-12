extends Node2D
class_name Portal
## A swirling portal to one of the next rooms on the map, opened when a room
## is cleared. Walk into it to go there. Colour = room type:
##   green event, blue monsters, red elite, black boss, gold shop.

signal entered(room: MapNode)

const COLOURS := {
	MapNode.RoomType.EVENT: Color(0.3, 0.95, 0.4),
	MapNode.RoomType.MONSTER: Color(0.3, 0.55, 1.0),
	MapNode.RoomType.ELITE: Color(1.0, 0.25, 0.2),
	MapNode.RoomType.BOSS: Color(0.08, 0.02, 0.1),
	MapNode.RoomType.SHOP: Color(1.0, 0.8, 0.2),
	MapNode.RoomType.START: Color(0.7, 0.7, 0.7),
}
const NAMES := {
	MapNode.RoomType.EVENT: "Event",
	MapNode.RoomType.MONSTER: "Monsters",
	MapNode.RoomType.ELITE: "Elite",
	MapNode.RoomType.BOSS: "Boss",
	MapNode.RoomType.SHOP: "Shop",
	MapNode.RoomType.START: "Start",
}
const RADIUS := Vector2(11, 16)  # an upright oval
const ENTER_RADIUS := 10.0
const SPARKS := 10

var room: MapNode
var _time := 0.0
var _used := false
var _label: Label


func _ready() -> void:
	add_to_group("portal")
	z_index = -1
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.6) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_label = Label.new()
	_label.text = NAMES[room.type]
	if room.type in [MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE] and room.layout != MapNode.Layout.OPEN:
		_label.text += "\n" + room.get_layout_name()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.modulate = get_colour().lightened(0.5) if room.type != MapNode.RoomType.BOSS else Color(0.85, 0.6, 1.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-50, RADIUS.y + 2)
	_label.size = Vector2(100, 10)
	add_child(_label)


func get_colour() -> Color:
	return COLOURS[room.type]


func _physics_process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _used or scale.x < 0.9:
		return
	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player != null and player.health > 0.0 \
			and global_position.distance_to(player.global_position) <= ENTER_RADIUS:
		_used = true
		entered.emit(room)


func _draw() -> void:
	var colour := get_colour()
	var is_dark := room.type == MapNode.RoomType.BOSS
	var rim := Color(0.6, 0.2, 0.8) if is_dark else colour.lightened(0.4)
	# Outer glow, the dark middle, then the swirl.
	_draw_oval(RADIUS * (1.35 + 0.05 * sin(_time * 4.0)), Color(rim, 0.18))
	_draw_oval(RADIUS, colour.darkened(0.55) if not is_dark else colour)
	for ring in 4:
		var size := RADIUS * (1.0 - ring * 0.2)
		var start := _time * (3.0 + ring) * (1 if ring % 2 == 0 else -1)
		_draw_oval_arc(size, start, start + PI * 1.2, Color(rim, 0.9 - ring * 0.15), 1.5)
	# Sparks spiralling inwards.
	for i in SPARKS:
		var t := fmod(_time * 0.8 + float(i) / SPARKS, 1.0)
		var angle := TAU * i / SPARKS + t * 4.0
		var point := Vector2(cos(angle) * RADIUS.x, sin(angle) * RADIUS.y) * (1.3 - t)
		draw_circle(point, 1.0, Color(rim.lightened(0.3), 1.0 - t))


func _draw_oval(radius: Vector2, colour: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var angle := TAU * i / 24.0
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_colored_polygon(points, colour)


func _draw_oval_arc(radius: Vector2, from: float, to: float, colour: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 13:
		var angle := lerpf(from, to, i / 12.0)
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_polyline(points, colour, width)
