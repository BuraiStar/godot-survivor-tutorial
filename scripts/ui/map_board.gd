extends Control
class_name MapBoard
## The floor map: rooms from START (bottom) to BOSS (top), with a legend on
## the right and, while you hover a room, what's in it on the left.
## Used by the map screen (interactive: click a room to enter it) and by the
## in-room map overlay (M key; look only).

signal room_pressed(room: MapNode)

const ROOM_SIZE := Vector2(20, 20)
## Area of the screen the rooms are drawn in (viewport is 640x360).
const MAP_RECT := Rect2(140, 14, 330, 332)
const ICON_SIZE := Vector2(14, 14)

const ROOM_LETTERS := {
	MapNode.RoomType.START: "S",
	MapNode.RoomType.MONSTER: "M",
	MapNode.RoomType.ELITE: "E",
	MapNode.RoomType.EVENT: "?",
	MapNode.RoomType.BOSS: "B",
	MapNode.RoomType.SHOP: "$",
}
const ROOM_NAMES := {
	MapNode.RoomType.START: "Start",
	MapNode.RoomType.MONSTER: "Monsters",
	MapNode.RoomType.ELITE: "Elite",
	MapNode.RoomType.EVENT: "Event",
	MapNode.RoomType.BOSS: "Boss",
	MapNode.RoomType.SHOP: "Shop",
}
## Same colours as the portals (see Portal): green event, blue monsters,
## red elite, black boss, gold shop.
const ROOM_COLOURS := {
	MapNode.RoomType.START: Color(0.6, 0.6, 0.6),
	MapNode.RoomType.MONSTER: Color(0.25, 0.45, 0.85),
	MapNode.RoomType.ELITE: Color(0.85, 0.22, 0.2),
	MapNode.RoomType.EVENT: Color(0.25, 0.7, 0.35),
	MapNode.RoomType.BOSS: Color(0.12, 0.06, 0.14),
	MapNode.RoomType.SHOP: Color(0.8, 0.62, 0.12),
}

## False = rooms can't be clicked (the in-room overlay).
var interactive := true
## Shown under the legend, e.g. "Click a highlighted room to enter it."
var hint_text := ""
var background_colour := Color(0.12, 0.1, 0.12)

var _canvas: Control
var _floor_label: Label
var _info_panel: PanelContainer
var _info_box: VBoxContainer
var _hovered: MapNode

## Enemy script -> [name, texture], so we only make each enemy once.
static var _enemy_info_cache := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = background_colour
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_links)

	_build_legend()
	_build_info_panel()
	refresh()


## Rebuilds the rooms (call after the current room changes).
func refresh() -> void:
	# remove + queue_free (not free): this can run from a button's own signal.
	for child in _canvas.get_children():
		_canvas.remove_child(child)
		child.queue_free()
	for layer in RunState.map:
		for room: MapNode in layer:
			_canvas.add_child(_make_room_button(room))
	_floor_label.text = "Floor %d / %d" % [RunState.get_floor(), MapGenerator.LAYER_COUNT]
	_canvas.queue_redraw()
	_show_room_info(null)


func _make_room_button(room: MapNode) -> Button:
	var button := Button.new()
	button.text = ROOM_LETTERS[room.type]
	button.size = ROOM_SIZE
	button.position = get_room_position(room) - ROOM_SIZE / 2.0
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

	# The shop you're standing in can be clicked to go back in.
	var can_reenter := is_current and room.type == MapNode.RoomType.SHOP
	button.disabled = not (interactive and (available or can_reenter))
	button.set_meta("room", room)
	button.pressed.connect(func(): room_pressed.emit(room))
	# Disabled buttons still get hover, so every room can be inspected.
	button.mouse_entered.connect(_show_room_info.bind(room))
	button.mouse_exited.connect(func():
		if _hovered == room:
			_show_room_info(null))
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


# --- Room info (left, while hovering) ---------------------------------------

func _build_info_panel() -> void:
	_info_panel = PanelContainer.new()
	_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info_panel)
	_info_panel.position = Vector2(8, 46)  # below the HUD bars
	_info_panel.custom_minimum_size = Vector2(MAP_RECT.position.x - 16, 0)
	var margin := _margin(_info_panel)
	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override("separation", 1)
	margin.add_child(_info_box)


