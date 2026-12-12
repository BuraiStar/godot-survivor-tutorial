extends Control
class_name AscendancyChoice
## "Choose your Ascendancy": shown at levels 10 and 30 with the two classes
## you can pick (see Ascendancy). The game waits until you choose.

signal chosen(id: String)

var character: BaseCharacter
var choices: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tier := character.ascendancy.ids.size() if character.ascendancy != null else 0
	var box := MenuHelpers.build_centered_menu(self, "Level %d: choose your Ascendancy" % Ascendancy.LEVELS[tier], 0.7)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for id in choices:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 285
		column.add_theme_constant_override("separation", 4)
		var title := Label.new()
		title.text = Ascendancy.get_display_name(id)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.modulate = Color(1.0, 0.85, 0.45)
		column.add_child(title)
		var portrait := TextureRect.new()
		portrait.texture = HeroSprites.get_portrait(id)
		portrait.custom_minimum_size = Vector2(32, 32)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		column.add_child(portrait)
		var info := Label.new()
		info.text = Ascendancy.DATA[id][3]
		info.add_theme_font_size_override("font_size", 10)
		info.add_theme_color_override("font_color", Color(0.1, 0.1, 0.14))
		info.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(info)
		var button := Button.new()
		button.text = "Become " + Ascendancy.get_display_name(id)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_choose.bind(id))
		column.add_child(button)
		row.add_child(column)


func _choose(id: String) -> void:
	Ascendancy.choose(character, id)
	chosen.emit(id)
	queue_free()
