extends Control
## The floor map: rooms from START (bottom) to BOSS (top).
## Click a highlighted room to enter it. I / O / C still open the panels.

const ROOM_SIZE := Vector2(20, 20)
## Area of the screen the map is drawn in (viewport is 640x360).
const MAP_RECT := Rect2(140, 14, 330, 332)

const ROOM_LETTERS := {
	MapNode.RoomType.START: "S",
	MapNode.RoomType.MONSTER: "M",
	MapNode.RoomType.ELITE: "E",
	MapNode.RoomType.EVENT: "?",
	MapNode.RoomType.BOSS: "B",
}
const ROOM_NAMES := {
	MapNode.RoomType.START: "Start",
	MapNode.RoomType.MONSTER: "Monsters",
	MapNode.RoomType.ELITE: "Elite",
	MapNode.RoomType.EVENT: "Event",
	MapNode.RoomType.BOSS: "Boss",
}
const ROOM_COLOURS := {
	MapNode.RoomType.START: Color(0.6, 0.6, 0.6),
	MapNode.RoomType.MONSTER: Color(0.75, 0.3, 0.25),
	MapNode.RoomType.ELITE: Color(0.9, 0.55, 0.15),
	MapNode.RoomType.EVENT: Color(0.3, 0.55, 0.85),
	MapNode.RoomType.BOSS: Color(0.6, 0.15, 0.6),
}

var _canvas: Control
var _floor_label: Label
var _event_popup: Control


func _ready() -> void:
	if not RunState.is_running():
		RunState.start_run(1)  # launched map.tscn directly from the editor
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = Color(0.12, 0.1, 0.12)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_links)

	_build_info_panel()
	_build_rooms()

	var ui := GameUI.new()
	add_child(ui)
	ui.setup(RunState.player)


func _build_rooms() -> void:
	for child in _canvas.get_children():
		child.free()
	for layer in RunState.map:
		for room: MapNode in layer:
			_canvas.add_child(_make_room_button(room))
	_floor_label.text = "Floor %d / %d" % [RunState.get_floor(), MapGenerator.LAYER_COUNT]
	_canvas.queue_redraw()


func _make_room_button(room: MapNode) -> Button:
	var button := Button.new()
	button.text = ROOM_LETTERS[room.type]
	button.size = ROOM_SIZE
	button.position = get_room_position(room) - ROOM_SIZE / 2.0
	button.tooltip_text = ROOM_NAMES[room.type]
	button.focus_mode = Control.FOCUS_NONE

	var available := RunState.is_available(room)
	var is_current := room == RunState.current_node
	var colour: Color = ROOM_COLOURS[room.type]
	if not available and not room.visited:
		colour = colour.darkened(0.55)
	var border := Color(1.0, 0.85, 0.3) if available else (Color.WHITE if is_current else Color(0, 0, 0, 0.6))
	var style := _room_style(colour, border, 2 if available or is_current else 1)
	for state in ["normal", "disabled", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("hover", _room_style(colour.lightened(0.25), border, 2))
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.8 if room.visited else 0.4))

	button.disabled = not available
	button.pressed.connect(_on_room_pressed.bind(room))
	return button


## Centre of a room on screen. Layer 0 at the bottom, last layer at the top.
func get_room_position(room: MapNode) -> Vector2:
	var layer: Array = RunState.map[room.layer]
	var layer_count := RunState.map.size()
	var x := MAP_RECT.position.x + MAP_RECT.size.x * (room.index + 1) / float(layer.size() + 1)
	var y := MAP_RECT.end.y - MAP_RECT.size.y * (room.layer + 0.5) / float(layer_count)
	return Vector2(x, y) + room.offset


func _draw_links() -> void:
	for layer_index in RunState.map.size() - 1:
		for room: MapNode in RunState.map[layer_index]:
			for next_index in room.next:
				var next: MapNode = RunState.map[layer_index + 1][next_index]
				var colour := Color(1, 1, 1, 0.15)
				if room.visited and next.visited:
					colour = Color(1.0, 0.85, 0.3, 0.9)  # the path you took
				elif room == RunState.current_node:
					colour = Color(1, 1, 1, 0.6)  # where you can go
				_canvas.draw_line(get_room_position(room), get_room_position(next), colour, 2.0)


func _on_room_pressed(room: MapNode) -> void:
	if not RunState.is_available(room) or SceneTransition.is_busy() or _event_popup != null:
		return
	RunState.enter_node(room)
	if room.type == MapNode.RoomType.EVENT:
		_open_event()
	else:
		SceneTransition.change_scene(RunState.GAME_SCENE)


# --- Events (no fight; something happens and you go back to the map) -------

func _open_event() -> void:
	var player := RunState.player
	var title: String
	var text: String
	match randi() % 3:
		0:
			title = "Healing Spring"
			text = "You drink from a clear spring.\nHealth and mana fully restored."
			player.heal(player.max_health)
			player.restore_mana(player.max_mana)
		1:
			var items := StarterItems.create_test_items()
			var item: Item = items[randi() % items.size()]
			title = "Abandoned Cache"
			if player.inventory.add_item(item):
				text = "You find: %s" % item.item_name
			else:
				text = "You find %s, but your inventory is full." % item.item_name
		2:
			title = "Ancient Shrine"
			text = "The shrine empowers you.\n+10% damage for the rest of the run."
			player.damage_multiplier *= 1.1

	_event_popup = Control.new()
	add_child(_event_popup)
	var box := MenuHelpers.build_centered_menu(_event_popup, title)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	MenuHelpers.add_button(box, "Continue", _close_event)


func _close_event() -> void:
	_event_popup.queue_free()
	_event_popup = null
	_build_rooms()


# --- Side panel -----------------------------------------------------------

func _build_info_panel() -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -160
	panel.offset_right = -8
	panel.offset_top = 8

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)

	_floor_label = Label.new()
	_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_floor_label)

	for type in [MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE, MapNode.RoomType.EVENT, MapNode.RoomType.BOSS]:
		var row := HBoxContainer.new()
		var swatch := Label.new()
		swatch.text = " %s " % ROOM_LETTERS[type]
		var style := StyleBoxFlat.new()
		style.bg_color = ROOM_COLOURS[type]
		swatch.add_theme_stylebox_override("normal", style)
		row.add_child(swatch)
		var name_label := Label.new()
		name_label.text = ROOM_NAMES[type]
		row.add_child(name_label)
		box.add_child(row)

	var hint := Label.new()
	hint.text = "Click a highlighted\nroom to enter it.\n\nI / O / C: inventory,\ngems, character"
	hint.modulate = Color(1, 1, 1, 0.55)
	box.add_child(hint)


static func _room_style(colour: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)  # round
	return style
