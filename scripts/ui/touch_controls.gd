extends CanvasLayer
class_name TouchControls
## On-screen controls for phones and tablets (Options: "Touch controls",
## Auto = on when the device has a touch screen). Runs as the "Touch"
## autoload, so it works in rooms and in the hub.
##
##   left thumb    a floating joystick: touch anywhere on the left side and
##                 drag (it sends move_left/right/up/down, with strength)
##   right thumb   Dash (big), Sprint (hold), Take (items nearby) and Use
##                 (something to use nearby); tapping a potion drinks it
##   top right     Bag, Gems, Hero, Map and Pause (II, or X to close a panel)
##   Back button   Android's back button / gesture = Esc: closes the open
##                 panel, else opens the pause menu (and closes it again);
##                 on the main menu it quits.
##
## Every button sends the same input action as its key, so the game handles
## a tap exactly like the key. Touches are read by finger, so you can move
## and dash at the same time; the mouse clicks Android makes from touches are
## swallowed on the controls so they don't also click what's underneath.

const JOYSTICK_RADIUS := 34.0
const KNOB_RADIUS := 14.0
## The left part of the screen (share of its width) that starts the joystick.
const STICK_ZONE := 0.45
## Below the stats in the top-left corner.
const STICK_ZONE_TOP := 66.0
## Joystick movement under this share of the radius counts as standing still.
const DEAD_ZONE := 0.18
const POLL_TIME := 0.2
## GameUI.Mode values (GameUI isn't typed here: this autoload loads before
## the ones GameUI uses).
const MODE_NONE := 0
const MODE_INVENTORY := 1
const MODE_SKILLS := 2
const MODE_CHARACTER := 3
const MODE_MAP := 4
const MODE_SHOP := 5
const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const MOUSE_FINGER := 99  # a real mouse acts as a finger when forced on (PC testing)

const FILL := Color(0.08, 0.06, 0.1, 0.45)
const FILL_PRESSED := Color(0.9, 0.85, 0.7, 0.45)
const EDGE := Color(1.0, 0.95, 0.85, 0.55)
const TEXT := Color(1.0, 0.97, 0.9, 0.95)
const ACTIVE_EDGE := Color(1.0, 0.8, 0.35, 0.95)

## Buttons: id -> {rect | centre + radius, label, action, hold, visible}.
var _buttons := {}
var _finger_button := {}  # finger index -> button id
var _stick_finger := -1
var _stick_base := Vector2.ZERO
var _stick_vector := Vector2.ZERO
var _show_play := false
var _show_menu := false
var _can_take := false
var _can_use := false
var _poll := 0.0
var _canvas: Control
var _font: Font


static func is_active() -> bool:
	match GameSettings.touch_controls:
		1:
			return true
		2:
			return false
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()


## "E: Challenge" -> "Use: Challenge" while the touch controls are on.
static func prompt(text: String) -> String:
	if is_active() and text.begins_with("E:"):
		return "Use:" + text.substr(2)
	return text


func _ready() -> void:
	layer = 60  # over the game's HUD and panels, under fades
	process_mode = Node.PROCESS_MODE_ALWAYS  # the menu bar works while paused
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)
	_font = ThemeDB.fallback_font
	var theme = load("res://resources/themes/theme.tres")
	if theme is Theme and theme.default_font != null:
		_font = theme.default_font


# --- What shows when ------------------------------------------------------------

func _process(delta: float) -> void:
	var active := is_active()
	var tree := get_tree()
	var game_ui: Node = tree.get_first_node_in_group("game_ui")
	var player := _player()
	var fade := get_node_or_null("/root/SceneTransition")
	var busy: bool = fade != null and fade.is_busy()
	var ui_free: bool = game_ui == null or (game_ui.pause_menu == null and game_ui.end_screen == null \
		and game_ui.ascendancy_choice == null)
	var show_menu: bool = active and game_ui != null and ui_free and not busy
	var show_play: bool = active and player != null and not tree.paused and ui_free and not busy \
		and (game_ui == null or game_ui.mode == MODE_NONE)
	if show_play != _show_play and not show_play:
		_release_all()
	_show_play = show_play
	_show_menu = show_menu
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_TIME
		_can_take = show_play and game_ui != null and not game_ui.pickup_list.get_nearby().is_empty()
		_can_use = show_play and _interact_available()
	_layout(game_ui)
	_canvas.queue_redraw()


