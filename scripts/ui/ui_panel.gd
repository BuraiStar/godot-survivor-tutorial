extends PanelContainer
class_name UIPanel
## Base for the inventory/equipment/skill/character panels: a frame with a
## title. Subclasses fill it in build() and update it in refresh().

var character: BaseCharacter
var content: VBoxContainer


func setup(character_: BaseCharacter, title: String) -> void:
	character = character_

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)

	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	margin.add_child(content)

	var title_label := Label.new()
	title_label.text = title
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title_label)

	build()
	refresh()
	character.gear_changed.connect(refresh)
	character.leveled_up.connect(_on_leveled_up)


func _on_leveled_up(_level: int) -> void:
	refresh()


## Override: create the panel's controls.
func build() -> void:
	pass


## Override to update more than the item slots.
func refresh() -> void:
	for slot in find_children("*", "ItemSlotUI", true, false):
		slot.refresh()


## Puts a control in the middle horizontally.
func add_centered(control: Control) -> void:
	var center := CenterContainer.new()
	center.add_child(control)
	content.add_child(center)


static func make_grid(columns: int, spacing: int = 2) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", spacing)
	grid.add_theme_constant_override("v_separation", spacing)
	return grid
