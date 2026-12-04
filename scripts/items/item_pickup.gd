extends Node2D
class_name ItemPickup
## An item lying on the floor (enemy loot, or dropped because the inventory was full).
## Walk over it to pick it up once you have room. Whatever is left when the
## room is cleared goes with you (see Game._complete_room).

const PICKUP_RADIUS := 10.0

var item: Item

var _label: Label


func _ready() -> void:
	add_to_group("item_pickup")
	z_index = -1
	_label = Label.new()
	_label.text = item.get_display_name()
	_label.modulate = Item.rarity_colour(item.rarity)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 2)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.position = Vector2(-40, -16)
	_label.size = Vector2(80, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player == null or player.health <= 0.0 or player.inventory == null:
		return
	if global_position.distance_to(player.global_position) <= PICKUP_RADIUS \
			and player.inventory.add_item(item):
		queue_free()


func _draw() -> void:
	draw_rect(Rect2(-4, -4, 8, 8), ItemSlotUI.color_for(item.item_type))
	draw_rect(Rect2(-4, -4, 8, 8), Item.rarity_colour(item.rarity), false, 1.0)
