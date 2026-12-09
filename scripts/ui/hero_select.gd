extends Control
## Pick one of the 3 heroes and a difficulty, then press Play.
## Esc goes back to the main menu.

const CARD_SIZE := Vector2(180, 250)
## The 64x52 portrait canvas (HeroSprites.get_portrait) at 4 screen px per
## art px (the game is drawn 3x).
const PORTRAIT_SIZE := Vector2(64, 52) * 4.0 / 3.0

var _selected := -1
var _play_button: Button
var _code_button: Button
var _code_popup: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.1, 0.08, 0.11)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := Label.new()
	title.text = "Choose your hero"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 10)
	column.add_child(cards)
	var group := ButtonGroup.new()
	for i in RunState.heroes.size():
		cards.add_child(_make_card(i, group))

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 4)
	column.add_child(bottom)
	_add_difficulty_buttons(bottom)
	_code_button = Button.new()
	_code_button.custom_minimum_size = Vector2(70, 26)
	_code_button.focus_mode = Control.FOCUS_NONE
	_code_button.pressed.connect(_open_code_menu)
	bottom.add_child(_code_button)
	_update_code_button()
	var gap := Control.new()
	gap.custom_minimum_size.x = 16
	bottom.add_child(gap)
	_play_button = Button.new()
	_play_button.text = "Play"
	_play_button.custom_minimum_size = Vector2(192, 26)
	_play_button.disabled = true  # until a hero is picked
	_play_button.pressed.connect(_on_play_pressed)
	bottom.add_child(_play_button)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _code_popup != null:
		_close_code_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		SceneTransition.change_scene(RunState.MAIN_MENU_SCENE)
		get_viewport().set_input_as_handled()


func _on_play_pressed() -> void:
	RunState.start_run(_selected, RunState.difficulty)
	SceneTransition.change_scene(RunState.MAP_SCENE)


func _on_card_toggled(on: bool, index: int) -> void:
	if on:
		_selected = index
		_play_button.disabled = false


# --- Codes ---------------------------------------------------------------------

## Popup with a text box for a code (see MapGenerator.CODES).
func _open_code_menu() -> void:
	_code_popup = Control.new()
	add_child(_code_popup)
	var box := MenuHelpers.build_centered_menu(_code_popup, "Enter a code")
	var input := LineEdit.new()
	input.placeholder_text = "e.g. shops   or   banana   or   elites 1234"
	input.custom_minimum_size = Vector2(220, 0)
	input.text = RunState.map_code
	box.add_child(input)
	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.modulate = Color(1, 1, 1, 0.7)
	status.text = _describe_code(RunState.map_code) if RunState.map_code != "" else "No code active."
	box.add_child(status)
	var apply := func():
		if input.text.strip_edges() == "":
			return
		RunState.map_code = input.text.strip_edges()
		status.text = _describe_code(RunState.map_code)
		_update_code_button()
	input.text_submitted.connect(func(_text): apply.call())
	MenuHelpers.add_button(box, "Apply", apply)
	MenuHelpers.add_button(box, "Clear code", func():
		RunState.map_code = ""
		input.text = ""
		status.text = "No code active."
		_update_code_button())
	MenuHelpers.add_button(box, "Close", _close_code_menu)
	input.grab_focus()


func _close_code_menu() -> void:
	if _code_popup != null:
		_code_popup.queue_free()
		_code_popup = null


## Room words (Boss, Elites, Shops, Events) change floors 2-9; cheat words
## (MapGenerator.CHEAT_CODES, e.g. Mana) change the hero; any other text is a seed: the same seed gives the same map, shops and loot rolls.
static func _describe_code(code: String) -> String:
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


func _update_code_button() -> void:
	_code_button.text = "Code" if RunState.map_code == "" else "Code: " + RunState.map_code.capitalize()


