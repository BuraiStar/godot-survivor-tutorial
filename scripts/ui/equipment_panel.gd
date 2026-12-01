extends UIPanel
class_name EquipmentPanel
## The 9 equipment slots, laid out like a body:
##   Main hand | Helmet | Off hand
##   Ring      | Body   | Ring
##   Gloves    | Belt   | Boots

const SLOT_SIZE := Vector2(40, 40)
const LAYOUT := [
	[Equipment.Slot.MAIN_HAND, "Main"], [Equipment.Slot.HELMET, "Helm"], [Equipment.Slot.OFF_HAND, "Off"],
	[Equipment.Slot.RING_1, "Ring"], [Equipment.Slot.BODY_ARMOUR, "Body"], [Equipment.Slot.RING_2, "Ring"],
	[Equipment.Slot.GLOVES, "Gloves"], [Equipment.Slot.BELT, "Belt"], [Equipment.Slot.BOOTS, "Boots"],
]

var _defences_label: Label


func build() -> void:
	var grid := make_grid(3, 6)
	for entry in LAYOUT:
		grid.add_child(ItemSlotUI.new().setup(character, ItemLocation.equipment(entry[0]), SLOT_SIZE, entry[1]))
	add_centered(grid)

	_defences_label = Label.new()
	_defences_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_defences_label)


func refresh() -> void:
	super()
	_defences_label.text = "Defence %d   Evasion %d   Spell block %d%%" % [
		character.get_defence(), character.get_evasion(), character.get_spell_block()]
