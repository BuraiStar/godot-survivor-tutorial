extends Control
## The floor map between rooms (see MapBoard). Click a highlighted room to
## enter it; hover any room to see its enemies. I / O / C still open the panels.

var _board: MapBoard
var _event_popup: Control
var _ui: GameUI


func _ready() -> void:
	if not RunState.is_running():
		RunState.start_run(1)  # launched map.tscn directly from the editor
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_board = MapBoard.new()
	_board.hint_text = "Hover a room to see\nits enemies. Click a\nhighlighted room to\nenter it.\n\nI / O / C: inventory,\ngems, character\n\nSeed: %s" % RunState.seed_text
	_board.room_pressed.connect(_on_room_pressed)
	add_child(_board)

	_ui = GameUI.new()
	_ui.map_enabled = false  # this screen already is the map
	add_child(_ui)
	_ui.setup(RunState.player)
	if RunState.pending_room != null:
		_open_pending_room()


## Came through a portal to an event or shop: open it once the fade is done.
func _open_pending_room() -> void:
	var room := RunState.pending_room
	RunState.pending_room = null
	while SceneTransition.is_busy():
		await get_tree().process_frame
	_on_room_pressed(room)


func _on_room_pressed(room: MapNode) -> void:
	# Back into the shop you're standing in: same stock, nothing restocked.
	if room == RunState.current_node and room.type == MapNode.RoomType.SHOP:
		if _event_popup == null and not SceneTransition.is_busy():
			_ui.open_shop(room.shop_offers)
		return
	if not RunState.is_available(room) or SceneTransition.is_busy() or _event_popup != null:
		return
	RunState.enter_node(room)
	if room.type == MapNode.RoomType.EVENT:
		RunState.reseed_room(room, "event")
		_open_event()
	elif room.type == MapNode.RoomType.SHOP:
		if room.shop_offers.is_empty():
			RunState.reseed_room(room, "shop")
			room.shop_offers = ShopStock.generate(RunState.player, room.get_floor())
		_board.refresh()  # you're in the shop room now: the next rooms light up
		_ui.open_shop(room.shop_offers)
	else:
		SceneTransition.change_scene(RunState.GAME_SCENE)


# --- Events (no fight; something happens and you go back to the map) -------

func _open_event() -> void:
	var player := RunState.player
	var title: String
	var text: String
	match randi() % 3:
		0:
			title = "Healing Spring"
			text = "You drink from a clear spring.\nHealth and mana fully restored."
			player.heal(player.max_health)
			player.restore_mana(player.max_mana)
		1:
			var item := ShopStock.random_gear(player, RunState.get_floor())
			title = "Abandoned Cache"
			if player.inventory.add_item(item):
				text = "You find: %s" % item.get_display_name()
			else:
				text = "You find %s, but your inventory is full." % item.get_display_name()
		2:
			title = "Ancient Shrine"
			text = "The shrine empowers you.\n+10% damage for the rest of the run."
			player.damage_multiplier *= 1.1

	_event_popup = Control.new()
	add_child(_event_popup)
	var box := MenuHelpers.build_centered_menu(_event_popup, title)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	MenuHelpers.add_button(box, "Continue", _close_event)


func _close_event() -> void:
	_event_popup.queue_free()
	_event_popup = null
	_board.refresh()
