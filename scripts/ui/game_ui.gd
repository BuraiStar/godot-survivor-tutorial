extends CanvasLayer
class_name GameUI
## All in-game UI. Keys:
##   I   - equipment (left) + inventory (right)
##   O   - skill gems (left) + inventory (right)
##   C   - character sheet (left)
##   M   - the floor map, to plan your next room (not on the map screen)
##   F   - pick up the nearest item on the floor
##   E   - use what you're standing at (Challenge Statues)
## Drag an item out of a panel onto the game to throw it away.
## The shop (opened by the map screen) shows the shop left + inventory right.
##   Esc - close open panels, or open the pause menu
## The game is paused while any panel or menu is open.

enum Mode { NONE, INVENTORY, SKILLS, CHARACTER, MAP, SHOP }

const PANEL_WIDTH := 300
const MARGIN := 8

var player: BaseCharacter
var mode := Mode.NONE
## Set to false before setup() where M shouldn't open the map (the map screen).
var map_enabled := true

var hud: Hud
var orb_hud: OrbHud
var inventory_panel: InventoryPanel
var equipment_panel: EquipmentPanel
var skill_gem_panel: SkillGemPanel
var character_sheet: CharacterSheet
var shop_panel: ShopPanel
var info_box: ItemInfoBox
var pause_menu: PauseMenu
var end_screen: RunEndScreen
var ascendancy_choice: AscendancyChoice
var objective_label: Label
var banner_label: Label
var enemy_info_bar: EnemyInfoBar
## Full-width experience bar along the bottom of the screen.
var exp_bar: ProgressBar
## The M-key map; made when opened and freed when closed, so it's always current.
var map_board: MapBoard
## Items on the floor near you, with Take buttons.
var pickup_list: PickupList
## Arrows to chests and unstarted events.
var chest_pointer: ChestPointer
## Behind the panels: drag an item out onto the game to throw it away.
var drop_zone: DropZone


func setup(player_: BaseCharacter) -> void:
	player = player_
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep working while the game is paused
	add_to_group("game_ui")

	drop_zone = DropZone.new()  # first, so every panel is on top of it
	add_child(drop_zone)
	drop_zone.setup(player)

	hud = Hud.new()
	add_child(hud)
	hud.setup(player)
	orb_hud = OrbHud.new()
	add_child(orb_hud)
	orb_hud.setup(player)

	equipment_panel = _add_panel(EquipmentPanel.new(), "Equipment", true)
	skill_gem_panel = _add_panel(SkillGemPanel.new(), "Skill Gems", true)
	character_sheet = _add_panel(CharacterSheet.new(), "Character", true)
	shop_panel = _add_panel(ShopPanel.new(), "Shop", true)
	shop_panel.left_shop.connect(func(): set_mode(Mode.NONE))
	inventory_panel = _add_panel(InventoryPanel.new(), "Inventory", false)

	objective_label = _make_centered_label(16, 10)
	banner_label = _make_centered_label(24, 150)
	banner_label.hide()
	enemy_info_bar = EnemyInfoBar.new()
	add_child(enemy_info_bar)
	_build_exp_bar()

	pickup_list = PickupList.new()
	add_child(pickup_list)
	chest_pointer = ChestPointer.new()
	add_child(chest_pointer)

	info_box = ItemInfoBox.new()  # added last so it's drawn on top
	add_child(info_box)
	pickup_list.setup(player, info_box)

	var drag_preview := DragPreview.new()  # above everything, even the info box
	add_child(drag_preview)
	drag_preview.setup(player)

	set_mode(Mode.NONE)
	player.died.connect(_on_player_died)
	# Methods, not lambdas: the player outlives this UI (it moves from room to
	# room), and only method connections are dropped when the UI is freed.
	player.gem_levelled.connect(_on_gem_levelled)
	player.gem_ready.connect(_on_gem_ready)
	player.leveled_up.connect(_on_player_leveled_up)
	check_ascendancy.call_deferred()


func _on_gem_levelled(gem: SkillGem) -> void:
	show_banner("%s reached level %d" % [gem.get_display_name(), gem.gem_level], 2.0)


func _on_gem_ready(gem: SkillGem) -> void:
	show_banner("%s can level up!  (O: Skill Gems)" % gem.get_display_name(), 2.5)


func _on_player_leveled_up(_level: int) -> void:
	check_ascendancy.call_deferred()


## At levels 10 and 30: pick an ascendancy class (the game waits).
func check_ascendancy() -> void:
	if ascendancy_choice != null or end_screen != null or not is_instance_valid(player) or player.health <= 0.0:
		return
	var choices := Ascendancy.get_choices(player)
	if choices.is_empty():
		return
	set_mode(Mode.NONE)
	ascendancy_choice = AscendancyChoice.new()
	ascendancy_choice.character = player
	ascendancy_choice.choices = choices
	ascendancy_choice.chosen.connect(func(id: String):
		ascendancy_choice = null
		get_tree().paused = pause_menu != null
		show_banner("You are now a %s!" % Ascendancy.get_display_name(id), 2.5)
		check_ascendancy.call_deferred())  # level 30 reached already?
	add_child(ascendancy_choice)
	get_tree().paused = true


func _on_player_died() -> void:
	# Let the death animation play out first.
	if player.death_animation_time > 0.0:
		await get_tree().create_timer(player.death_animation_time + 0.4).timeout
	show_end_screen(false)


