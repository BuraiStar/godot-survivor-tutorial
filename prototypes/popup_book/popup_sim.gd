extends RefCounted
class_name PopupSim
## The scripted demo every prototype plays: the room's props appear one by
## one, the hero walks a loop round the fountain, zombies rise near them and
## shamble in, and the hero shoots the nearest one. Only positions and
## timings live here (in 2D room pixels); each prototype draws it its own way.

const ROOM := Vector2(640, 384)
const CENTRE := Vector2(320, 200)
const HERO_SPEED := 70.0
const ZOMBIE_SPEED := 30.0
const SHOT_EVERY := 0.75
const SPAWN_EVERY := 0.7
const MAX_ZOMBIES := 7
## Props: [name, facing, position, appears at (seconds)].
const PROPS := [
	["stone_fountain", "south", Vector2(320, 205), 0.15],
	["dead_tree", "south-east", Vector2(92, 120), 0.35],
	["dead_tree", "south-west", Vector2(560, 300), 0.5],
	["praying_statue", "south", Vector2(196, 84), 0.6],
	["praying_statue", "south", Vector2(444, 84), 0.7],
	["obelisk", "south", Vector2(560, 110), 0.8],
	["tilted_tombs", "south-east", Vector2(130, 300), 0.9],
	["tilted_tombs", "south", Vector2(176, 336), 0.95],
	["crate_stack", "south-west", Vector2(500, 350), 1.0],
	["pot_clay", "south", Vector2(470, 160), 1.05],
	["chest_iron", "south", Vector2(240, 280), 1.1],
	["iron_fence", "south", Vector2(260, 48), 0.4],
	["iron_fence", "south", Vector2(320, 48), 0.45],
	["iron_fence", "south", Vector2(380, 48), 0.5],
]

var time := 0.0
var hero_pos := CENTRE + Vector2(150, 0)
var hero_left := false
var hero_shooting_until := -1.0
var hero_angle := 0.0
## {id, pos, born, died (-1 alive), left}
var zombies: Array[Dictionary] = []
## {from, to, born} – arrows in flight, for drawing
var shots: Array[Dictionary] = []
var _next_id := 0
var _next_shot := 2.4
var _next_spawn := 1.6
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 42


func hero_anim() -> String:
	return "attack1" if time < hero_shooting_until else "run"


func step(delta: float) -> void:
	time += delta
	if time > 1.4:
		hero_angle += delta * HERO_SPEED / 130.0
	var target := CENTRE + Vector2(cos(hero_angle) * 160.0, sin(hero_angle) * 95.0)
	if (target - hero_pos).x < -0.05:
		hero_left = true
	elif (target - hero_pos).x > 0.05:
		hero_left = false
	hero_pos = target
	# Zombies rise near the hero and shamble in.
	var alive := 0
	for z in zombies:
		if z["died"] < 0.0:
			alive += 1
	if time >= _next_spawn and alive < MAX_ZOMBIES:
		_next_spawn = time + SPAWN_EVERY
		var angle := _rng.randf() * TAU
		var pos := hero_pos + Vector2(cos(angle), sin(angle)) * _rng.randf_range(110.0, 170.0)
		pos = pos.clamp(Vector2(30, 60), ROOM - Vector2(30, 20))
		zombies.append({"id": _next_id, "pos": pos, "born": time, "died": -1.0, "left": false})
		_next_id += 1
	for z in zombies:
		if z["died"] >= 0.0 or time - z["born"] < 0.5:
			continue  # still rising
		var to: Vector2 = hero_pos - z["pos"]
		if to.length() > 18.0:
			z["pos"] += to.normalized() * ZOMBIE_SPEED * delta
			z["left"] = to.x < 0.0
	# The hero shoots the nearest risen zombie.
	if time >= _next_shot:
		var best: Dictionary = {}
		var best_d := 150.0
		for z in zombies:
			var d: float = hero_pos.distance_to(z["pos"])
			if z["died"] < 0.0 and time - z["born"] > 0.6 and d < best_d:
				best = z
				best_d = d
		if not best.is_empty():
			_next_shot = time + SHOT_EVERY
			best["died"] = time + 0.15  # when the arrow lands
			hero_shooting_until = time + 0.35
			hero_left = (best["pos"] as Vector2).x < hero_pos.x
			shots.append({"from": hero_pos + Vector2(0, -14), "to": (best["pos"] as Vector2) + Vector2(0, -14), "born": time})
	# Forget the long dead.
	zombies = zombies.filter(func(z: Dictionary) -> bool: return z["died"] < 0.0 or time - z["died"] < 1.5)
	shots = shots.filter(func(s: Dictionary) -> bool: return time - s["born"] < 0.2)


## 0 before a thing appears, overshoots past 1, then settles on 1: the
## "page opening" curve every prototype uses for things standing up.
static func pop_curve(t: float, length: float = 0.45) -> float:
	if t <= 0.0:
		return 0.0
	if t >= length:
		return 1.0
	var x := t / length - 1.0
	return 1.0 + 2.9 * x * x * x + 1.9 * x * x  # ease-out with a small overshoot
