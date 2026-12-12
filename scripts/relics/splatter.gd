extends Node2D
class_name Splatter
## Little bits flying off a hit: blood drops (Vial of Gore) or confetti
## (Party Popper). They arc out, fall, land and fade.

enum Kind { BLOOD, CONFETTI }

const GRAVITY := 300.0
const CONFETTI_COLOURS := [Color(1, 0.3, 0.4), Color(0.3, 0.8, 1), Color(1, 0.9, 0.3), Color(0.5, 1, 0.5), Color(0.9, 0.5, 1)]

var kind := Kind.BLOOD
var _bits := []  # [position, velocity, colour, landed_y]
var _age := 0.0
var _lifetime := 1.2


static func spawn(parent: Node, at: Vector2, kind_: Kind) -> void:
	var splatter := Splatter.new()
	splatter.kind = kind_
	splatter.position = at
	splatter.z_index = 5
	parent.add_child.call_deferred(splatter)


func _ready() -> void:
	var count := 5 if kind == Kind.BLOOD else 16
	_lifetime = 1.4 if kind == Kind.BLOOD else 1.6
	for i in count:
		var speed := randf_range(30, 70) if kind == Kind.BLOOD else randf_range(50, 120)
		var velocity := Vector2.UP.rotated(randf_range(-1.2, 1.2)) * speed
		var colour: Color = Color(randf_range(0.55, 0.85), 0.02, 0.04) if kind == Kind.BLOOD else CONFETTI_COLOURS.pick_random()
		_bits.append([Vector2.ZERO, velocity, colour, randf_range(2, 8)])


func _process(delta: float) -> void:
	_age += delta
	for bit in _bits:
		if bit[0].y < bit[3] or bit[1].y < 0.0:  # still in the air
			bit[1].y += GRAVITY * delta
			bit[0] += bit[1] * delta
		else:
			bit[1] = Vector2.ZERO
	modulate.a = clampf(2.0 * (1.0 - _age / _lifetime), 0.0, 1.0)
	queue_redraw()
	if _age >= _lifetime:
		queue_free()


func _draw() -> void:
	for bit in _bits:
		if kind == Kind.BLOOD:
			var landed: bool = bit[1] == Vector2.ZERO
			draw_circle(bit[0], 1.4 if landed else 1.0, bit[2])
		else:
			draw_rect(Rect2(bit[0] - Vector2(1, 0.5), Vector2(2, 1.5)), bit[2])
