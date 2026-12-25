extends UIPanel
class_name SkillGemPanel
## The basic Attack row (locked Attack gem + 6 supports for your weapons),
## then one row per skill slot: a skill gem socket + 6 support gem sockets.
## Locked slots show the level they unlock at.

const SKILL_SIZE := Vector2(28, 28)
const SUPPORT_SIZE := Vector2(20, 20)

var _rows: VBoxContainer
## Skill slot index (ItemLocation.ATTACK_SLOT for Attack) -> its info label.
var _info_labels := {}
## Skill slot index -> box holding its gems' level-up buttons.
var _level_boxes := {}


func build() -> void:
	# Scrolls when ascendancy skills make the list too tall.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)

	var hint := Label.new()
	hint.text = "Big socket: skill gem. Small: supports.\nA: your basic weapon attack. Red: doesn't fit.\nGreen socket: holds a skill gem (Mirror Arrow, totems...)."
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)

	character.skill_slots_changed.connect(_on_skill_slots_changed)
	character.gem_ready.connect(_on_gem_ready)
	_build_rows()


func _on_skill_slots_changed(_count: int) -> void:
	_build_rows()


func _build_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()
	_info_labels.clear()
	_level_boxes.clear()

	_rows.add_child(_make_unlocked_row(ItemLocation.ATTACK_SLOT))
	var normal := character.get_normal_slot_count()
	for i in BaseCharacter.MAX_SKILL_SLOTS:
		if i < normal:
			_rows.add_child(_make_unlocked_row(i))
		else:
			var locked := Label.new()
			var unlock_level := (i - BaseCharacter.BASE_SKILL_SLOTS + 1) * BaseCharacter.LEVELS_PER_SKILL_SLOT
			locked.text = "Skill %d - unlocks at level %d" % [i + 1, unlock_level]
			locked.modulate = Color(1, 1, 1, 0.4)
			_rows.add_child(locked)
	# Skills from your ascendancy (can't be removed).
	for i in range(normal, character.skill_slots.size()):
		var title := Label.new()
		title.text = "%s skill:" % Ascendancy.get_display_name(character.skill_slots[i].granted_by)
		title.modulate = Color(1.0, 0.85, 0.45)
		_rows.add_child(title)
		_rows.add_child(_make_unlocked_row(i))
	refresh()


func _make_unlocked_row(index: int) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)

	var sockets := HBoxContainer.new()
	sockets.add_theme_constant_override("separation", 2)
	var number := Label.new()
	var is_attack := index == ItemLocation.ATTACK_SLOT
	number.text = "A" if is_attack else "%d" % (index + 1)
	if not is_attack and character.skill_slots[index].granted_by != "":
		number.text = "*"
	number.custom_minimum_size.x = 10
	sockets.add_child(number)
	sockets.add_child(ItemSlotUI.new().setup(character, ItemLocation.skill(index), SKILL_SIZE, "Skill"))

	var spacer := Control.new()
	spacer.custom_minimum_size.x = 4
	sockets.add_child(spacer)
	for socket in SkillSlot.MAX_SUPPORTS:
		var support := ItemSlotUI.new().setup(character, ItemLocation.support(index, socket), SUPPORT_SIZE, "+")
		support.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sockets.add_child(support)
	row.add_child(sockets)

	var info := Label.new()
	info.modulate = Color(1, 1, 1, 0.7)
	row.add_child(info)
	_info_labels[index] = info
	if is_attack:
		var toggle := CheckButton.new()
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.add_theme_font_size_override("font_size", 8)
		toggle.text = "Weapon attacks (off: only skills attack)"
		toggle.button_pressed = GameSettings.weapon_attacks
		toggle.toggled.connect(func(on: bool): GameSettings.set_value("weapon_attacks", on))
		row.add_child(toggle)
	if not is_attack:
		var level_box := HBoxContainer.new()
		level_box.add_theme_constant_override("separation", 4)
		row.add_child(level_box)
		_level_boxes[index] = level_box
	return row


