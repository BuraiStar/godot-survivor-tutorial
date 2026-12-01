extends UIPanel
class_name SkillGemPanel
## One row per skill slot: a skill gem socket + 6 support gem sockets.
## Locked slots show the level they unlock at.

const SKILL_SIZE := Vector2(28, 28)
const SUPPORT_SIZE := Vector2(20, 20)

var _rows: VBoxContainer
var _info_labels: Array[Label] = []


func build() -> void:
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	content.add_child(_rows)

	var hint := Label.new()
	hint.text = "Big socket: skill gem. Small sockets: support gems."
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
	number.text = "%d" % (index + 1)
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
	_info_labels.append(info)
	return row


func refresh() -> void:
	super()
	for i in _info_labels.size():
		var weapon := character.skill_slots[i].weapon_node
		if weapon == null:
			_info_labels[i].text = "   (empty)"
			continue
		var damage := weapon.get_damage_range()
		var text := "   %d-%d dmg  %.2f/s  %.1f mana" % [damage.x, damage.y, weapon.get_attacks_per_second(), weapon.get_mana_cost()]
		if weapon is ProjectileWeapon:
			text += "  %d proj" % weapon.get_projectile_count()
		_info_labels[i].text = text