## "You Died" (victory = false) or "Victory!" screen.
func show_end_screen(victory: bool) -> void:
	set_mode(Mode.NONE)
	if pause_menu != null:
		pause_menu.queue_free()
		pause_menu = null
	end_screen = RunEndScreen.new()
	end_screen.victory = victory
	end_screen.level_reached = player.level
	end_screen.hero_name = player.character_name
	add_child(end_screen)
	get_tree().paused = true


## Text at the top of the screen, e.g. "Survive 0:24". Empty hides it.
func set_objective(text: String) -> void:
	objective_label.text = text


## Big text in the middle of the screen, e.g. "Room cleared!".
## Big text in the middle of the screen. duration > 0: hides it after that many seconds.
func show_banner(text: String, duration: float = 0.0) -> void:
	banner_label.text = text
	banner_label.show()
	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
		if banner_label.text == text:
			banner_label.hide()


func _process(_delta: float) -> void:
	if is_instance_valid(player):
		exp_bar.max_value = maxf(player.max_exp, 0.001)
		exp_bar.value = player.exp
	var hovering_allowed := mode == Mode.NONE and end_screen == null and pause_menu == null
	enemy_info_bar.show_enemy(_find_hovered_enemy() if hovering_allowed else null)


## The enemy under the mouse (closest one if several), or null.
func _find_hovered_enemy() -> Enemy:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return null
	var mouse := player.get_global_mouse_position()
	var best: Enemy = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.health <= 0.0:
			continue
		var distance := enemy.global_position.distance_to(mouse)
		if distance <= enemy.get_hover_radius() and distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _build_exp_bar() -> void:
	exp_bar = ProgressBar.new()
	exp_bar.show_percentage = false
	exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0, 0, 0, 0.7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.75, 0.3)
	exp_bar.add_theme_stylebox_override("background", background)
	exp_bar.add_theme_stylebox_override("fill", fill)
	add_child(exp_bar)
	exp_bar.anchor_left = 0.0
	exp_bar.anchor_right = 1.0
	exp_bar.anchor_top = 1.0
	exp_bar.anchor_bottom = 1.0
	# Kept clear of the very bottom edge so it isn't hidden by a taskbar.
	# Runs between the health and mana orbs.
	exp_bar.offset_left = OrbHud.get_side_width()
	exp_bar.offset_right = -OrbHud.get_side_width()
	exp_bar.offset_top = -16
	exp_bar.offset_bottom = -10
	exp_bar.custom_minimum_size = Vector2.ZERO


func _make_centered_label(font_size: int, y: float) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.offset_top = y
	return label


func _add_panel(panel: UIPanel, title: String, left_side: bool) -> UIPanel:
	add_child(panel)
	panel.add_to_group("drop_blocker")  # dropping on a panel doesn't throw the item away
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
	_set_map_visible(mode == Mode.MAP)
	equipment_panel.visible = mode == Mode.INVENTORY
	skill_gem_panel.visible = mode == Mode.SKILLS
	character_sheet.visible = mode == Mode.CHARACTER
	shop_panel.visible = mode == Mode.SHOP
	inventory_panel.visible = mode == Mode.INVENTORY or mode == Mode.SKILLS or mode == Mode.SHOP
	hud.visible = mode == Mode.NONE
	orb_hud.visible = mode == Mode.NONE
	objective_label.visible = mode == Mode.NONE
	pickup_list.visible = mode == Mode.NONE
	chest_pointer.visible = mode == Mode.NONE
	if mode != Mode.NONE:
		enemy_info_bar.show_enemy(null)
	if mode == Mode.CHARACTER:
		character_sheet.refresh()  # health/mana change all the time
	if mode == Mode.SKILLS:
		skill_gem_panel.refresh()  # gems may have become ready to level
	info_box.hide_box()
	get_tree().paused = mode != Mode.NONE


## Same key again closes the panel; another key switches to it.
func toggle_mode(new_mode: Mode) -> void:
	set_mode(Mode.NONE if mode == new_mode else new_mode)


func _set_map_visible(show: bool) -> void:
	if show and map_board == null:
		map_board = MapBoard.new()
		map_board.interactive = false
		map_board.background_colour = Color(0.06, 0.05, 0.07, 0.92)
		map_board.hint_text = "Hover a room to see\nits enemies.\n\nM / Esc: close"
		add_child(map_board)
		move_child(map_board, info_box.get_index())  # below the info box and drag preview
	elif not show and map_board != null:
		map_board.queue_free()
		map_board = null


## Opens a shop room's stock (see ShopStock); Esc or "Leave shop" closes it.
func open_shop(offers: Array) -> void:
	shop_panel.open(offers)
	set_mode(Mode.SHOP)


func open_pause_menu() -> void:
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	get_tree().paused = true
	pause_menu.closed.connect(func():
		pause_menu = null
		get_tree().paused = false)


func _unhandled_input(event: InputEvent) -> void:
	if pause_menu != null or end_screen != null or ascendancy_choice != null or SceneTransition.is_busy():
		return  # those menus handle their own keys
	if mode == Mode.SHOP and not event.is_action_pressed("pause"):
		return  # in the shop only Esc (leave) works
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
	elif event.is_action_pressed("open_map") and map_enabled:
		toggle_mode(Mode.MAP)
	elif event.is_action_pressed("life_potion"):
		orb_hud.life_potion.try_drink()
	elif event.is_action_pressed("mana_potion"):
		orb_hud.mana_potion.try_drink()
	elif event.is_action_pressed("pick_up") and mode == Mode.NONE:
		pickup_list.pick_up_nearest()
	else:
		return
	get_viewport().set_input_as_handled()
