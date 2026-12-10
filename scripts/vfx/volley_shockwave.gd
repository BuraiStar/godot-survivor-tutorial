extends Node2D
class_name VolleyShockwave
## The Ranger's release burst (her volley cast animations), drawn in the
## sprite's own pixels so it lines up with the frame:
##   - the arrow shoots off along its aim with fading afterimages and a
##     bright streak that lingers a moment;
##   - a ring forms around the arrow and runs back down the arrow's line
##     through her body to the ground, widening (tilted square to the shot
##     until it lands), with an echo ring a frame behind; on the ground it
##     spreads out with speed lines and fades.
## Two of these are spawned: the back half of each ring (behind her) and
## the front half plus the arrow (over her).
## The cape/hair flutter is baked into the animation frames themselves.

## The effect steps with the cast animation: spawn() passes its frame rate.
var fps := 22.0
const FRAMES := 7
const RING_RX := [7.0, 10.0, 13.0, 16.0, 20.0, 30.0, 40.0]
const RING_ALPHA := [1.0, 1.0, 0.96, 0.96, 1.0, 0.67, 0.27]
const RING_THICK := [2.0, 2.0, 2.0, 2.0, 3.0, 2.0, 1.0]
## Frames the ring takes from the arrow to the ground.
const STEPS := 4
const SHAFT := Color8(98, 64, 48)
const HEAD := Color8(200, 200, 210)
const FLETCH := Color8(70, 140, 80)
const STREAK := Color8(235, 245, 255)
const ECHO := Color8(205, 235, 255)

var front := true
## From the tag's "fx" data, in the sheet cell's pixels.
var nock := Vector2.ZERO
var tip := Vector2.ZERO
var ground := 48.0
var cell := 64.0
var _time := 0.0


## sprite: the hero's Sprite2D (position, scale and flip are copied).
## frame_rate: the cast animation's current frames per second.
static func spawn(world: Node, sprite: Sprite2D, fx: Dictionary, frame_rate := 22.0) -> void:
	for is_front in [false, true]:
		var wave := VolleyShockwave.new()
		wave.front = is_front
		wave.fps = frame_rate
		wave.nock = Vector2(fx["nock"][0], fx["nock"][1])
		wave.tip = Vector2(fx["tip"][0], fx["tip"][1])
		wave.ground = float(fx["ground"])
		if sprite.texture != null:
			wave.cell = sprite.texture.get_size().x
		wave.global_position = sprite.global_position
		var s := sprite.global_scale
		wave.scale = Vector2(-s.x if sprite.flip_h else s.x, s.y)
		wave.z_index = 5 if is_front else -1
		world.add_child(wave)


func _process(delta: float) -> void:
	_time += delta
	if int(_time * fps) >= FRAMES:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var f := int(_time * fps)
	var centre := Vector2.ONE * cell / 2.0
	draw_set_transform(-centre)  # draw in the cell's pixels
	var aim := tip - nock
	var length := aim.length()
	var d := aim / length
	# The arrow and its streak.
	if f < 4:
		var head := nock + d * (length + 10.0 + 24.0 * f)
		var end := head if f == 0 else nock + d * 400.0
		var a0: float = [1.0, 0.78, 0.47, 0.2][f]
		var side := Vector2(-d.y, d.x)
		if front:
			_trail(nock, end, a0)
			if f < 2:
				for ghost in [[16.0, 0.27, 0.9], [10.0, 0.5, 0.7], [5.0, 0.75, 0.45], [0.0, 1.0, 0.0]]:
					_arrow(head - d * ghost[0], d, ghost[1], ghost[2])
		else:
			_trail(nock + side, end + side, a0 * 0.45)
			_trail(nock - side, end - side, a0 * 0.45)
	# The ring, from the arrow down its line to the ground.
	var start := nock + d * (length + 10.0)
	var rot := atan2(d.x, -d.y)
	var spot := _ring_spot(f, start, d)
	var rx: float = RING_RX[f]
	var alpha: float = RING_ALPHA[f]
	_ring(spot, rx, rx * 0.33, RING_THICK[f], Color(1, 1, 1, alpha), 1 if f < STEPS else 2, 7 + f,
			rot if f < STEPS else 0.0)
	if f >= 1:
		var back := _ring_spot(f - 1, start, d)
		var rx2: float = RING_RX[f - 1] * 0.85
		_ring(back, rx2, rx2 * 0.33, 1.0, Color(ECHO, alpha * 0.55), 3, 13 + f, rot if f - 1 < STEPS else 0.0)
	if f >= STEPS and front:
		_speed_lines(spot, rx * 0.9, rx * 1.4, alpha, f)


## Where the ring is on frame f: back along the arrow's line, from the arrow
## (f = 0) to the ground (f = STEPS), then it stays.
func _ring_spot(f: int, start: Vector2, d: Vector2) -> Vector2:
	var t := minf(f, STEPS) / float(STEPS)
	var y := start.y + (ground - start.y) * t
	var x := start.x + (y - start.y) * (d.x / d.y)
	return Vector2(x, y)


func _px(at: Vector2, colour: Color) -> void:
	draw_rect(Rect2(at.round(), Vector2.ONE), colour)


## A flattened ring (rotated by rot), with a few gaps. Only the half on this
## node's side (front = the lower half, nearer the viewer).
func _ring(c: Vector2, rx: float, ry: float, thick: float, colour: Color, gaps: int, seed_: int, rot: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var holes := []
	for i in gaps:
		holes.append(Vector2(rng.randf_range(0.0, TAU), rng.randf_range(0.15, 0.45)))
	var n := int(TAU * rx * 2.0) + 8
	for i in n:
		var a := TAU * i / n
		var in_hole := false
		for h in holes:
			if absf(wrapf(a - h.x, -PI, PI)) < h.y / 2.0:
				in_hole = true
				break
		if in_hole or (sin(a) > 0.0) != front:
			continue
		var t := thick * (0.6 + 0.4 * absf(sin(a))) if front else maxf(1.0, thick - 1.0)
		for k in maxi(1, roundi(t)):
			var local := Vector2(cos(a) * (rx + k * 0.8), sin(a) * (ry + k * 0.4))
			_px(c + local.rotated(rot), colour)


## Short dashed lines shooting out from the ring when it lands.
func _speed_lines(c: Vector2, r0: float, r1: float, alpha: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in 10:
		var a := rng.randf_range(0.0, TAU)
		var reach := rng.randf_range(0.5, 1.0)
		for s in int((r1 - r0) * reach):
			if s % 3 == 2:
				continue
			var r := r0 + s
			_px(c + Vector2(cos(a) * r, sin(a) * r * 0.45), Color(1, 1, 1, alpha * 0.8))


## The streak: brighter towards the arrow.
func _trail(a: Vector2, b: Vector2, alpha: float) -> void:
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in n:
		var t := i / maxf(n - 1, 1)
		_px(a.lerp(b, t), Color(STREAK, alpha * (0.35 + 0.65 * t)))


## The arrow (head at `head`, pointing along d), whitened by `white`.
func _arrow(head: Vector2, d: Vector2, alpha: float, white: float) -> void:
	for s in 17:
		var colour := HEAD if s < 2 else (FLETCH if s > 14 else SHAFT)
		colour = colour.lerp(Color.WHITE, white)
		colour.a = alpha
		_px(head - d * s, colour)
