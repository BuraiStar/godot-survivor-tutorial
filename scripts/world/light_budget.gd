extends Node
class_name LightBudget
## Lights only the torches nearest the player (see Lighting.MAX_TORCHES),
## re-checked a few times a second. The others keep their flame but no
## light, so the room never has more lights than Godot can draw.

const CHECK_TIME := 0.15
var _left := 0.0


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = CHECK_TIME
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var torches := get_tree().get_nodes_in_group("torch")
	if player == null:
		return
	var near: Array = []
	for torch in torches:
		var distance: float = torch.global_position.distance_to(player.global_position)
		if distance <= Lighting.TORCH_RANGE:
			near.append([distance, torch])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var chosen := {}
	for i in mini(near.size(), Lighting.MAX_TORCHES):
		chosen[near[i][1]] = true
	# Turn off the ones not wanted (they fade out, still using a light).
	var on := 0
	for torch in torches:
		if not chosen.has(torch):
			torch.lit = false
		if torch.is_light_on() or torch.lit:
			on += 1
	# Turn on wanted ones only while there's room, nearest first: a hard cap
	# that counts the ones still fading out.
	for i in mini(near.size(), Lighting.MAX_TORCHES):
		var torch: Torch = near[i][1]
		if torch.lit:
			continue
		if on >= Lighting.MAX_TORCH_LIGHTS:
			break
		torch.lit = true
		on += 1
