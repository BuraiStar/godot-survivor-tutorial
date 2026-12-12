extends Node2D
class_name BloodBurst
## Blood (and bone) bits that fly out of a corpse, fall and bounce on the
## ground, then fade. Faked 3D: each bit has a height above the ground.

const GRAVITY := 260.0
const BOUNCE := 0.38
const LIFETIME := 1.1

var _bits: Array = []  # [ground position, height, velocity (x, y on the ground), up speed, colour, size]
var _age := 0.0


## count bits around at; size scales how far they fly; bones: some are white.
static func spawn(world: Node, at: Vector2, count: int, size: float = 1.0, bones: bool = false) -> BloodBurst:
	var burst := BloodBurst.new()
	burst.position = at
	for i in count:
		var colour := Color(0.65, 0.05, 0.05).lerp(Color(0.9, 0.15, 0.1), randf())
		if bones and i % 3 == 0:
			colour = Color(0.9, 0.88, 0.8)
		var ground_velocity := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(20.0, 70.0) * size
		burst._bits.append([Vector2(randf_range(-3, 3), randf_range(-2, 2)), randf_range(2.0, 6.0),
			ground_velocity, randf_range(60.0, 130.0), colour, randf_range(1.0, 2.2)])
	world.add_child(burst)
	return burst


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	for bit in _bits:
		if bit[1] > 0.0 or bit[3] > 0.0:
			bit[0] += bit[2] * delta
			bit[3] -= GRAVITY * delta
			bit[1] += bit[3] * delta
			if bit[1] <= 0.0:
				bit[1] = 0.0
				if absf(bit[3]) > 25.0:
					bit[3] = -bit[3] * BOUNCE  # bounce
					bit[2] *= 0.6
				else:
					bit[3] = 0.0  # landed: becomes a splat
					bit[2] = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var alpha := clampf((LIFETIME - _age) / 0.4, 0.0, 1.0)
	for bit in _bits:
		var ground: Vector2 = bit[0]
		var bit_size: float = bit[5]
		var colour: Color = bit[4]
		if bit[1] <= 0.0 and bit[3] == 0.0:
			draw_rect(Rect2(ground - Vector2(bit_size, bit_size * 0.5), Vector2(bit_size * 2.0, bit_size)), Color(colour.darkened(0.3), alpha * 0.8))
		else:
			draw_circle(ground + Vector2(0, 1), bit_size * 0.6, Color(0, 0, 0, 0.25 * alpha))  # its shadow
			draw_rect(Rect2(ground - Vector2(bit_size, bit_size) * 0.5 - Vector2(0, bit[1]), Vector2(bit_size, bit_size)), Color(colour, alpha))
