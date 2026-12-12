extends UIPanel
class_name InventoryPanel
## 60 inventory cells, 6 per row, in a scrollable area.

const COLUMNS := 6
const SLOT_SIZE := Vector2(28, 28)

var _gold_label: Label


func build() -> void:
	# Gold is kept here but doesn't use a slot.
	_gold_label = Label.new()
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_label.modulate = Color(1.0, 0.82, 0.3)
	content.add_child(_gold_label)
	character.gold_changed.connect(_on_gold_changed)

	var grid := make_grid(COLUMNS)
	for i in Inventory.SIZE:
		grid.add_child(ItemSlotUI.new().setup(character, ItemLocation.inventory(i), SLOT_SIZE))

	# Scrolls with the mouse wheel (or the bar) when the grid is taller than the panel.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(grid)
	scroll.add_child(center)

	content.add_child(DropSlot.new().setup(character))

	var hint := Label.new()
	hint.text = "Drag items to move or equip them.\nRed name: requirements not met."
	hint.modulate = Color(1, 1, 1, 0.5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)


func refresh() -> void:
	super()
	_gold_label.text = "Gold: %d" % character.gold


func _on_gold_changed(_gold: int) -> void:
	refresh()
