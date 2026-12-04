extends Panel
class_name DropSlot
## In the inventory panel: drag an item here to drop it on the floor (in a
## room; it can't be picked up for 30s) or throw it away (on the map screen).
## Does the same as dragging the item out onto the game (see DropZone).

var character: BaseCharacter

var _label: Label
var _style: StyleBoxFlat


func setup(character_: BaseCharacter) -> DropSlot:
	character = character_
	custom_minimum_size = Vector2(0, 16)
	_style = StyleBoxFlat.new()
	_style.border_color = Color(0.9, 0.45, 0.35, 0.6)
	_style.set_border_width_all(1)
	add_theme_stylebox_override("panel", _style)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return self


func _in_room() -> bool:
	return character.is_inside_tree() and character.get_parent() is Node2D


func _process(_delta: float) -> void:
	var data = get_viewport().gui_get_drag_data() if get_viewport().gui_is_dragging() else null
	var active: bool = data is ItemLocation and character.can_throw_away(data)
	if active:
		_label.text = "Drop it on the floor" if _in_room() else "Throw it away (gone for good)"
	else:
		_label.text = "Drop (drag an item here)"
	_style.bg_color = Color(0.4, 0.15, 0.12, 0.95) if active else Color(0.2, 0.1, 0.08, 0.9)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is ItemLocation and character.can_throw_away(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	character.throw_away(data)
