extends UIPanel
class_name InventoryPanel
## 30 inventory cells (6 x 5).

const COLUMNS := 6
const SLOT_SIZE := Vector2(28, 28)


func build() -> void:
	var grid := make_grid(COLUMNS)
	for i in Inventory.SIZE:
		grid.add_child(ItemSlotUI.new().setup(character, ItemLocation.inventory(i), SLOT_SIZE))
	add_centered(grid)

	var hint := Label.new()
	hint.text = "Drag items to move or equip them."
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)
