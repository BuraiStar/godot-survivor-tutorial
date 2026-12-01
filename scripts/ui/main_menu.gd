extends Control
## Title screen: Play, Powerup, Options, Exit.
## The buttons are stacked in a column 30% of the screen wide.

const GAME_TITLE := "Exile Onslaught"
const GAME_SCENE := "res://scenes/game.tscn"
## Share of the screen width used by the button column.
const COLUMN_WIDTH := 0.3


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var background := ColorRect.new()
	background.color = Color(0.1, 0.08, 0.11)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Column from 35% to 65% of the screen width, centred vertically.
	var column := VBoxContainer.new()
	column.anchor_left = 0.5 - COLUMN_WIDTH / 2.0
	column.anchor_right = 0.5 + COLUMN_WIDTH / 2.0
	column.anchor_top = 0.0
	column.anchor_bottom = 1.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	var title := Label.new()
	title.text = GAME_TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	column.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	column.add_child(spacer)

	_add_button(column, "Play", func(): get_tree().change_scene_to_file(GAME_SCENE))
	_add_button(column, "Powerup", func(): add_child(PowerupMenu.new()))
	_add_button(column, "Options", func(): add_child(OptionsMenu.new()))
	_add_button(column, "Exit", func(): get_tree().quit())


func _add_button(column: VBoxContainer, text: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 26
	button.size_flags_horizontal = Control.SIZE_FILL  # full column width
	button.pressed.connect(on_pressed)
	column.add_child(button)
