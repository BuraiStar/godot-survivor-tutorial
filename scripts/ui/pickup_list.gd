extends VBoxContainer
class_name PickupList
## Lists the items on the floor near you, each with a "Take" button, so you
## can see what's there and choose what to pick up. Hover a row for the
## item's details. F picks up the nearest item.
## (With auto pickup on, walking over items still picks them up.)

## How close (pixels) items must be to be listed.
const NEAR_RADIUS := 40.0
const MAX_ROWS := 5

var player: BaseCharacter
var info_box: ItemInfoBox
var _signature := ""


func setup(player_: BaseCharacter, info_box_: ItemInfoBox) -> void:
	player = player_
	info_box = info_box_
	add_theme_constant_override("separation", 1)
	# Bottom middle, above the experience bar, growing upwards.
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_bottom = -24
	offset_top = -24
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func get_nearby() -> Array:
	var nearby := []
	if player == null or not player.is_inside_tree():
		return nearby
	for pickup in get_tree().get_nodes_in_group("item_pickup"):
		if not pickup.is_queued_for_deletion() \
				and pickup.global_position.distance_to(player.global_position) <= NEAR_RADIUS:
			nearby.append(pickup)
	nearby.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) \
		< b.global_position.distance_squared_to(player.global_position))
	return nearby.slice(0, MAX_ROWS)


## Picks up the nearest item that can be picked up (the F key).
func pick_up_nearest() -> void:
	for pickup in get_nearby():
		if pickup.pick_up(player):
			return


func _process(_delta: float) -> void:
	var nearby := get_nearby() if is_visible_in_tree() else []
	var parts := []
	for pickup in nearby:
		parts.append("%d:%d" % [pickup.get_instance_id(), ceili(maxf(pickup.pickup_delay, 0.0))])
	var signature := ",".join(parts)
	if signature != _signature:
		_signature = signature
		_rebuild(nearby)


func _rebuild(nearby: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	info_box.hide_for(self)
	for pickup in nearby:
		add_child(_make_row(pickup))


func _make_row(pickup: ItemPickup) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var take := Button.new()
	take.focus_mode = Control.FOCUS_NONE
	take.add_theme_font_size_override("font_size", 8)
	take.custom_minimum_size = Vector2(30, 0)
	if pickup.can_pick_up():
		take.text = "Take"
		take.pressed.connect(func():
			if is_instance_valid(pickup) and not pickup.pick_up(player):
				info_box.hide_for(self)
				get_tree().call_group("game_ui", "show_banner", "Inventory full", 1.0))
	else:
		take.text = "%ds" % ceili(pickup.pickup_delay)
		take.disabled = true
		take.tooltip_text = "You threw this away recently."
	row.add_child(take)

	var label := Label.new()
	label.text = pickup.item.get_display_name()
	label.modulate = Item.rarity_colour(pickup.item.rarity)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	for control in [take, label]:
		control.mouse_entered.connect(func():
			if is_instance_valid(pickup):
				info_box.show_item(pickup.item, player, self))
		control.mouse_exited.connect(func(): info_box.hide_for(self))
	return row