## Normal / Hard / Hell toggles. The choice is remembered for the next run.
func _add_difficulty_buttons(parent: HBoxContainer) -> void:
	var group := ButtonGroup.new()
	for level in Difficulty.NAMES:
		var button := Button.new()
		button.text = Difficulty.NAMES[level]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(60, 26)
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = Difficulty.describe(level)
		var colour: Color = Difficulty.COLOURS[level]
		button.add_theme_color_override("font_color", colour.darkened(0.3))
		button.add_theme_color_override("font_pressed_color", colour)
		button.add_theme_color_override("font_hover_pressed_color", colour)
		button.add_theme_stylebox_override("normal", _card_style(Color(0.16, 0.14, 0.18), Color(0.3, 0.27, 0.32)))
		button.add_theme_stylebox_override("hover", _card_style(Color(0.22, 0.19, 0.24), colour.darkened(0.3)))
		button.add_theme_color_override("font_hover_color", colour)
		button.add_theme_stylebox_override("pressed", _card_style(Color(0.26, 0.21, 0.16), colour))
		button.add_theme_stylebox_override("hover_pressed", _card_style(Color(0.3, 0.24, 0.18), colour))
		button.button_pressed = level == RunState.difficulty
		button.toggled.connect(func(on: bool):
			if on:
				RunState.difficulty = level)
		parent.add_child(button)


## One hero card: portrait, name, stats and starting weapon. The whole card is a button.
func _make_card(index: int, group: ButtonGroup) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.button_group = group
	card.custom_minimum_size = CARD_SIZE
	card.toggled.connect(_on_card_toggled.bind(index))
	card.add_theme_stylebox_override("normal", _card_style(Color(0.16, 0.14, 0.18), Color(0.3, 0.27, 0.32)))
	card.add_theme_stylebox_override("hover", _card_style(Color(0.22, 0.19, 0.24), Color(0.5, 0.45, 0.5)))
	card.add_theme_stylebox_override("pressed", _card_style(Color(0.26, 0.21, 0.16), Color(1.0, 0.7, 0.2)))
	card.add_theme_stylebox_override("hover_pressed", _card_style(Color(0.3, 0.24, 0.18), Color(1.0, 0.7, 0.2)))
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Make a temporary hero just to read its stats.
	var hero: BaseCharacter = RunState.heroes[index].new()
	hero.initialize()

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)

	var portrait := TextureRect.new()
	portrait.texture = HeroSprites.get_portrait(hero.character_name)
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(portrait)

	_add_line(box, hero.character_name, Color.WHITE, true)
	_add_line(box, "HP %d / %d" % [hero.health, hero.max_health], Color(1.0, 0.5, 0.5))
	_add_line(box, "Mana %d / %d" % [hero.mana, hero.max_mana], Color(0.55, 0.65, 1.0))
	_add_line(box, "Energy shield %d" % hero.max_energy_shield, Color(0.7, 0.85, 1.0))
	_add_line(box, "Mana regen %.1f/s" % hero.mana_regen)
	_add_line(box, "Str %d   Dex %d   Int %d" % [hero.strength, hero.dexterity, hero.intelligence])
	_add_line(box, "Move speed %d" % hero.move_speed)

	var weapon: Weapon = null
	for child in hero.get_children():
		if child is Weapon:
			weapon = child
	if weapon != null:
		var spacer := Control.new()
		spacer.custom_minimum_size.y = 6
		box.add_child(spacer)
		_add_line(box, "Starting weapon", Color(1, 1, 1, 0.5))
		_add_line(box, weapon.weapon_name, Color(1.0, 0.8, 0.4))
		var damage := weapon.get_damage_range()
		_add_line(box, "%s, %d-%d dmg" % [Weapon.AttackType.keys()[weapon.attack_type].capitalize(), damage.x, damage.y])
	hero.free()
	return card


func _add_line(box: VBoxContainer, text: String, colour: Color = Color(0.85, 0.85, 0.85), big: bool = false) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate = colour
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if big:
		label.add_theme_font_size_override("font_size", 16)
	box.add_child(label)


static func _card_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	return style