func _show_room_info(room: MapNode) -> void:
	_hovered = room
	# remove + queue_free (not free): this can run from a button's own signal.
	for child in _info_box.get_children():
		_info_box.remove_child(child)
		child.queue_free()
	_info_panel.visible = room != null
	_info_panel.reset_size()
	if room == null:
		return

	var difficulty := RunState.difficulty
	_add_label(_info_box, "%s  (floor %d)" % [ROOM_NAMES[room.type], room.get_floor()], ROOM_COLOURS[room.type].lightened(0.4))
	if room.visited:
		var here := room == RunState.current_node
		var visited_text := "Visited" if not here else ("You are here\n(click to go back in)" if room.type == MapNode.RoomType.SHOP else "You are here")
		_add_label(_info_box, visited_text, Color(1, 1, 1, 0.5))
	var objective := room.get_objective_text()
	if objective != "":
		_add_label(_info_box, objective, Color(0.85, 0.85, 0.85))
	if not room.has_enemies():
		if room.type == MapNode.RoomType.START:
			_add_label(_info_box, "No enemies", Color(1, 1, 1, 0.5))
		return

	_add_label(_info_box, room.roster_name, Color(1.0, 0.8, 0.4))
	if room.layout != MapNode.Layout.OPEN:
		_add_label(_info_box, "Map: " + room.get_layout_name(), Color(0.75, 1.0, 0.75))
	if room.encounter != MapNode.EncounterType.NONE:
		_add_label(_info_box, "Event: " + MapNode.ENCOUNTER_NAMES[room.encounter], Color(0.85, 0.6, 1.0))
	if room.boss_script != null:
		_add_enemy_row(room.boss_script, "Boss: " + room.boss_name, Enemy.TYPE_STATS[Enemy.EnemyType.BOSS][3])
	var total := 0
	for entry in room.spawn_table:
		total += entry[1]
	for entry in room.spawn_table:
		var info := _get_enemy_info(entry[0])
		_add_enemy_row(entry[0], "%s  %d%%" % [info[0], roundi(100.0 * entry[1] / total)], Color.WHITE)

	_add_label(_info_box, "Magic %d%%   Rare %d%%" % [
		roundi(100 * room.get_magic_chance(difficulty)), roundi(100 * room.get_rare_chance(difficulty))], Color(0.6, 0.7, 1.0))
	var health := room.get_floor_health_multiplier() * Difficulty.get_stat(difficulty, "health")
	_add_label(_info_box, "Enemy health x%.2f" % health, Color(1.0, 0.5, 0.5))
	if Difficulty.get_stat(difficulty, "damage") != 1.0:
		_add_label(_info_box, "Enemy damage x%.2f" % Difficulty.get_stat(difficulty, "damage"), Color(1.0, 0.5, 0.5))


func _add_enemy_row(enemy_script: Script, text: String, tint: Color) -> void:
	var row := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = _get_enemy_info(enemy_script)[1]
	icon.modulate = tint
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	_add_label(row, text, Color.WHITE)
	_info_box.add_child(row)


## [name, texture] of an enemy type, read from a temporary instance.
static func _get_enemy_info(enemy_script: Script) -> Array:
	if not _enemy_info_cache.has(enemy_script):
		var enemy: Enemy = enemy_script.new()
		_enemy_info_cache[enemy_script] = [enemy.character_name, enemy.texture]
		enemy.free()
	return _enemy_info_cache[enemy_script]


# --- Legend (right) ----------------------------------------------------------

func _build_legend() -> void:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -160
	panel.offset_right = -8
	panel.offset_top = 8
	var box := VBoxContainer.new()
	_margin(panel).add_child(box)

	_floor_label = Label.new()
	_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_floor_label)
	var difficulty := RunState.difficulty
	var difficulty_label := _add_label(box, Difficulty.NAMES[difficulty] + " mode", Difficulty.COLOURS[difficulty])
	difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	for type in [MapNode.RoomType.MONSTER, MapNode.RoomType.ELITE, MapNode.RoomType.EVENT, MapNode.RoomType.SHOP, MapNode.RoomType.BOSS]:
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

	if hint_text != "":
		_add_label(box, hint_text, Color(1, 1, 1, 0.55))


# --- Helpers -----------------------------------------------------------------

static func _add_label(parent: Control, text: String, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = colour
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


static func _margin(panel: PanelContainer) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	panel.add_child(margin)
	return margin


static func _room_style(colour: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)  # round
	return style
