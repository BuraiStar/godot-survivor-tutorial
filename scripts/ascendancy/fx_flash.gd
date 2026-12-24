extends Node2D
class_name FxFlash
## A short visual effect that fades out:
##   "ring"    - a ring growing to radius
##   "circle"  - a filled circle
##   "implode" - a ring shrinking to the centre
##   "bolt"    - a jagged lightning bolt to target (relative position),
##               with 0 to max_branches thinner forks arcing off it
##   "cone"    - a wave in direction target, radius long, angle wide

var kind := "ring"
var colour := Color.WHITE
var radius := 20.0
var lifetime := 0.3
var target := Vector2.ZERO
var angle := PI / 3.0
var _age := 0.0
## Bolt: the most forks it can have (each bolt picks 0 to this at random).
var max_branches := 4
var _points := PackedVector2Array()
var _branches: Array[PackedVector2Array] = []
## Lightning bolts on screen right now (chains skip drawing past a budget).
static var bolts_playing := 0
static var _add_material: CanvasItemMaterial


var _counted := false


## Counts a bolt from the moment it's made (it joins the world a frame later).
func count_bolt() -> void:
	_counted = true
	bolts_playing += 1


func _exit_tree() -> void:
	if _flash_counted:
		flashes_playing -= 1
		_flash_counted = false
	if _counted:
		bolts_playing -= 1
		_counted = false


## Drawn on the floor, under the characters (e.g. Leap Slam's ring).
var on_floor := false


## Budget for rings, circles and cones (bolts have ChainLightning's): past
## it new ones are dropped, so huge fights don't drown in them. Set by the
## Graphics quality option.
static var max_flashes := 120
static var flashes_playing := 0
var _flash_counted := false


func _ready() -> void:
	z_index = -1 if on_floor else 6
	if kind != "bolt" and not _counted:
		if flashes_playing >= max_flashes:
			queue_free()
			set_process(false)
			return
		flashes_playing += 1
		_flash_counted = true
	if kind == "bolt":
		# Added on top of what's below, so the lightning glows.
		if _add_material == null:
			_add_material = CanvasItemMaterial.new()
			_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = _add_material  # one shared material for every bolt
		var steps := maxi(int(target.length() / 10.0), 2)
		var side := target.orthogonal().normalized()
		for i in steps + 1:
			var t := float(i) / steps
			var jitter := 0.0 if i == 0 or i == steps else randf_range(-5, 5)
			_points.append(target * t + side * jitter)
		for i in randi_range(0, max_branches):
			_branches.append(_make_branch(steps))


## A fork: starts on a random bend of the main bolt, heads off 20-60
## degrees to one side (roughly forward) and zig-zags for a short way.
func _make_branch(steps: int) -> PackedVector2Array:
	var start := _points[randi_range(1, steps - 1)] if steps > 1 else _points[0]
	var heading := target.normalized().rotated(randf_range(0.35, 1.05) * (1.0 if randf() < 0.5 else -1.0))
	var length := clampf(target.length() * randf_range(0.3, 0.6), 12.0, 50.0)
	var segments := randi_range(2, 4)
	var branch := PackedVector2Array([start])
	var point := start
	for i in segments:
		point += heading * (length / segments) + heading.orthogonal() * randf_range(-3.0, 3.0)
		branch.append(point)
	return branch


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / lifetime, 0.0, 1.0)
	var fade := Color(colour, 1.0 - t)
	match kind:
		"ring":
			draw_arc(Vector2.ZERO, radius * (0.3 + 0.7 * t), 0.0, TAU, 32, fade, 2.0)
		"circle":
			draw_circle(Vector2.ZERO, radius, Color(colour, 0.4 * (1.0 - t)))
		"implode":
			draw_arc(Vector2.ZERO, radius * (1.0 - t) + 2.0, 0.0, TAU, 32, fade, 2.0)
		"bolt":
			# Forks first (thinner, fade out faster), then the main bolt:
			# a coloured glow with the white core on top.
			var fork_alpha := clampf(1.0 - t * 1.2, 0.0, 1.0)
			for branch in _branches:
				draw_polyline(branch, Color(colour, 0.6 * fork_alpha), 2.0)
				draw_polyline(branch, Color(1, 1, 1, 0.9 * fork_alpha), 1.0)
			draw_polyline(_points, Color(colour, 0.6 * (1.0 - t)), 3.0)
			draw_polyline(_points, Color(1, 1, 1, 1.0 - t), 1.0)
		"cone":
			var facing := target.angle()
			var reach := radius * (0.4 + 0.6 * t)
			draw_arc(Vector2.ZERO, reach, facing - angle / 2.0, facing + angle / 2.0, 16, fade, 3.0)
			draw_arc(Vector2.ZERO, reach * 0.8, facing - angle / 2.0, facing + angle / 2.0, 16, Color(colour, 0.5 * (1.0 - t)), 2.0)
