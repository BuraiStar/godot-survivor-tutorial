extends Node2D
class_name GooPuddle
## A puddle of red goo on the floor with a glowing core: what an Ancestral
## Slam clone melts into. It spreads while the body melts (melt_time), its
## core throbs and bubbles pop, then it shrinks and sinks away (fade_time).

const GOO_DARK := Color(0.28, 0.02, 0.05)
const GOO := Color(0.55, 0.05, 0.08)
const GOO_LIGHT := Color(0.85, 0.15, 0.15)
const CORE := Color(1.0, 0.3, 0.25)
const CORE_HOT := Color(1.0, 0.75, 0.6)

var melt_time := 0.9
var fade_time := 0.6
var size := Vector2(15.0, 5.0)  ## the puddle's full half-width and half-height

var _time := 0.0
var _bubbles: Array[Dictionary] = []
var _blobs: Array[Vector3] = []  # lumps round the edge: angle, distance, size


func _ready() -> void:
	z_index = -1  # on the floor, under everyone
	for i in 7:
		_blobs.append(Vector3(randf() * TAU, randf_range(0.75, 1.0), randf_range(0.25, 0.45)))


func _process(delta: float) -> void:
	_time += delta
	if _time >= melt_time + fade_time:
		queue_free()
		return
	if randf() < delta * 9.0 and _time < melt_time + fade_time * 0.5:
		var a := randf() * TAU
		var r := randf() * 0.7
		_bubbles.append({"pos": Vector2(cos(a) * r * size.x, sin(a) * r * size.y), "age": 0.0, "life": randf_range(0.25, 0.45), "r": randf_range(0.8, 1.6)})
	for b in _bubbles:
		b["age"] += delta
	_bubbles = _bubbles.filter(func(b): return b["age"] < b["life"])
	queue_redraw()


func _draw() -> void:
	var grow := clampf(_time / melt_time, 0.0, 1.0)
	grow = 1.0 - pow(1.0 - grow, 2.0)  # spreads fast, then settles
	var fade := clampf((_time - melt_time) / fade_time, 0.0, 1.0)
	# Shrinks right away once it starts (fastest at first) down to nothing,
	# staying solid until near the end.
	var shrink := pow(1.0 - fade, 1.6)
	var spread := size * (0.25 + 0.75 * grow) * shrink
	var alpha := 1.0 - fade * fade
	# The puddle: dark rim, goo, a lighter wet sheen, lumps round the edge.
	_ellipse(Vector2.ZERO, spread + Vector2(1, 1), Color(GOO_DARK, alpha))
	_ellipse(Vector2.ZERO, spread, Color(GOO, alpha))
	for blob in _blobs:
		var at := Vector2(cos(blob.x) * spread.x, sin(blob.x) * spread.y) * blob.y
		_ellipse(at, spread * blob.z, Color(GOO, alpha))
	_ellipse(Vector2(-spread.x * 0.3, -spread.y * 0.35), spread * Vector2(0.35, 0.25), Color(GOO_LIGHT, alpha * 0.7))
	# The core: a throbbing glowing lump in the middle.
	var throb := 0.85 + 0.15 * sin(_time * 14.0)
	var core := Vector2(5.0, 2.5) * (0.4 + 0.6 * grow) * throb * shrink
	_ellipse(Vector2.ZERO, core * 1.9, Color(CORE, alpha * 0.25))  # glow
	_ellipse(Vector2.ZERO, core, Color(CORE, alpha))
	_ellipse(Vector2(-core.x * 0.25, -core.y * 0.3), core * 0.45, Color(CORE_HOT, alpha))
	# Bubbles swell and pop.
	for b in _bubbles:
		var k: float = b["age"] / b["life"]
		var r: float = b["r"] * (0.5 + k)
		if k < 0.85:
			draw_arc(b["pos"], r, 0.0, TAU, 8, Color(GOO_LIGHT, alpha * (1.0 - k)), 1.0)
		else:
			for i in 4:  # the pop: four specks
				var d := Vector2.RIGHT.rotated(i * PI / 2.0 + 0.6) * (r + 1.0)
				draw_rect(Rect2((b["pos"] + d).round(), Vector2.ONE), Color(GOO_LIGHT, alpha))


func _ellipse(centre: Vector2, radius: Vector2, color: Color) -> void:
	if radius.x < 0.5 or radius.y < 0.3:
		return
	var points := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		points.append(centre + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(points, color)
