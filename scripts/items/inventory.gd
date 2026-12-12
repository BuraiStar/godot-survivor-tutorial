extends RefCounted
class_name Inventory
## A fixed number of item slots. Empty slots are null.

signal changed

const SIZE := 60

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


## Adds to the first empty slot (stackable items top up existing stacks
## first). Returns false if it doesn't fit.
func add_item(item: Item) -> bool:
	if item.max_stack > 1:
		for other in slots:
			if item.stack_count <= 0:
				break
			if item.stacks_with(other) and other.stack_count < other.max_stack:
				var moved := mini(item.stack_count, other.max_stack - other.stack_count)
				other.stack_count += moved
				item.stack_count -= moved
		if item.stack_count <= 0:
			changed.emit()
			return true
	var index := find_empty_slot()
	if index == -1:
		return false
	set_item(index, item)
	return true


func remove_item(index: int) -> Item:
	return set_item(index, null)
