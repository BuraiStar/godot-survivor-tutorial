extends Node2D
class_name FreezeShell
## A block of ice round a frozen character. Cracks spread through it as the
## freeze runs out, it shakes in the last part (breaking out), then it
## shatters into shards. Freed when the character thaws or dies.

const ICE := Color(0.62, 0.86, 1.0, 0.38)
const ICE_EDGE := Color(0.85, 0.96, 1.0, 0.9)
const ICE_DARK := Color(0.3, 0.55, 0.85, 0.55)
const CRACK := Color(1.0, 1.0, 1.0, 0.85)
const CRACKS := 7
## The last part of the freeze (share of it) shakes.
const SHAKE_FROM := 0.65

var character: BaseCharacter
var _box := Rect2()
var _outline := PackedVector2Array()
var _cracks: Array[PackedVector2Array] = []
var _material: CanvasItemMaterial


## Puts (or renews) the ice on character.
static func attach(character_: BaseCharacter) -> void:
	for child in character_.get_children():
		if child is FreezeShell:
			child.queue_free()
	var shell := FreezeShell.new()
	shell.character = character_
	character_.add_child(shell)


func _ready() -> void:
	_box = _body_rect().grow(2.0)
	# A chunky block with cut corners and an uneven top (pixel facets).
	var b := _box
	var cut := minf(b.size.x, b.size.y) * 0.22
	_outline = PackedVector2Array([
		Vector2(b.position.x + cut, b.position.y),
		Vector2(b.position.x + b.size.x * 0.55, b.position.y - 2),
		Vector2(b.end.x - cut, b.position.y + 1),
		Vector2(b.end.x, b.position.y + cut),
		Vector2(b.end.x + 1, b.end.y - cut),
		Vector2(b.end.x - cut * 0.6, b.end.y),
		Vector2(b.position.x + cut * 0.6, b.end.y),
		Vector2(b.position.x - 1, b.end.y - cut),
		Vector2(b.position.x, b.position.y + cut),
	])
	for i in _outline.size():
		_outline[i] = _outline[i].round()
	# Cracks: jagged lines from the rim towards the middle, shown one by one.
	for i in CRACKS:
		var start := _outline[randi() % _outline.size()].lerp(_outline[(randi() + 1) % _outline.size()], randf())
		var line := PackedVector2Array([start.round()])
		var point := start
		var towards := (b.get_center() - start).normalized()
		for step in randi_range(3, 5):
			towards = towards.rotated(randf_range(-0.7, 0.7))
			point += towards * randf_range(3.0, 6.0)
			if not b.grow(-1).has_point(point):
				break
			line.append(point.round())
		if line.size() > 1:
			_cracks.append(line)
	_material = CanvasItemMaterial.new()
	_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # ice catches the eye in the dark
	material = _material


## Where the character's art is (its sprite's drawn pixels, or a box).
func _body_rect() -> Rect2:
	var sprite := character.sprite
	if sprite == null or sprite.texture == null:
		return Rect2(-8, -20, 16, 24)
	var rect := sprite.get_rect()
	var used := Rect2i(BaseCharacter._visible_rect(sprite.texture))  # read back once per texture
	if true:
		if used.size.x > 0:
			var frame_size := sprite.texture.get_size()
			# Flipped art: mirror the used part.
			var x := float(used.position.x)
			if sprite.flip_h:
				x = frame_size.x - used.end.x
			rect = Rect2(rect.position + Vector2(x, used.position.y), Vector2(used.size))
	return Rect2(sprite.position + rect.position * sprite.scale, rect.size * sprite.scale).abs()


func _process(_delta: float) -> void:
	if not is_instance_valid(character) or character.health <= 0.0 or not character.is_frozen():
		_shatter()
		return
	var progress := 1.0 - character.frozen_time / maxf(character.frozen_total, 0.01)
	position = Vector2.ZERO
	if progress > SHAKE_FROM:
		var strength := (progress - SHAKE_FROM) / (1.0 - SHAKE_FROM)
		position.x = roundf(sin(Time.get_ticks_msec() * 0.06) * (0.5 + 1.5 * strength))
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(character):
		return
	var progress := 1.0 - character.frozen_time / maxf(character.frozen_total, 0.01)
	draw_colored_polygon(_outline, ICE)
	# Darker lower half, lighter facets up top.
	var b := _box
	draw_rect(Rect2(b.position.x + 1, b.get_center().y, b.size.x - 2, b.size.y / 2.0 - 1), Color(ICE_DARK, 0.25))
	draw_line(Vector2(b.position.x + 2, b.position.y + 3), Vector2(b.position.x + 2, b.end.y - 4), Color(1, 1, 1, 0.5), 1.0)
	draw_line(Vector2(b.position.x + 4, b.position.y + 2), Vector2(b.position.x + 4, b.position.y + b.size.y * 0.35), Color(1, 1, 1, 0.35), 1.0)
	var closed := _outline.duplicate()
	closed.append(_outline[0])
	draw_polyline(closed, ICE_EDGE, 1.0)
	# Cracks spread as it breaks free.
	var shown := int(ceilf(progress * 1.25 * _cracks.size()))
	for i in mini(shown, _cracks.size()):
		draw_polyline(_cracks[i], CRACK, 1.0)


## Bursts into ice shards and goes.
func _shatter() -> void:
	set_process(false)
	if is_instance_valid(character) and character.get_parent() != null:
		IceShards.spawn(character.get_parent(), character.global_position + _box.get_center(), _box.size)
	queue_free()


## The ice block's shards flying out and falling.
class IceShards extends Node2D:
	const LIFE := 0.55
	var _shards := []  # [position, velocity, size, spin]
	var _time := 0.0

	static func spawn(world: Node, at: Vector2, size: Vector2) -> void:
		var shards := IceShards.new()
		shards.global_position = at
		shards.z_index = 2
		var count := clampi(int(size.x * size.y / 40.0), 8, 22)
		for i in count:
			var direction := Vector2.RIGHT.rotated(randf() * TAU)
			shards._shards.append([direction * Vector2(size.x, size.y) * 0.3, direction * randf_range(30, 80) + Vector2(0, -40),
				randf_range(1.5, 3.5), randf_range(-8, 8)])
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		shards.material = mat
		world.add_child(shards)

	func _process(delta: float) -> void:
		_time += delta
		if _time >= LIFE:
			queue_free()
			return
		for shard in _shards:
			shard[1].y += 260.0 * delta
			shard[0] += shard[1] * delta
		queue_redraw()

	func _draw() -> void:
		var a := 1.0 - _time / LIFE
		for shard in _shards:
			var p: Vector2 = shard[0]
			var r: float = shard[2]
			var angle: float = shard[3] * _time
			var tri := PackedVector2Array([p + Vector2(r, 0).rotated(angle), p + Vector2(-r * 0.6, r * 0.7).rotated(angle), p + Vector2(-r * 0.5, -r * 0.8).rotated(angle)])
			draw_colored_polygon(tri, Color(ICE_EDGE, a))
