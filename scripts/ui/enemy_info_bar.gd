extends PanelContainer
class_name EnemyInfoBar
## Top-centre box (under the objective) for the enemy under the mouse:
## name in its rarity colour, life bar, then its modifiers.

const WIDTH := 200.0

var enemy: Enemy

var _name_label: Label
var _type_label: Label
var _life_bar: ProgressBar
var _modifier_box: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.06, 0.75)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(4)
	add_theme_stylebox_override("panel", style)
	# Centred horizontally, just under the objective text.
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -WIDTH / 2.0
	offset_right = WIDTH / 2.0
	offset_top = 32
	offset_bottom = 32
	custom_minimum_size.x = WIDTH  # wrapped labels need a fixed width

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	add_child(box)
	_name_label = _make_label(box)
	_type_label = _make_label(box)
	_type_label.modulate = Color(1, 1, 1, 0.55)

	_life_bar = ProgressBar.new()
	_life_bar.custom_minimum_size = Vector2(0, 6)
	_life_bar.show_percentage = false
	_life_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.8, 0.2, 0.2)
	_life_bar.add_theme_stylebox_override("background", background)
	_life_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_life_bar)

	_modifier_box = VBoxContainer.new()
	_modifier_box.add_theme_constant_override("separation", 0)
	box.add_child(_modifier_box)
	hide()


## Shows enemy (or hides the box for null). Cheap to call every frame.
func show_enemy(new_enemy: Enemy) -> void:
	if not is_instance_valid(new_enemy) or new_enemy.health <= 0.0:
		new_enemy = null
	if new_enemy != enemy:
		enemy = new_enemy
		_rebuild()
	if enemy != null:
		_life_bar.max_value = maxf(enemy.max_health, 0.001)
		_life_bar.value = enemy.health


func _rebuild() -> void:
	visible = enemy != null
	# remove + queue_free (not free): this can run from a button's own signal.
	for child in _modifier_box.get_children():
		_modifier_box.remove_child(child)
		child.queue_free()
	if enemy == null:
		return
	_name_label.text = enemy.get_display_name()
	_name_label.modulate = enemy.get_rarity_colour()
	# Rare / unique / boss names don't say what the monster is, so add it.
	var type_name: String = Enemy.EnemyType.keys()[enemy.enemy_type].capitalize()
	_type_label.text = "%s %s" % [type_name, enemy.character_name]
	_type_label.visible = enemy.enemy_type >= Enemy.EnemyType.RARE
	for modifier in enemy.modifiers:
		var label := _make_label(_modifier_box)
		label.text = modifier.get_description()
		label.modulate = modifier.get_colour()
	var knockback := _make_label(_modifier_box)
	knockback.text = "Knockback chance: %d%%" % roundi(enemy.knockback_chance * 100.0)
	knockback.modulate = Color(1, 1, 1, 0.6)
	offset_bottom = offset_top  # shrink back to fit (it grows down to its contents)


func _make_label(parent: Control) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
