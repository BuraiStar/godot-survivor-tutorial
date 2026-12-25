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
	character.gear_changed.connect(request_refresh)
	character.leveled_up.connect(_on_leveled_up)
	visibility_changed.connect(_on_visibility_changed)


func _on_leveled_up(_level: int) -> void:
	request_refresh()


## Something changed: refresh at the end of this frame (once, however many
## changes came in), or, while the panel is closed, when it's next opened.
## (Kills in a big fight level gems and pick up gear many times a second;
## rebuilding closed panels each time stalled the game.)
var _dirty := false
var _refresh_queued := false


func request_refresh() -> void:
	_dirty = true
	if is_visible_in_tree() and not _refresh_queued:
		_refresh_queued = true
		_do_refresh.call_deferred()


func _do_refresh() -> void:
	_refresh_queued = false
	if _dirty and is_inside_tree():
		_dirty = false
		refresh()


func _on_visibility_changed() -> void:
	if _dirty and is_visible_in_tree():
		request_refresh()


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
