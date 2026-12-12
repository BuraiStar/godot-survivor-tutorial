extends Node2D
class_name FetchPet
## The Fetching Pup relic: follows you around and runs to items and gold
## near you to pick them up for you (items only if you have room and they
## aren't ones you threw away recently).

const FETCH_RADIUS := 150.0
const SPEED := 150.0
const FOLLOW_OFFSET := Vector2(-14, 6)

var owner_character: BaseCharacter
var _target: Node2D
var _time := 0.0
var _facing := 1.0


func _ready() -> void:
	top_level = true  # moves on its own, not glued to you
	z_index = 0
	global_position = owner_character.global_position + FOLLOW_OFFSET


func _physics_process(delta: float) -> void:
	_time += delta
	var owner_pos := owner_character.global_position
	# Back in a new room: catch up instantly.
	if global_position.distance_to(owner_pos) > 400.0:
		global_position = owner_pos + FOLLOW_OFFSET
	if not is_instance_valid(_target) or _target.is_queued_for_deletion() or not _wants(_target):
		_target = _find_target()
	var goal := _target.global_position if _target != null else owner_pos + FOLLOW_OFFSET * Vector2(_facing * -1.0, 1.0)
	var step := SPEED * delta
	var before := global_position
	if global_position.distance_to(goal) > 2.0:
		global_position = global_position.move_toward(goal, step)
	if absf(global_position.x - before.x) > 0.01:
		_facing = signf(global_position.x - before.x)
	if _target != null and global_position.distance_to(_target.global_position) < 4.0:
		_fetch(_target)
		_target = null
	queue_redraw()


func _wants(node: Node2D) -> bool:
	if node.global_position.distance_to(owner_character.global_position) > FETCH_RADIUS:
		return false
	if node is ItemPickup:
		return node.can_pick_up() and not owner_character.inventory.is_full()
	return node is GoldPickup


func _find_target() -> Node2D:
	var best: Node2D = null
	var best_distance := INF
	for group in ["gold_pickup", "item_pickup"]:
		for node in get_tree().get_nodes_in_group(group):
			if not node.is_queued_for_deletion() and _wants(node):
				var distance := global_position.distance_to(node.global_position)
				if distance < best_distance:
					best = node
					best_distance = distance
	return best


func _fetch(node: Node2D) -> void:
	if node is GoldPickup:
		node.collect(owner_character)
	elif node is ItemPickup:
		node.pick_up(owner_character)


func _draw() -> void:
	# A tiny brown dog: body, head, ear, legs and a wagging tail.
	var f := _facing
	var running := _target != null
	var hop := -absf(sin(_time * 14.0)) * 1.5 if running else 0.0
	var brown := Color(0.62, 0.42, 0.25)
	draw_circle(Vector2(0, 7), 3.0, Color(0, 0, 0, 0.25))  # shadow
	var body := Vector2(0, 2 + hop)
	draw_rect(Rect2(body + Vector2(-4, -2), Vector2(8, 4)), brown)
	draw_rect(Rect2(body + Vector2(-3, 2), Vector2(1, 2)), brown.darkened(0.3))
	draw_rect(Rect2(body + Vector2(2, 2), Vector2(1, 2)), brown.darkened(0.3))
	var head := body + Vector2(4.5 * f, -2.5)
	draw_circle(head, 2.5, brown.lightened(0.1))
	draw_rect(Rect2(head + Vector2(-1.5 * f - 0.5, -3), Vector2(1, 2)), brown.darkened(0.4))  # ear
	draw_circle(head + Vector2(1.0 * f, -0.5), 0.5, Color.BLACK)  # eye
	var wag := sin(_time * 18.0) * 0.8
	draw_line(body + Vector2(-4 * f, -1), body + Vector2(-6.5 * f, -3 + wag), brown, 1.0)
