extends Panel
class_name ItemSlotUI
## One square that shows the item at an ItemLocation of a character.
## Supports drag and drop: drag onto another slot to move/swap the item.

var character: BaseCharacter
var location: ItemLocation
## Text shown when empty (e.g. "Helm").
var empty_text: String = ""

var _label: Label
var _count_label: Label
var _style: StyleBoxFlat


func setup(character_: BaseCharacter, location_: ItemLocation, slot_size: Vector2, empty_text_: String = "") -> ItemSlotUI:
	character = character_
	location = location_
	empty_text = empty_text_
	custom_minimum_size = slot_size

	_style = StyleBoxFlat.new()
	_style.set_border_width_all(1)
	_style.border_color = Color(0.0, 0.0, 0.0, 0.7)
	add_theme_stylebox_override("panel", _style)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Stack size, bottom-right (orbs).
	_count_label = Label.new()
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_label.add_theme_font_size_override("font_size", 8)
	add_child(_count_label)
	_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count_label.offset_right = -1

	mouse_entered.connect(func(): get_tree().call_group("item_info", "show_for_slot", self))
	mouse_exited.connect(func(): get_tree().call_group("item_info", "hide_for_slot", self))
	refresh()
	return self


func get_item() -> Item:
	return character.get_item_at(location)


func refresh() -> void:
	var item := get_item()
	_count_label.text = ""
	if item != null:
		_label.text = short_name(item.item_name)
		# Name colour = rarity (white / blue magic / yellow rare).
		_label.modulate = Item.rarity_colour(item.rarity)
		_style.bg_color = color_for(item.item_type)
		# Gold border = locked in place (can't be dragged).
		_style.border_color = Color(1.0, 0.8, 0.3) if item.locked else Color(0, 0, 0, 0.7)
		if item.rarity != Item.Rarity.NORMAL:
			_style.border_color = Item.rarity_colour(item.rarity)
		if item.max_stack > 1:
			_count_label.text = str(item.stack_count)
		elif item is SkillGem and item.gem_level > 1:
			_count_label.text = str(item.gem_level)  # gem level in the corner
		# Red and faded = support that doesn't fit the skill, or a skill
		# without the weapon it needs (does nothing).
		if (location.kind == ItemLocation.Kind.SUPPORT and not character.is_support_active(location)) \
				or (location.kind == ItemLocation.Kind.SKILL and not character.is_skill_usable(location.index)):
			_style.border_color = Color(0.9, 0.2, 0.2)
			_label.modulate = Color(1, 1, 1, 0.4)
		# Red text = you don't meet the level/attribute requirements.
		if not character.meets_requirements(item):
			_label.modulate = Color(1.0, 0.35, 0.35)
	else:
		_label.text = empty_text
		_label.modulate = Color(1, 1, 1, 0.35)
		_style.bg_color = Color(0.08, 0.08, 0.1, 0.9)
		_style.border_color = Color(0, 0, 0, 0.7)
	# Green = this support socket holds a skill gem (first socket of Mirror Arrow).
	if character.is_skill_socket(location):
		_style.border_color = Color(0.35, 0.95, 0.45)
		if item == null:
			_label.text = "S"
		elif character.is_support_active(location):
			_label.modulate = Color.WHITE


## "Rotten Bow" -> "RB" (until we have item icons).
static func short_name(full_name: String) -> String:
	var result := ""
	for word in full_name.split(" ", false):
		result += word[0].to_upper()
	return result.substr(0, 3)


static func color_for(type: Item.ItemType) -> Color:
	match type:
		Item.ItemType.WEAPON:
			return Color(0.55, 0.3, 0.24)
		Item.ItemType.SHIELD:
			return Color(0.36, 0.42, 0.48)
		Item.ItemType.RING:
			return Color(0.62, 0.54, 0.18)
		Item.ItemType.SKILL_GEM:
			return Color(0.18, 0.5, 0.3)
		Item.ItemType.SUPPORT_GEM:
			return Color(0.23, 0.35, 0.6)
		Item.ItemType.CURRENCY:
			return Color(0.4, 0.3, 0.45)
	return Color(0.42, 0.35, 0.25)  # armour pieces


# --- Drag and drop (Godot calls these automatically) ---

func _get_drag_data(_at_position: Vector2) -> Variant:
	var item := get_item()
	if item == null or item.locked:
		return null
	# Godot draws its own drag preview below CanvasLayers (under our panels),
	# so give it an empty one and let DragPreview (on top) draw the item instead.
	set_drag_preview(Control.new())
	return location


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not data is ItemLocation:
		return false
	return character.can_use_currency(data, location) or character.can_merge_stacks(data, location) \
		or character.can_move_item(data, location)


## Orb onto an item: use it. Stack onto the same stack: merge. Otherwise move/swap.
func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if character.can_use_currency(data, location):
		character.use_currency(data, location)
	elif character.can_merge_stacks(data, location):
		character.merge_stacks(data, location)
	else:
		character.move_item(data, location)
	get_tree().call_group("item_info", "show_for_slot", self)  # show the new modifiers
