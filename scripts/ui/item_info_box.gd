extends PanelContainer
class_name ItemInfoBox
## Box that follows the mouse and describes the item under it.
## ItemSlotUI calls show_for_slot / hide_for_slot through the "item_info" group.

var _label: Label
## Whatever the box is showing for (a slot, a pickup row...).
var _owner: Object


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
	show_item(item, slot.character, slot)


func hide_for_slot(slot: ItemSlotUI) -> void:
	hide_for(slot)


## Describes any item; source is whoever asked (hide_for(source) hides it again).
func show_item(item: Item, character: BaseCharacter, source: Object) -> void:
	_owner = source
	_label.text = item.get_info_text(character)
	reset_size()
	show()


func hide_for(source: Object) -> void:
	if source == _owner:
		hide_box()


func hide_box() -> void:
	_owner = null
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
