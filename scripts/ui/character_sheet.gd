extends UIPanel
class_name CharacterSheet
## Character sheet: the player's stats. Spend attribute points (3 per level)
## with the + buttons: Strength = more life, Dexterity = faster attacks and
## casts, Intelligence = more mana regeneration.

var _grid: GridContainer


func build() -> void:
	# Scrolls if the list gets taller than the screen.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_grid = make_grid(2, 0)
	_grid.add_theme_constant_override("h_separation", 16)
	scroll.add_child(_grid)


func refresh() -> void:
	# queue_free, not free: this can run from a + button's own click.
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var c := character
	_add_row("Class", c.character_name)
	_add_row("Level", "%d" % c.level)
	_add_row("Experience", "%d / %d" % [c.exp, c.max_exp])
	_add_row("Health", "%d / %d" % [c.health, c.max_health])
	_add_row("Energy shield", "%d / %d" % [c.energy_shield, c.max_energy_shield])
	_add_row("Mana", "%d / %d  (+%.1f/s)" % [c.mana, c.max_mana, c.mana_regen])
	_add_row("Attribute points", "%d" % c.attribute_points)
	_add_attribute_row("Strength", "strength", c.strength,
		"+%d life per point" % BaseCharacter.LIFE_PER_STRENGTH)
	_add_attribute_row("Dexterity", "dexterity", c.dexterity,
		"+%d%% attack/cast speed per point" % roundi(BaseCharacter.SPEED_PER_DEXTERITY * 100))
	_add_attribute_row("Intelligence", "intelligence", c.intelligence,
		"+%.1f mana regen per point" % BaseCharacter.MANA_REGEN_PER_INTELLIGENCE)
	_add_row("Per point", "Str +%d life, Dex +%d%% speed,\nInt +%.1f mana regen" % [
		BaseCharacter.LIFE_PER_STRENGTH, roundi(BaseCharacter.SPEED_PER_DEXTERITY * 100),
		BaseCharacter.MANA_REGEN_PER_INTELLIGENCE])
	_add_row("Defence", "%d" % c.get_defence())
	_add_row("Evasion", "%d" % c.get_evasion())
	_add_row("Spell block", "%d%%" % c.get_spell_block())
	_add_row("Move speed", "%d" % c.move_speed)
	_add_row("Damage multiplier", "x%.2f" % c.damage_multiplier)
	_add_row("Attack/cast speed", "x%.2f" % c.attack_speed_multiplier)
	_add_row("Crit chance bonus", "+%d%%" % roundi(c.crit_chance_bonus * 100))
	_add_row("Move speed bonus", "+%d%%" % roundi(c.move_speed_bonus * 100))
	_add_row("Range multiplier", "x%.2f" % c.attack_range_multiplier)
	_add_row("Size multiplier", "x%.2f" % c.attack_size_multiplier)
	for child in c.get_children():
		if child is Weapon:
			var damage: Vector2 = child.get_damage_range()
			_add_row(child.weapon_name, "%d-%d dmg, %.2f/s" % [damage.x, damage.y, child.get_attacks_per_second()])


## A stat row with a + button (when there are points to spend).
func _add_attribute_row(stat: String, attribute: String, value: int, tooltip: String) -> void:
	var name_label := Label.new()
	name_label.text = stat
	name_label.modulate = Color(1, 1, 1, 0.7)
	name_label.tooltip_text = tooltip
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_child(name_label)
	var row := HBoxContainer.new()
	var value_label := Label.new()
	value_label.text = "%d" % value
	value_label.custom_minimum_size.x = 24
	row.add_child(value_label)
	if character.attribute_points > 0:
		var plus := Button.new()
		plus.text = "+"
		plus.focus_mode = Control.FOCUS_NONE
		plus.custom_minimum_size = Vector2(16, 0)
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plus.tooltip_text = tooltip
		plus.pressed.connect(func():
			character.spend_attribute_point(attribute)
			refresh())
		row.add_child(plus)
	_grid.add_child(row)


func _add_row(stat: String, value: String) -> void:
	var name_label := Label.new()
	name_label.text = stat
	name_label.modulate = Color(1, 1, 1, 0.7)
	_grid.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	_grid.add_child(value_label)
