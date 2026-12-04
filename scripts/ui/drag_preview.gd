extends PanelContainer
class_name DragPreview
## Shows the item being dragged next to the mouse, drawn above all panels.
## (Godot's built-in drag preview is drawn under CanvasLayers.)

var character: BaseCharacter
var _label: Label


func setup(character_: BaseCharacter) -> void:
	character = character_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	hide()


func _process(_delta: float) -> void:
	var data = get_viewport().gui_get_drag_data() if get_viewport().gui_is_dragging() else null
	var item: Item = character.get_item_at(data) if data is ItemLocation else null
	if item == null:
		hide()
		return
	if _label.text != item.get_display_name():
		_label.text = item.get_display_name()
		reset_size()
	var style := StyleBoxFlat.new()
	style.bg_color = ItemSlotUI.color_for(item.item_type)
	style.set_border_width_all(1)
	style.border_color = Color(1, 1, 1, 0.8)
	style.set_content_margin_all(3)
	add_theme_stylebox_override("panel", style)
	global_position = get_global_mouse_position() + Vector2(8, 8)
	show()
	get_tree().call_group("item_info", "hide_box")  # no hover box while dragging
