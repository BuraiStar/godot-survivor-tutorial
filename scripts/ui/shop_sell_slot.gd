extends Panel
class_name ShopSellSlot
## Drop an item from the inventory or equipment here to sell it.

var shop: ShopPanel

var _label: Label
var _style: StyleBoxFlat


func _ready() -> void:
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.25, 0.2, 0.08, 0.9)
	_style.border_color = Color(1.0, 0.82, 0.3, 0.6)
	_style.set_border_width_all(1)
	add_theme_stylebox_override("panel", _style)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.text = "Sell (drop item here)"


func _process(_delta: float) -> void:
	# While dragging something sellable, show what it would sell for.
	var data = get_viewport().gui_get_drag_data() if get_viewport().gui_is_dragging() else null
	if _can_sell(data):
		_label.text = "Sell for %dg" % ShopPanel.sell_price(shop.character.get_item_at(data))
		_style.bg_color = Color(0.4, 0.32, 0.1, 0.95)
	else:
		_label.text = "Sell (drop item here)"
		_style.bg_color = Color(0.25, 0.2, 0.08, 0.9)


func _can_sell(data: Variant) -> bool:
	if not data is ItemLocation or shop == null:
		return false
	if data.kind != ItemLocation.Kind.INVENTORY and data.kind != ItemLocation.Kind.EQUIPMENT:
		return false
	var item := shop.character.get_item_at(data)
	return item != null and not item.locked


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return _can_sell(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	shop.sell(data)
