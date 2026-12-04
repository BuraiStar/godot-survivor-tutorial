extends MarginContainer
class_name Hud
## Name, level, stamina bar, dash cooldown and relics, top-left of the screen.
## (Health, energy shield and mana are orbs, see OrbHud; the exp bar runs
## along the bottom, see GameUI.)

const BAR_SIZE := Vector2(110, 6)

var character: BaseCharacter
var _stamina_bar: ProgressBar
## Fills back up while the dash is on cooldown.
var _dash_bar: ProgressBar
var _level_label: Label
var _gold_label: Label
var _points_label: Label
var _relic_row: HBoxContainer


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
	_stamina_bar = _make_bar(Color(0.45, 0.8, 0.3), box)
	_dash_bar = _make_bar(Color(0.9, 0.9, 0.9), box)
	_dash_bar.custom_minimum_size = Vector2(40, 3)
	_dash_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gold_label = Label.new()
	_gold_label.modulate = Color(1.0, 0.82, 0.3)
	box.add_child(_gold_label)
	_points_label = Label.new()
	_points_label.modulate = Color(0.6, 1.0, 0.6)
	box.add_child(_points_label)
	_relic_row = HBoxContainer.new()
	_relic_row.add_theme_constant_override("separation", 2)
	_relic_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_relic_row)
	character.gear_changed.connect(_update_relics)
	_update_relics()


## One icon per relic you own.
func _update_relics() -> void:
	if _relic_row.get_child_count() == character.relics.size():
		return
	for child in _relic_row.get_children():
		_relic_row.remove_child(child)
		child.queue_free()
	for relic in character.relics:
		var icon := RelicIcon.new()
		icon.relic = relic
		_relic_row.add_child(icon)


func _process(_delta: float) -> void:
	if not is_instance_valid(character):
		return
	_set_bar(_stamina_bar, character.stamina, character.max_stamina)
	# Stamina bar dims while exhausted (out of stamina, Shift still held).
	_stamina_bar.modulate.a = 0.5 if character.exhausted else 1.0
	_set_bar(_dash_bar, character.dash_cooldown - character.dash_cooldown_left, character.dash_cooldown)
	_level_label.text = "%s  Lv %d" % [character.character_name, character.level]
	_gold_label.text = "Gold: %d" % character.gold
	_points_label.visible = character.attribute_points > 0
	_points_label.text = "%d attribute points (C)" % character.attribute_points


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
