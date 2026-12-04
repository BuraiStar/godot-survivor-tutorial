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


func build() -> void:
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	content.add_child(_rows)

	var hint := Label.new()
	hint.text = "Big socket: skill gem. Small: supports.\nA: your basic weapon attack. Red: doesn't fit.\nGreen socket: holds a skill gem (Mirror Arrow)."
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)

	character.skill_slots_changed.connect(_on_skill_slots_changed)
	_build_rows()


func _on_skill_slots_changed(_count: int) -> void:
	_build_rows()


func _build_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()
	_info_labels.clear()

	_rows.add_child(_make_unlocked_row(ItemLocation.ATTACK_SLOT))
	for i in BaseCharacter.MAX_SKILL_SLOTS:
		if i < character.skill_slots.size():
			_rows.add_child(_make_unlocked_row(i))
		else:
			var locked := Label.new()
			var unlock_level := (i - BaseCharacter.BASE_SKILL_SLOTS + 1) * BaseCharacter.LEVELS_PER_SKILL_SLOT
			locked.text = "Skill %d - unlocks at level %d" % [i + 1, unlock_level]
			locked.modulate = Color(1, 1, 1, 0.4)
			_rows.add_child(locked)
	refresh()


func _make_unlocked_row(index: int) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)

	var sockets := HBoxContainer.new()
	sockets.add_theme_constant_override("separation", 2)
	var number := Label.new()
	var is_attack := index == ItemLocation.ATTACK_SLOT
	number.text = "A" if is_attack else "%d" % (index + 1)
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
	return row


func refresh() -> void:
	super()
	for index in _info_labels:
		var weapons: Array[Weapon] = []
		if index == ItemLocation.ATTACK_SLOT:
			weapons = character.get_attack_weapons()
		elif character.skill_slots[index].weapon_node is MirrorArrow:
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
