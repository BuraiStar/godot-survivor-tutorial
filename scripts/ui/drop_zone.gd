extends Control
class_name DropZone
## Covers the screen behind the panels. Drag an item out of a panel and let
## go over the game to throw it away: in a room it lands on the floor (and
## can't be picked up for 30s); on the map screen it's gone for good.
## Only catches the mouse while an item is being dragged.

var character: BaseCharacter
var _hint: Label


func setup(character_: BaseCharacter) -> void:
	character = character_
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = Label.new()
	_hint.add_theme_constant_override("outline_size", 4)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.hide()
	add_child(_hint)


func _is_in_room() -> bool:
	return character.is_inside_tree() and character.get_parent() is Node2D


func _process(_delta: float) -> void:
	var dragging := get_viewport().gui_is_dragging() \
		and get_viewport().gui_get_drag_data() is ItemLocation
	mouse_filter = Control.MOUSE_FILTER_STOP if dragging else Control.MOUSE_FILTER_IGNORE
	# Hint next to the mouse when it's over the game (not over a panel).
	_hint.visible = dragging and _mouse_over_nothing_else()
	if _hint.visible:
		_hint.text = "Release to drop it here" if _is_in_room() else "Release to throw it away (gone for good)"
		_hint.modulate = Color(1, 0.9, 0.6) if _is_in_room() else Color(1, 0.5, 0.45)
		_hint.position = get_local_mouse_position() + Vector2(10, -18)


## True when no panel (group "drop_blocker") is under the mouse.
func _mouse_over_nothing_else() -> bool:
	var mouse := get_global_mouse_position()
	for control in get_tree().get_nodes_in_group("drop_blocker"):
		if control is Control and control.is_visible_in_tree() and control.get_global_rect().has_point(mouse):
			return false
	return true


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is ItemLocation and character.can_throw_away(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	character.throw_away(data)
	_hint.hide()
