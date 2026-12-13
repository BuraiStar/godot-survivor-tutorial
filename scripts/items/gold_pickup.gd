extends Node2D
class_name GoldPickup
## Gold dropped by an enemy. Flies to the player when they get close and is
## added to their gold (gold doesn't take an inventory slot).

## Starts flying to the player inside this distance...
const MAGNET_RADIUS := 50.0
## ...and is picked up inside this one.
const PICKUP_RADIUS := 8.0
const FLY_SPEED := 220.0

var amount: int = 1

var _flying := false


func _ready() -> void:
	add_to_group("gold_pickup")
	z_index = -1  # under characters


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as BaseCharacter
	if player == null or player.health <= 0.0:
		return
	var distance := global_position.distance_to(player.global_position)
	if distance <= PICKUP_RADIUS:
		collect(player)
	elif _flying or distance <= MAGNET_RADIUS:
		_flying = true
		global_position = global_position.move_toward(player.global_position, FLY_SPEED * delta)


func collect(player: BaseCharacter) -> void:
	player.add_gold(roundi(amount * player.gold_find))
	Sfx.play("coin", -8.0, 0.05, 0.06)
	queue_free()


func _draw() -> void:
	# Bigger piles for more gold.
	var coins := clampi(1 + amount / 10, 1, 4)
	for i in coins:
		var offset := Vector2((i - (coins - 1) / 2.0) * 3.0, -i % 2)
		draw_circle(offset, 2.5, Color(0.55, 0.4, 0.05))
		draw_circle(offset + Vector2(-0.4, -0.4), 1.8, Color(1.0, 0.82, 0.25))
