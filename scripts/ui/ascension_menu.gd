extends Control
class_name AscensionMenu
## The Ascension tree screen (from the main menu or the end-of-run screen).
## Click a node next to one you own to buy it with ascension coins.
## Hover a node to see what it gives. Esc or Back closes it.

const COLUMN_GAP := 58.0
const ROW_GAP := 34.0
const TOP_MARGIN := 18.0

var _coins_label: Label
var _info_label: Label
var _canvas: Control
var _node_buttons := {}  # id -> AscensionNodeButton
var _hero_buttons := {}  # class -> its tab button
var _start_hero := ""


static func create(hero_name: String = "") -> AscensionMenu:
	var menu := AscensionMenu.new()
	menu._start_hero = hero_name
	return menu


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Ascension.load_from_disk()
	if _start_hero != "":
		Ascension.select(_start_hero)
	var background := ColorRect.new()
	background.color = Color(0.07, 0.06, 0.08)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	var title := Label.new()
	title.text = "Ascension Tree"
	top.add_child(title)
	_coins_label = Label.new()
	_coins_label.modulate = Color(1.0, 0.85, 0.45)
	_coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_coins_label)
	# One tree per class: tabs to switch.
	for hero_name in Ascension.HEROES:
		var tab := Button.new()
		tab.text = hero_name
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(_show_hero.bind(hero_name))
		top.add_child(tab)
		_hero_buttons[hero_name] = tab
	var refund := Button.new()
	refund.text = "Refund all"
	refund.focus_mode = Control.FOCUS_NONE
	refund.pressed.connect(func():
		Ascension.refund_all()
		_refresh())
	top.add_child(refund)
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(queue_free)
	top.add_child(back)

	_info_label = Label.new()
	_info_label.custom_minimum_size.y = 30
	_info_label.modulate = Color(1, 1, 1, 0.8)
	_info_label.text = "Earn coins at the end of every run. Hover a node to see it, click to buy."
	box.add_child(_info_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_canvas = Control.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size.y = TOP_MARGIN * 2 + ROW_GAP * Ascension.MAX_DEPTH
	_canvas.draw.connect(_draw_lines)
	_canvas.resized.connect(_place_nodes)
	scroll.add_child(_canvas)

	_show_hero(Ascension.hero)


## Shows a class's tree.
func _show_hero(hero_name: String) -> void:
	Ascension.select(hero_name)
	for other in _hero_buttons:
		_hero_buttons[other].set_pressed_no_signal(other == hero_name)
	for button in _node_buttons.values():
		_canvas.remove_child(button)
		button.queue_free()
	_node_buttons.clear()
	for id in Ascension.get_nodes():
		var button := AscensionNodeButton.new()
		button.node_id = id
		button.hovered.connect(_show_info)
		button.clicked.connect(_buy)
		_canvas.add_child(button)
		_node_buttons[id] = button
	_place_nodes()
	_refresh()


func get_node_position(id: String) -> Vector2:
	var node: Dictionary = Ascension.get_nodes()[id]
	return Vector2(_canvas.size.x / 2.0 + node["column"] * COLUMN_GAP, TOP_MARGIN + node["depth"] * ROW_GAP)


func _place_nodes() -> void:
	if _canvas.size.x <= 0.0:
		return
	for id in _node_buttons:
		var button: AscensionNodeButton = _node_buttons[id]
		button.position = get_node_position(id) - button.size / 2.0
	_canvas.queue_redraw()


func _draw_lines() -> void:
	var nodes := Ascension.get_nodes()
	for id in nodes:
		var parent: String = nodes[id]["parent"]
		if parent == "":
			continue
		var from := get_node_position(parent)
		var to := get_node_position(id)
		var colour := Color(1.0, 0.85, 0.45, 0.9) if Ascension.is_owned(id) else Color(1, 1, 1, 0.15)
		# Straight down, or a dog-leg when the column changes.
		if is_equal_approx(from.x, to.x):
			_canvas.draw_line(from, to, colour, 2.0)
		else:
			var corner := Vector2(to.x, from.y)
			_canvas.draw_line(from, corner, colour, 2.0)
			_canvas.draw_line(corner, to, colour, 2.0)


func _show_info(id: String) -> void:
	var status := "Owned" if Ascension.is_owned(id) else "Cost: %d coins" % Ascension.get_cost(id)
	if not Ascension.is_owned(id) and not Ascension.is_available(id):
		status += "  (buy the node before it first)"
	_info_label.text = Ascension.describe(id).replace("\n", ", ") + "\n" + status


func _buy(id: String) -> void:
	if Ascension.buy(id):
		_info_label.text = "Bought %s" % Ascension.get_nodes()[id]["name"]
	_refresh()
	_show_info(id)


func _refresh() -> void:
	_coins_label.text = "%s coins: %d" % [Ascension.hero, Ascension.coins]
	for button in _node_buttons.values():
		button.queue_redraw()
	_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		queue_free()
		get_viewport().set_input_as_handled()