## A button for each gem in the row that has the experience to level up.
## Greyed out (with the reason) when you lack the attribute it needs.
func _update_level_buttons() -> void:
	for index in _level_boxes:
		var box: HBoxContainer = _level_boxes[index]
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_add_palette_buttons()
	for entry in character.get_gems_ready_to_level():
		var location: ItemLocation = entry[0]
		var gem: SkillGem = entry[1]
		if not _level_boxes.has(location.index):
			continue
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 8)
		button.text = "^ " + gem.level_up_text()
		var problem := gem.level_up_problem(character)
		button.disabled = problem != ""
		button.tooltip_text = problem if problem != "" else "Level up %s" % gem.item_name
		if problem != "":
			button.text += "  - " + problem
		button.modulate = Color(0.6, 1.0, 0.6) if problem == "" else Color(1.0, 0.6, 0.6)
		button.pressed.connect(func():
			character.level_up_gem(location)
			get_tree().call_group("item_info", "hide_box"))
		_level_boxes[location.index].add_child(button)


## "Colour: Void" button per skill with a gem: click for the next alt
## colour (right click: previous). Tinted with the colour itself.
func _add_palette_buttons() -> void:
	for index in _level_boxes:
		var slot: SkillSlot = character.skill_slots[index]
		if slot.skill_gem == null or slot.skill_gem.locked:
			continue
		var gem := slot.skill_gem
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 8)
		button.text = "Colour: " + SkillPalette.display_name(gem.palette_index)
		var palette := SkillPalette.by_index(gem.palette_index)
		if palette != null:
			button.modulate = palette.get_colour(0.75).lerp(Color.WHITE, 0.35)
		button.tooltip_text = "Alt colour for this skill's effects\n(left click: next, right click: previous)"
		button.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
		button.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed:
				var step := -1 if event.button_index == MOUSE_BUTTON_RIGHT else 1
				gem.palette_index = posmod(gem.palette_index + step, SkillPalette.count())
				if slot.weapon_node != null:
					slot.weapon_node.update_palette()
				_update_level_buttons.call_deferred())
		_level_boxes[index].add_child(button)


func refresh() -> void:
	super()
	if _rows != null:
		_update_level_buttons()
	for index in _info_labels:
		var weapons: Array[Weapon] = []
		if index == ItemLocation.ATTACK_SLOT:
			weapons = character.get_attack_weapons()
		elif character.skill_slots[index].weapon_node != null and character.skill_slots[index].weapon_node.has_method("describe"):
			_info_labels[index].text = character.skill_slots[index].weapon_node.describe(character)
			continue
		elif character.is_modifiable_slot(index) and character.get_inner_skill(index) == null:
			_info_labels[index].text = "   (put a skill gem in the first socket)"
			continue
		elif character.skill_slots[index].weapon_node != null:
			weapons.append(character.skill_slots[index].weapon_node)
		elif character.skill_slots[index].skill_gem != null:
			# Gem socketed but its weapon isn't equipped (e.g. Fireball with an axe).
			var needed: Array = character.skill_slots[index].skill_gem.get_required_weapon_types()
			var gem: SkillGem = character.skill_slots[index].skill_gem
			if not character.meets_requirements(gem):
				_info_labels[index].text = "   (needs %s)" % gem.get_requirements_text()
			else:
				_info_labels[index].text = "   (needs %s)" % Item.weapon_types_text(needed)
			continue
		if weapons.is_empty():
			_info_labels[index].text = "   (no weapon)" if index == ItemLocation.ATTACK_SLOT else "   (empty)"
			continue
		var lines: Array[String] = []
		for weapon in weapons:
			lines.append(_describe(weapon, index == ItemLocation.ATTACK_SLOT))
		_info_labels[index].text = "\n".join(lines)


## e.g. "   Rotten Bow: 4-8 dmg  1.20/s  1 proj"
static func _describe(weapon: Weapon, with_name: bool) -> String:
	var damage := weapon.get_damage_range()
	var text := "   "
	if with_name:
		text += weapon.weapon_name + ": "
	text += "%d-%d dmg  %.2f/s" % [damage.x, damage.y, weapon.get_attacks_per_second()]
	if weapon.get_mana_cost() > 0.0:
		text += "  %.1f mana" % weapon.get_mana_cost()
	if weapon is ProjectileWeapon:
		text += "  %d proj" % weapon.get_projectile_count()
	return text


func _on_gem_ready(_gem: SkillGem) -> void:
	request_refresh()
