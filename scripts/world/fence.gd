extends Node2D
class_name Fence
## Iron fence built from posts and rails, so runs join up at any angle:
## a post stands at each end of a run (runs that meet share one post) and
## the rail between them is cut into short y-sorted pieces. A slanted rail
## is the straight rail art sheared along the run (its bars stay upright);
## a north-south rail is seen end-on, a thin band. Art: cut from the
## PixelLab fence piece (post.png, rail.png: one repeat of the bars).

const POST: Texture2D = preload("res://assets/environment/stage/objects/iron_fence/post.png")
const RAIL: Texture2D = preload("res://assets/environment/stage/objects/iron_fence/rail.png")
## Rail art repeat (pixels) and the half width of a post.
const STEP := 11.0
const POST_HALF := 6.0
const STONE := Color("#36393f")
const STONE_TOP := Color("#79797a")
const IRON := Color("#21212a")
const IRON_TIP := Color("#505055")
const OUTLINE := Color("#161621")

## The piece's rail ends (relative to its position); none for a post.
var a := Vector2.ZERO
var b := Vector2.ZERO
var post := false
## Where along the rail art this piece starts (pixels).
var art_from := 0.0


## Nodes for a fence run from `from` to `to` (world points on the ground,
## post to post). `posts` holds the posts already standing (rounded
## points), so runs that meet share one.
static func build(from: Vector2, to: Vector2, posts: Dictionary) -> Array[Node2D]:
	var nodes: Array[Node2D] = []
	for end in [from, to]:
		var key := Vector2i((end as Vector2).round())
		if posts.has(key):
			continue
		posts[key] = true
		var p := Fence.new()
		p.post = true
		p.position = end + Vector2(0, 0.5)  # drawn over the rails meeting it
		nodes.append(p)
	# Draw left to right (top to bottom when upright), ends tucked behind
	# the posts.
	var start := from
	var finish := to
	if start.x > finish.x + 0.5 or (absf(start.x - finish.x) <= 0.5 and start.y > finish.y):
		start = to
		finish = from
	var along := (finish - start).normalized()
	var upright := absf(along.x) < 0.3
	var trim := 4.0 if upright else minf(POST_HALF / absf(along.x), 9.0)
	start += along * trim
	finish -= along * trim
	var length := start.distance_to(finish)
	var done := 0.0
	while done < length - 0.01:
		var part := minf(STEP, length - done)
		var piece := Fence.new()
		var pa := start + along * done
		var pb := start + along * (done + part)
		piece.position = Vector2((pa.x + pb.x) / 2.0, maxf(pa.y, pb.y))
		piece.a = pa - piece.position
		piece.b = pb - piece.position
		piece.art_from = fmod(done, STEP)
		nodes.append(piece)
		done += part
	return nodes


func _draw() -> void:
	if post:
		draw_texture(POST, Vector2(-POST_HALF - 0.5, -POST.get_height()))
		return
	var along := b - a
	if absf(along.x) < 0.3 * along.length():
		# End-on: iron above a strip of stone plinth.
		var top := minf(a.y, b.y)
		var bottom := maxf(a.y, b.y)
		var x := roundf(a.x)
		var span := bottom - top
		# Iron: a band of bars seen end-on, rails as light lines, tips on top.
		draw_rect(Rect2(x - 3, top - 34, 7, span + 1), OUTLINE)
		draw_rect(Rect2(x - 2, top - 33, 5, span), IRON)
		draw_rect(Rect2(x - 1, top - 33, 1, span), IRON_TIP)
		var y := top - 34.0
		while y < bottom - 34.0:
			draw_rect(Rect2(x - 2, y, 5, 1), IRON_TIP)
			y += 4.0
		# The stone plinth along the bottom, its top face lit.
		draw_rect(Rect2(x - 5, top - 11, 11, span + 9), OUTLINE)
		draw_rect(Rect2(x - 4, top - 10, 9, span + 7), STONE)
		draw_rect(Rect2(x - 3, top - 10, 6, span + 4), STONE_TOP)
		draw_rect(Rect2(x - 3, top - 10, 1, span + 4), STONE)
		return
	# Sheared rail art: x runs along the fence, y stays straight up.
	draw_set_transform_matrix(Transform2D(along.normalized(), Vector2(0, 1), a))
	var h := RAIL.get_height()
	draw_texture_rect_region(RAIL, Rect2(0, -h, along.length(), h), Rect2(art_from, 0, along.length(), h))
	draw_set_transform_matrix(Transform2D.IDENTITY)
