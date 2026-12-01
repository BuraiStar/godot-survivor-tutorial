extends CanvasLayer
class_name GameUI
## All in-game UI. Keys:
##   I   - equipment (left) + inventory (right)
##   O   - skill gems (left) + inventory (right)
##   C   - character sheet (left)
##   Esc - close open panels, or open the pause menu
## The game is paused while any panel or menu is open.

enum Mode { NONE, INVENTORY, SKILLS, CHARACTER }

const PANEL_WIDTH := 300
const MARGIN := 8

var player: BaseCharacter
var mode := Mode.NONE

var hud: Hud
var inventory_panel: InventoryPanel
var equipment_panel: EquipmentPanel
var skill_gem_panel: SkillGemPanel
var character_sheet: CharacterSheet
var info_box: ItemInfoBox
var pause_menu: PauseMenu
var death_screen: DeathScreen


func setup(player_: BaseCharacter) -> void:
	player = player_
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep working while the game is paused

	hud = Hud.new()
	add_child(hud)
	hud.setup(player)

	equipment_panel = _add_panel(EquipmentPanel.new(), "Equipment", true)
	skill_gem_panel = _add_panel(SkillGemPanel.new(), "Skill Gems", true)
	character_sheet = _add_panel(CharacterSheet.new(), "Character", true)
	inventory_panel = _add_panel(InventoryPanel.new(), "Inventory", false)

	info_box = ItemInfoBox.new()  # added last so it's drawn on top
	add_child(info_box)

	set_mode(Mode.NONE)
	player.died.connect(_on_player_died)


func _on_player_died() -> void:
	set_mode(Mode.NONE)
	if pause_menu != null:
		pause_menu.queue_free()
		pause_menu = null
	death_screen = DeathScreen.new()
	death_screen.level_reached = player.level
	add_child(death_screen)
	get_tree().paused = true


func _add_panel(panel: UIPanel, title: String, left_side: bool) -> UIPanel:
	add_child(panel)
	panel.setup(player, title)
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_top = MARGIN
	panel.offset_bottom = -MARGIN
	if left_side:
		panel.anchor_left = 0.0
		panel.anchor_right = 0.0
		panel.offset_left = MARGIN
		panel.offset_right = MARGIN + PANEL_WIDTH
	else:
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
		panel.offset_left = -MARGIN - PANEL_WIDTH
		panel.offset_right = -MARGIN
	return panel


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	equipment_panel.visible = mode == Mode.INVENTORY
	skill_gem_panel.visible = mode == Mode.SKILLS
	character_sheet.visible = mode == Mode.CHARACTER
	inventory_panel.visible = mode == Mode.INVENTORY or mode == Mode.SKILLS
	hud.visible = mode == Mode.NONE
	if mode == Mode.CHARACTER:
		character_sheet.refresh()  # health/mana change all the time
	info_box.hide_box()
	get_tree().paused = mode != Mode.NONE


## Same key again closes the panel; another key switches to it.
func toggle_mode(new_mode: Mode) -> void:
	set_mode(Mode.NONE if mode == new_mode else new_mode)


func open_pause_menu() -> void:
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	get_tree().paused = true
	pause_menu.closed.connect(func():
		pause_menu = null
		get_tree().paused = false)


func _unhandled_input(event: InputEvent) -> void:
	if pause_menu != null or death_screen != null:
		return  # those menus handle their own keys
	if event.is_action_pressed("pause"):
		if mode != Mode.NONE:
			set_mode(Mode.NONE)
		else:
			open_pause_menu()
	elif event.is_action_pressed("open_inventory"):
		toggle_mode(Mode.INVENTORY)
	elif event.is_action_pressed("open_skills"):
		toggle_mode(Mode.SKILLS)
	elif event.is_action_pressed("open_character"):
		toggle_mode(Mode.CHARACTER)
	else:
		return
	get_viewport().set_input_as_handled()
