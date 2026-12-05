extends Node2D
class_name Corpse
## What's left of a dead enemy: lies on the ground for LIFETIME seconds,
## then quickly melts into the ground. Nothing collides with it. Skeletons
## are raised from corpses (blood and bones burst out) and Corpse Explosion
## blows them up (blood and a blast).

const LIFETIME := 20.0
## The last MELT_TIME seconds: it sinks and spreads into a dark puddle.
const MELT_TIME := 1.2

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


## Used up. how: "raise" (a minion climbs out: blood and bone bits fly)
## or "explode" (blown apart: lots of blood).
func consume(how: String = "raise") -> void:
	remove_from_group("corpse")
	if get_parent() != null:
		if how == "explode":
			BloodBurst.spawn(get_parent(), global_position, 22, size, false)
		else:
			BloodBurst.spawn(get_parent(), global_position, 12, size, true)
	queue_free()


func _is_melting() -> bool:
	return _age >= LIFETIME - MELT_TIME


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	modulate.a = 0.85
	if _age < 0.3 or _is_melting():
		queue_redraw()


func _draw() -> void:
	if texture == null:
		return
	var melt := clampf((_age - (LIFETIME - MELT_TIME)) / MELT_TIME, 0.0, 1.0)
	var ground := 2.0 + texture.get_size().x * size * 0.5  # bottom edge when lying down
	if melt > 0.0:
		# A dark puddle spreads under it, then soaks away at the very end.
		var puddle := texture.get_size().y * size * (0.45 + 0.35 * melt)
		var puddle_alpha := 0.45 * (1.0 - maxf(melt - 0.7, 0.0) / 0.3)
		draw_set_transform(Vector2(0, ground - 2.0), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, puddle, Color(tint.darkened(0.8), puddle_alpha))
	# Lying on its side, darker; melting squashes it down into the ground
	# (anchored at its bottom edge) and spreads it out.
	var squash := 1.0 - melt
	var spread := 1.0 + 0.5 * melt
	var colour := tint.darkened(0.45 + 0.35 * melt)
	colour.a *= 1.0 - melt * melt
	var y := ground - (ground - 2.0) * squash
	draw_set_transform(Vector2(0, y), PI / 2.0 if not flipped else -PI / 2.0,
		Vector2(size * squash, size * spread))
	draw_texture(texture, -texture.get_size() / 2.0, colour)
