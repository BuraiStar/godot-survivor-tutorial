extends RefCounted
class_name Inventory
## A fixed number of item slots. Empty slots are null.

signal changed

const SIZE := 30

var slots: Array[Item] = []


func _init() -> void:
	slots.resize(SIZE)


func get_item(index: int) -> Item:
	return slots[index]


## Puts an item at a specific index (null = empty it). Returns what was there.
func set_item(index: int, item: Item) -> Item:
	var old := slots[index]
	slots[index] = item
	changed.emit()
	return old


## Index of the first empty slot, or -1 if full.
func find_empty_slot() -> int:
	return slots.find(null)


func is_full() -> bool:
	return find_empty_slot() == -1


## Adds to the first empty slot. Returns false if the inventory is full.
func add_item(item: Item) -> bool:
	var index := find_empty_slot()
	if index == -1:
		return false
	set_item(index, item)
	return true


func remove_item(index: int) -> Item:
	return set_item(index, null)
