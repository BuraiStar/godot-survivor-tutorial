extends MarginContainer
class_name Hud
## Health / energy shield / mana bars and level, top-left of the screen.

const BAR_SIZE := Vector2(110, 6)

var character: BaseCharacter
var _health_bar: ProgressBar
var _energy_shield_bar: ProgressBar
var _mana_bar: ProgressBar
var _exp_bar: ProgressBar
var _level_label: Label


func setup(character_: BaseCharacter) -> void:
	character = character_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top"]:
		add_theme_constant_override("margin_" + side, 6)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	_level_label = Label.new()
	box.add_child(_level_label)
	_health_bar = _make_bar(Color(0.8, 0.2, 0.2), box)
	_energy_shield_bar = _make_bar(Color(0.55, 0.75, 0.95), box)
	_mana_bar = _make_bar(Color(0.25, 0.4, 0.9), box)
	_exp_bar = _make_bar(Color(0.85, 0.75, 0.3), box)
	_exp_bar.custom_minimum_size.y = 3


func _process(_delta: float) -> void:
	if not is_instance_valid(character):
		return
	_set_bar(_health_bar, character.health, character.max_health)
	_set_bar(_energy_shield_bar, character.energy_shield, character.max_energy_shield)
	_energy_shield_bar.visible = character.max_energy_shield > 0.0
	_set_bar(_mana_bar, character.mana, character.max_mana)
	_set_bar(_exp_bar, character.exp, character.max_exp)
	_level_label.text = "%s  Lv %d" % [character.character_name, character.level]


static func _set_bar(bar: ProgressBar, value: float, max_value: float) -> void:
	bar.max_value = maxf(max_value, 0.001)
	bar.value = value


static func _make_bar(color: Color, parent: Control) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = BAR_SIZE
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar
