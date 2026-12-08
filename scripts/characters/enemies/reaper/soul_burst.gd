extends Node2D
class_name SoulBurst
## The Reaper's last moment: green soul particles burst up and out of his
## body, fall back down and bounce on the floor around where he stood, then
## settle and fade.

const GRAVITY := 520.0
## How much speed a particle keeps when it bounces (up / sideways).
const BOUNCE := 0.45
const FRICTION := 0.6
const COLOURS := [Color(1, 1, 1), Color(0.75, 1.0, 0.6), Color(0.35, 0.95, 0.4), Color(0.1, 0.6, 0.2)]
## Seconds a particle lies on the floor before it has faded out.
const REST_TIME := 0.9

## Each particle: [position, velocity, floor y, size, colour, bounces, rest time]
var _particles: Array = []


## `at` is where they burst from, `floor_y` the floor (his feet, in world
## coordinates). They land within `spread` pixels above or below it.
static func spawn(world: Node, at: Vector2, floor_y: float, count: int = 90, spread: float = 14.0) -> SoulBurst:
	var burst := SoulBurst.new()
	burst.z_index = 6
	for i in count:
		var speed := randf_range(60.0, 230.0)
		var angle := randf_range(-PI * 0.95, -PI * 0.05)  # mostly upward
		var velocity := Vector2(cos(angle), sin(angle)) * speed
		velocity.x *= 1.3
		var start := at + Vector2(randf_range(-10, 10), randf_range(-14, 14))
		burst._particles.append([start, velocity, floor_y + randf_range(-spread, spread),
				float([1, 1, 2, 2, 3].pick_random()), COLOURS.pick_random(), 0, 0.0])
	world.add_child(burst)
	return burst


func _process(delta: float) -> void:
	var alive := false
	for p in _particles:
		if p[6] >= REST_TIME:
			continue
		alive = true
		if p[5] >= 3:  # settled on the floor: just fades
			p[6] += delta
			continue
		p[1].y += GRAVITY * delta
		p[0] += p[1] * delta
		if p[0].y >= p[2] and p[1].y > 0.0:
			p[0].y = p[2]
			p[1].y = -p[1].y * BOUNCE
			p[1].x *= FRICTION
			p[5] += 1
			if absf(p[1].y) < 25.0:
				p[5] = 3
	if not alive:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for p in _particles:
		var alpha: float = 1.0 - p[6] / REST_TIME
		if alpha <= 0.0:
			continue
		var colour: Color = p[4]
		colour.a = alpha
		var size: float = p[3]
		var at: Vector2 = (p[0] - global_position as Vector2).round()
		draw_rect(Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size), colour)
