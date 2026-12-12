extends Node2D
class_name SkyShots
## Things the Ranger shoots up into the sky coming back down on a spot:
## arrows (Arrow Barrage) or bombs (Bomb Barrage). Purely visual: each shot
## falls for FALL_TIME and lands at its `land` time; arrows then stay stuck
## in the ground for a moment. The skills deal the damage themselves.

const FALL_TIME := 0.16
const FALL_HEIGHT := 70.0
const STUCK_TIME := 0.7

enum Kind { ARROW, BOMB }

var kind := Kind.ARROW
## [landing spot (relative to this node), land time]
var _shots: Array = []
var _time := 0.0
var _end := 0.0


static func spawn(world: Node, at: Vector2, kind_: Kind) -> SkyShots:
	var shots := SkyShots.new()
	shots.kind = kind_
	shots.position = at
	shots.z_index = 5
	world.add_child(shots)
	return shots


## A shot landing at `offset` from the centre, `land` seconds from now.
func add_shot(offset: Vector2, land: float) -> void:
	_shots.append([offset, land])
	_end = maxf(_end, land + (STUCK_TIME if kind == Kind.ARROW else 0.05))


func _process(delta: float) -> void:
	_time += delta
	if _time > _end:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for shot in _shots:
		var at: Vector2 = shot[0]
		var t: float = _time - shot[1]  # < 0 falling, >= 0 landed
		if t < -FALL_TIME:
			continue
		if t < 0.0:
			var p := 1.0 + t / FALL_TIME  # 0 at the top, 1 on landing
			var pos := at + Vector2(0, -FALL_HEIGHT * (1.0 - p))
			if kind == Kind.ARROW:
				draw_line(pos + Vector2(0, -26), pos + Vector2(0, -8), Color(1, 1, 1, 0.35), 1.0)  # streak
				draw_line(pos + Vector2(0, -8), pos, Color8(98, 64, 48), 1.0)
				draw_rect(Rect2(pos + Vector2(-0.5, -1), Vector2(1, 2)), Color8(200, 200, 210))
			else:
				draw_line(pos + Vector2(0, -16), pos, Color(1.0, 0.7, 0.3, 0.45), 2.0)  # fuse sparks
				draw_circle(pos, 3.0, Color8(40, 36, 44))
				draw_circle(pos + Vector2(-1, -1), 1.0, Color8(120, 110, 130))
		elif kind == Kind.ARROW and t < STUCK_TIME:
			var fade := 1.0 - t / STUCK_TIME
			draw_line(at + Vector2(0, -6), at, Color(Color8(98, 64, 48), fade), 1.0)  # stuck in the ground
			draw_rect(Rect2(at + Vector2(-1, -7), Vector2(2, 1)), Color(Color8(70, 140, 80), fade))  # fletching
			if t < 0.15:  # puff of dust
				var r := 2.0 + 14.0 * t
				draw_arc(at, r, 0.0, TAU, 10, Color(0.85, 0.8, 0.7, 0.6 * (1.0 - t / 0.15)), 1.0)
