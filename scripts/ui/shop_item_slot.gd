extends ItemSlotUI
class_name ShopItemSlot
## A shop offer: looks like an inventory slot (hover for info), click to buy.

var offer: Dictionary
var shop: ShopPanel


func get_item() -> Item:
	return null if offer["sold"] else offer["item"]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		shop.buy(offer)


func _get_drag_data(_at_position: Vector2) -> Variant:
	return null


func _can_drop_data(_at_position: Vector2, _data: Variant) -> bool:
	return false
