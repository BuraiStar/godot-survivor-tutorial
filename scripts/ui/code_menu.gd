extends Control
class_name CodeMenu
## Popup with a text box for a code (see MapGenerator.CODES). Used by the
## hub's code tablet. Apply / Clear change RunState.map_code and save it;
## Close (or Esc) emits `closed` and frees the popup.

signal closed

var _input: LineEdit
var _status: Label


func _ready() -> void:
	var box := MenuHelpers.build_centered_menu(self, "Enter a code")
	_input = LineEdit.new()
	_input.placeholder_text = "e.g. shops   or   banana   or   elites 1234"
	_input.custom_minimum_size = Vector2(220, 0)
	_input.text = RunState.map_code
	box.add_child(_input)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.modulate = Color(1, 1, 1, 0.7)
	box.add_child(_status)
	_show_status()
	_input.text_submitted.connect(func(_text: String): apply())
	MenuHelpers.add_button(box, "Apply", apply)
	MenuHelpers.add_button(box, "Clear code", clear)
	MenuHelpers.add_button(box, "Close", close)
	_input.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()


func apply() -> void:
	if _input.text.strip_edges() == "":
		return
	RunState.map_code = _input.text.strip_edges()
	RunState.save_profile()
	Sfx.play("code_accept", -3.0)
	_show_status()


func clear() -> void:
	RunState.map_code = ""
	RunState.save_profile()
	_input.text = ""
	_show_status()


func close() -> void:
	closed.emit()
	queue_free()


func _show_status() -> void:
	_status.text = describe(RunState.map_code) if RunState.map_code != "" else "No code active."


## Room words (Boss, Elites, Shops, Events) change floors 2-9; cheat words
## (MapGenerator.CHEAT_CODES, e.g. Mana) change the hero; any other text is
## a seed: the same seed gives the same map, shops and loot rolls.
static func describe(code: String) -> String:
	var lines := []
	var type: int = MapGenerator.code_room_type(code)
	if type != -1:
		lines.append("Floors 2-9 are all %s rooms." % MapNode.RoomType.keys()[type].capitalize())
	for cheat in MapGenerator.cheats_from_code(code):
		lines.append(MapGenerator.CHEAT_CODES[cheat] + ".")
	var seed_text := MapGenerator.seed_from_code(code)
	if seed_text != "":
		lines.append("Seed: %s\n(same seed = same map, shops, bosses)" % seed_text)
	return "Code active:\n" + "\n".join(lines)
