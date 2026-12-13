extends Node2D
class_name ItemPickup
## An item lying on the floor: enemy loot, chest loot, or something you threw
## away. With "Auto pick up items" on (Options, on by default) walking over it
## picks it up; otherwise use the list next to you (PickupList) or press F.
## Items you threw away can't be picked up for pickup_delay seconds.
## Whatever is left when you leave the room is lost.

const PICKUP_RADIUS := 10.0

var item: Item
## Seconds until it can be picked up (counts down).
var pickup_delay := 0.0

var _label: Label


func _ready() -> void:
	add_to_group("item_pickup")
	z_index = -1
	_label = Label.new()
	_label.modulate = Item.rarity_colour(item.rarity)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 2)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.position = Vector2(-40, -16)
	_label.size = Vector2(80, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_update_label()


func can_pick_up() -> bool:
	return pickup_delay <= 0.0


## Puts it in the player's inventory. False if it's still locked or there's no room.
func pick_up(player: BaseCharacter) -> bool:
	if not can_pick_up() or is_queued_for_deletion() or not player.inventory.add_item(item):
		return false
	Sfx.play("gem_pickup" if item is SkillGem else "item_pickup", -5.0)
	queue_free()
	return true


func _physics_process(delta: float) -> void:
	if pickup_delay > 0.0:
		var shown_before := ceili(pickup_delay)
		pickup_delay -= delta
		if ceili(pickup_delay) != shown_before:
			_update_label()
		return
	if not GameSettings.auto_pickup:
		return
	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player == null or player.health <= 0.0 or player.inventory == null:
		return
	if global_position.distance_to(player.global_position) <= PICKUP_RADIUS:
		pick_up(player)


func _update_label() -> void:
	_label.text = item.get_display_name()
	if not can_pick_up():
		_label.text += " (%ds)" % ceili(pickup_delay)
	_label.self_modulate.a = 1.0 if can_pick_up() else 0.6
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-4, -4, 8, 8), ItemSlotUI.color_for(item.item_type))
	draw_rect(Rect2(-4, -4, 8, 8), Item.rarity_colour(item.rarity), false, 1.0)
