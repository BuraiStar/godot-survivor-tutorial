extends PanelContainer
class_name ItemInfoBox
## Box that follows the mouse and describes the item under it.
## ItemSlotUI calls show_for_slot / hide_for_slot through the "item_info" group.

var _label: Label
var _slot: ItemSlotUI


func _ready() -> void:
	add_to_group("item_info")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	hide()


func show_for_slot(slot: ItemSlotUI) -> void:
	var item := slot.get_item()
	if item == null:
		hide_box()
		return
	_slot = slot
	_label.text = item.get_info_text(slot.character)
	reset_size()
	show()


func hide_for_slot(slot: ItemSlotUI) -> void:
	if slot == _slot:
		hide_box()


func hide_box() -> void:
	_slot = null
	hide()


func _process(_delta: float) -> void:
	if not visible:
		return
	# Next to the mouse, but kept on screen.
	var screen := get_viewport_rect().size
	var target := get_global_mouse_position() + Vector2(12, 12)
	target.x = minf(target.x, screen.x - size.x)
	target.y = minf(target.y, screen.y - size.y)
	global_position = target