func _player() -> BaseCharacter:
	var scene := get_tree().current_scene
	for node in get_tree().get_nodes_in_group("player"):
		var character := node as BaseCharacter
		if character != null and character.is_player_controlled and character.health > 0.0 \
				and scene != null and scene.is_ancestor_of(character):
			return character
	return null


## Something nearby answers to "interact" (hub NPCs, challenge statues).
func _interact_available() -> bool:
	for node in get_tree().get_nodes_in_group("interactable"):
		if node.has_method("can_interact") and node.can_interact():
			return true
	return false


## The screen's safe margins (notches, rounded corners), in game pixels.
func _safe_margins(size: Vector2) -> Dictionary:
	var margins := {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
	if not OS.has_feature("mobile"):
		return margins
	var window := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if window.x <= 0.0 or safe.size.x <= 0.0:
		return margins
	var scale := size / window
	margins.left = safe.position.x * scale.x
	margins.top = safe.position.y * scale.y
	margins.right = (window.x - safe.end.x) * scale.x
	margins.bottom = (window.y - safe.end.y) * scale.y
	return margins


func _layout(game_ui: Node) -> void:
	var size := get_viewport().get_visible_rect().size
	var m := _safe_margins(size)
	var right: float = size.x - m.right
	var bottom: float = size.y - m.bottom
	var top: float = m.top
	_buttons.clear()
	if _show_play:
		# Around the mana orb (bottom right), in reach of the right thumb.
		_add_round("dash", Vector2(right - 112.0, bottom - 64.0), 25.0, "Dash", "dash", true)
		_add_round("sprint", Vector2(right - 160.0, bottom - 104.0), 16.0, "Run", "sprint", true)
		if _can_take:
			_add_round("take", Vector2(right - 58.0, bottom - 124.0), 16.0, "Take", "pick_up", false)
		if _can_use:
			_add_round("use", Vector2(right - 112.0, bottom - 128.0), 16.0, "Use", "interact", false)
		if game_ui != null:
			# The potion flasks next to the life orb drink when tapped.
			for pair in [[game_ui.orb_hud.life_potion, "life_potion"], [game_ui.orb_hud.mana_potion, "mana_potion"]]:
				var flask: Control = pair[0]
				if flask != null and flask.is_visible_in_tree():
					_buttons["potion_" + pair[1]] = {"rect": flask.get_global_rect().grow(4.0), "action": pair[1],
						"label": "", "hold": false, "hidden": true}
	if _show_menu:
		# Top right, a row of small buttons.
		var entries := [["bag", "Bag", "open_inventory", MODE_INVENTORY],
			["gems", "Gems", "open_skills", MODE_SKILLS],
			["hero", "Hero", "open_character", MODE_CHARACTER]]
		if game_ui.map_enabled:
			entries.append(["map", "Map", "open_map", MODE_MAP])
		var panel_open: bool = game_ui.mode != MODE_NONE
		entries.append(["pause", "X" if panel_open else "II", "pause", -1])
		if game_ui.mode == MODE_SHOP:
			entries = [entries[-1]]  # in the shop only "leave" works
		var width := 38.0
		var x: float = right - 4.0 - entries.size() * (width + 3.0) + 3.0
		for entry in entries:
			_buttons[entry[0]] = {"rect": Rect2(x, top + 3.0, width, 22.0), "label": entry[1],
				"action": entry[2], "hold": false, "on": game_ui.mode == entry[3]}
			x += width + 3.0


func _add_round(id: String, centre: Vector2, radius: float, label: String, action: String, hold: bool) -> void:
	_buttons[id] = {"centre": centre, "radius": radius, "label": label, "action": action, "hold": hold}


func _hit(position: Vector2) -> String:
	for id in _buttons:
		var b: Dictionary = _buttons[id]
		if b.has("rect"):
			if (b["rect"] as Rect2).has_point(position):
				return id
		elif position.distance_to(b["centre"]) <= b["radius"] + 6.0:  # a little slack for thumbs
			return id
	return ""


# --- Touches ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not (_show_play or _show_menu):
		return
	# Clicks Android makes from touches: swallowed on the controls.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if _hit(event.position) != "" or event.position.distance_to(_stick_base) < JOYSTICK_RADIUS and _stick_finger != -1:
			get_viewport().set_input_as_handled()
		return
	# A real mouse drives the controls too while they're forced on (testing on a PC).
	if GameSettings.touch_controls == 1 and not OS.has_feature("mobile") and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if _touch(MOUSE_FINGER, event.position, event.pressed):
				get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion and _stick_finger == MOUSE_FINGER:
			_drag(event.position)
			return
	if event is InputEventScreenTouch:
		if _touch(event.index, event.position, event.pressed):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _stick_finger:
		_drag(event.position)
		get_viewport().set_input_as_handled()


## A finger went down or up. Returns whether the controls took it.
func _touch(finger: int, position: Vector2, pressed: bool) -> bool:
	if pressed:
		var id := _hit(position)
		if id != "":
			var b: Dictionary = _buttons[id]
			_finger_button[finger] = [id, b["action"], b["hold"]]
			_send(b["action"], true)
			if not b["hold"]:
				_send(b["action"], false)  # a tap: pressed and let go at once
			return true
		var size := get_viewport().get_visible_rect().size
		if _show_play and _stick_finger == -1 and position.x < size.x * STICK_ZONE and position.y > STICK_ZONE_TOP:
			_stick_finger = finger
			_stick_base = position
			_stick_vector = Vector2.ZERO
			return true
		return false
	if _finger_button.has(finger):
		var held: Array = _finger_button[finger]
		_finger_button.erase(finger)
		if held[2]:
			_send(held[1], false)
		return true
	if finger == _stick_finger:
		_stick_finger = -1
		_set_move(Vector2.ZERO)
		return true
	return false


func _drag(position: Vector2) -> void:
	var offset := position - _stick_base
	# Past the rim the base follows the thumb, so you never "lose" the stick.
	if offset.length() > JOYSTICK_RADIUS:
		_stick_base = position - offset.limit_length(JOYSTICK_RADIUS)
		offset = position - _stick_base
	_set_move(offset / JOYSTICK_RADIUS)


func _set_move(vector: Vector2) -> void:
	_stick_vector = vector
	if vector.length() < DEAD_ZONE:
		vector = Vector2.ZERO
	for pair in [["move_right", vector.x], ["move_left", -vector.x], ["move_down", vector.y], ["move_up", -vector.y]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], clampf(pair[1], 0.0, 1.0))
		else:
			Input.action_release(pair[0])


