extends UIPanel
class_name CharacterSheet
## Placeholder character sheet: lists the player's current stats.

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
	for child in _grid.get_children():
		child.free()
	var c := character
	_add_row("Class", c.character_name)
	_add_row("Level", "%d" % c.level)
	_add_row("Experience", "%d / %d" % [c.exp, c.max_exp])
	_add_row("Health", "%d / %d" % [c.health, c.max_health])
	_add_row("Energy shield", "%d / %d" % [c.energy_shield, c.max_energy_shield])
	_add_row("Mana", "%d / %d  (+%.1f/s)" % [c.mana, c.max_mana, c.mana_regen])
	_add_row("Strength", "%d" % c.strength)
	_add_row("Dexterity", "%d" % c.dexterity)
	_add_row("Intelligence", "%d" % c.intelligence)
	_add_row("Defence", "%d" % c.get_defence())
	_add_row("Evasion", "%d" % c.get_evasion())
	_add_row("Spell block", "%d%%" % c.get_spell_block())
	_add_row("Move speed", "%d" % c.move_speed)
	_add_row("Damage multiplier", "x%.2f" % c.damage_multiplier)
	_add_row("Attack speed multiplier", "x%.2f" % c.attack_speed_multiplier)
	_add_row("Range multiplier", "x%.2f" % c.attack_range_multiplier)
	_add_row("Size multiplier", "x%.2f" % c.attack_size_multiplier)
	for child in c.get_children():
		if child is Weapon:
			var damage: Vector2 = child.get_damage_range()
			_add_row(child.weapon_name, "%d-%d dmg, %.2f/s" % [damage.x, damage.y, child.get_attacks_per_second()])


func _add_row(stat: String, value: String) -> void:
	var name_label := Label.new()
	name_label.text = stat
	name_label.modulate = Color(1, 1, 1, 0.7)
	_grid.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	_grid.add_child(value_label)
