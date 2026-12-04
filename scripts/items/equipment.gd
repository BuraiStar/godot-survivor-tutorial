extends RefCounted
class_name Equipment
## The equipment slots of a character. Holds Items only; BaseCharacter listens to
## the signals to spawn/remove weapon nodes.

signal item_equipped(slot: Slot, item: Item)
signal item_unequipped(slot: Slot, item: Item)

enum Slot { MAIN_HAND, OFF_HAND, HELMET, BODY_ARMOUR, GLOVES, BOOTS, BELT, RING_1, RING_2 }

var _items := {}  # Slot -> Item


## Whether this item is allowed in this slot.
## Both hands take a weapon or a shield; the 2 ring slots take rings.
static func can_go_in_slot(item: Item, slot: Slot) -> bool:
	if item == null:
		return false
	match item.item_type:
		Item.ItemType.WEAPON, Item.ItemType.SHIELD:
			return slot == Slot.MAIN_HAND or slot == Slot.OFF_HAND
		Item.ItemType.HELMET:
			return slot == Slot.HELMET
		Item.ItemType.BODY_ARMOUR:
			return slot == Slot.BODY_ARMOUR
		Item.ItemType.GLOVES:
			return slot == Slot.GLOVES
		Item.ItemType.BOOTS:
			return slot == Slot.BOOTS
		Item.ItemType.BELT:
			return slot == Slot.BELT
		Item.ItemType.RING:
			return slot == Slot.RING_1 or slot == Slot.RING_2
	return false


func get_item(slot: Slot) -> Item:
	return _items.get(slot)


## Puts the item in the slot (null = empty it) and returns what was there before.
## Does not check can_go_in_slot(); use BaseCharacter's equip functions instead.
func set_item(slot: Slot, item: Item) -> Item:
	var old: Item = _items.get(slot)
	if old != null:
		_items.erase(slot)
		item_unequipped.emit(slot, old)
	if item != null:
		_items[slot] = item
		item_equipped.emit(slot, item)
	return old


## Sum of a number property (e.g. "defence") over all equipped items,
## plus affixes with the same name.
func get_total(property: StringName) -> float:
	var total := 0.0
	for item: Item in _items.values():
		var value = item.get(property)
		if value is float or value is int:
			total += value
		total += item.get_affix_value(property)
	return total