func _send(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)


func _release_all() -> void:
	for finger in _finger_button:
		var held: Array = _finger_button[finger]
		if held[2]:
			_send(held[1], false)
	_finger_button.clear()
	if _stick_finger != -1:
		_stick_finger = -1
		_set_move(Vector2.ZERO)


# --- Android back button -----------------------------------------------------------

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == MAIN_MENU_SCENE:
		get_tree().quit()  # back on the first screen leaves the game
		return
	# Same as Esc: closes the open panel, else opens / closes the pause menu.
	_send("pause", true)
	_send("pause", false)


# --- Drawing ---------------------------------------------------------------------

func _draw_controls() -> void:
	if _show_play:
		var size := get_viewport().get_visible_rect().size
		var base := _stick_base if _stick_finger != -1 else Vector2(118.0, size.y - 118.0)
		var faint := 1.0 if _stick_finger != -1 else 0.5  # a hint of where to put your thumb
		_canvas.draw_circle(base, JOYSTICK_RADIUS, Color(FILL, FILL.a * faint))
		_canvas.draw_arc(base, JOYSTICK_RADIUS, 0.0, TAU, 40, Color(EDGE, EDGE.a * faint), 1.5)
		var knob := base + _stick_vector.limit_length(1.0) * JOYSTICK_RADIUS
		_canvas.draw_circle(knob, KNOB_RADIUS, Color(EDGE, 0.5 * faint))
		_canvas.draw_arc(knob, KNOB_RADIUS, 0.0, TAU, 24, Color(EDGE, EDGE.a * faint), 1.0)
	var held := {}
	for finger in _finger_button:
		held[_finger_button[finger][0]] = true
	for id in _buttons:
		var b: Dictionary = _buttons[id]
		if b.get("hidden", false):
			continue
		var fill := FILL_PRESSED if held.has(id) else FILL
		var edge := ACTIVE_EDGE if b.get("on", false) else EDGE
		var centre: Vector2
		if b.has("rect"):
			var rect: Rect2 = b["rect"]
			_canvas.draw_rect(rect, fill)
			_canvas.draw_rect(rect, edge, false, 1.0)
			centre = rect.get_center()
		else:
			centre = b["centre"]
			_canvas.draw_circle(centre, b["radius"], fill)
			_canvas.draw_arc(centre, b["radius"], 0.0, TAU, 32, edge, 1.5)
		var font_size := 12 if id == "dash" else 10
		var text: String = b["label"]
		var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := centre + Vector2(-width / 2.0, font_size * 0.35)
		_canvas.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.8))
		_canvas.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, TEXT)
