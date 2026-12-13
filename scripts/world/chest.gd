extends Node2D
class_name Chest
## A treasure chest. Walk up to it and it opens, spilling gold and items
## (see LootTable.roll_chest: more items and much better rarity than enemy
## drops). Placed in fight rooms (Game) and sometimes dropped by rare and
## unique enemies instead of their normal loot.

const OPEN_RADIUS := 18.0
## Gold in a chest on floor 1; +25% per floor.
const BASE_GOLD := Vector2i(15, 35)

var floor_number := 1
var gold_multiplier := 1.0
var opened := false

var _lid_angle := 0.0
var _glow := 0.0


func _ready() -> void:
	add_to_group("chest")
	z_index = -1


func _physics_process(delta: float) -> void:
	_glow += delta
	queue_redraw()
	if opened:
		return
	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player != null and player.health > 0.0 \
			and global_position.distance_to(player.global_position) <= OPEN_RADIUS:
		open(player)


func open(player: BaseCharacter) -> void:
	if opened:
		return
	opened = true
	Sfx.play_at("chest_open", global_position, -2.0)
	var tween := create_tween()
	tween.tween_property(self, "_lid_angle", -1.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_spill.bind(player))
	tween.tween_interval(6.0)
	tween.tween_property(self, "modulate:a", 0.0, 1.0)
	tween.tween_callback(queue_free)


## Throws the loot out in a ring around the chest.
func _spill(player: BaseCharacter) -> void:
	var world := get_parent()
	if world == null:
		return
	var items := LootTable.roll_chest(player, floor_number)
	var count := items.size() + 1
	for i in count:
		var angle := -PI / 2.0 + TAU * i / count
		var spot := position + Vector2.RIGHT.rotated(angle) * 34.0
		if Arena.current != null:
			spot = Arena.current.find_open_spot(spot, 4.0)
		if i == 0:
			var gold := GoldPickup.new()
			var base := randi_range(BASE_GOLD.x, BASE_GOLD.y) * (1.0 + 0.25 * (floor_number - 1))
			gold.amount = maxi(roundi(base * gold_multiplier), 1)
			gold.position = spot
			world.add_child(gold)
		else:
			var pickup := ItemPickup.new()
			pickup.item = items[i - 1]
			pickup.position = spot
			world.add_child(pickup)


func _draw() -> void:
	var body := Rect2(-7, -3, 14, 8)
	if not opened:
		# Soft pulsing glow so chests are easy to spot.
		draw_circle(Vector2(0, 1), 11.0 + sin(_glow * 3.0), Color(1.0, 0.8, 0.3, 0.12))
	draw_rect(body, Color(0.45, 0.27, 0.12))
	draw_rect(Rect2(-7, 0, 14, 1), Color(0.85, 0.65, 0.2))  # gold band
	draw_rect(body, Color(0.2, 0.12, 0.05), false, 1.0)
	# The lid: on top when closed, swung up behind the chest when open.
	var t := clampf(-_lid_angle / 1.9, 0.0, 1.0)
	var lid := Rect2(-7, -7 - 4.0 * t, 14, 4)
	draw_rect(lid, Color(0.55, 0.33, 0.15).darkened(0.3 * t))
	draw_rect(lid, Color(0.2, 0.12, 0.05), false, 1.0)
	if t < 0.5:
		draw_rect(Rect2(-1, -5, 2, 2), Color(0.95, 0.8, 0.3))  # lock
	if opened and _lid_angle < -0.5:
		draw_rect(Rect2(-6, -3, 12, 2), Color(1.0, 0.85, 0.35, 0.8))  # treasure glint
