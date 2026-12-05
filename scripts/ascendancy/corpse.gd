extends Node2D
class_name Corpse
## What's left of a dead enemy: lies on the ground for LIFETIME seconds and
## fades. Nothing collides with it. Skeletons are raised from corpses and
## Corpse Explosion blows them up.

const LIFETIME := 20.0
const FADE_TIME := 3.0

var max_health := 10.0
var texture: Texture2D
var tint := Color.WHITE
var size := 1.0
var flipped := false
var _age := 0.0


## Leaves a corpse where the enemy died.
static func spawn_from(enemy: Enemy) -> void:
	var world := enemy.get_parent()
	if world == null or enemy.sprite == null:
		return
	var corpse := Corpse.new()
	corpse.max_health = enemy.max_health
	corpse.texture = enemy.sprite.texture
	corpse.tint = enemy.sprite.modulate
	corpse.size = enemy.sprite.scale.x
	corpse.flipped = enemy.sprite.flip_h
	corpse.position = enemy.position
	world.add_child.call_deferred(corpse)


## Up to count corpses within radius of a point, closest first.
static func find_near(tree: SceneTree, at: Vector2, radius: float, count: int = 1) -> Array[Corpse]:
	var found: Array[Corpse] = []
	for node in tree.get_nodes_in_group("corpse"):
		if not node.is_queued_for_deletion() and node.global_position.distance_to(at) <= radius:
			found.append(node)
	found.sort_custom(func(a, b): return a.global_position.distance_to(at) < b.global_position.distance_to(at))
	return found.slice(0, count)


func _ready() -> void:
	add_to_group("corpse")
	z_index = -1  # under everything alive


## Used up (raised or exploded).
func consume() -> void:
	remove_from_group("corpse")
	queue_free()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	modulate.a = clampf((LIFETIME - _age) / FADE_TIME, 0.0, 1.0) * 0.8
	if _age < 0.3:
		queue_redraw()


func _draw() -> void:
	if texture == null:
		return
	# Lying on its side, darker.
	draw_set_transform(Vector2(0, 2), PI / 2.0 if not flipped else -PI / 2.0, Vector2.ONE * size)
	draw_texture(texture, -texture.get_size() / 2.0, tint.darkened(0.45))
