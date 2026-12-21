extends Node2D
class_name Arena
## The ground of a fight room, split into CELL-sized squares: some are walls
## or rocks (blocked), the rest you can walk on. Builds:
##   - the outer wall, and the room's layout (MapNode.Layout):
##       OPEN        - rocks scattered around
##       VERTICAL    - a tall corridor; HORIZONTAL - a wide one
##       CROSSES     - a grid of pillars: crosses joined to each other
##       REAPER_CIRCLE - the Reaper's hall: one big round room with a carved
##                     column on each diagonal and an hourglass statue on
##                     each side near the rim (cover from his scythes);
##                     walls are a smooth circle, not squares
##       GARDEN      - an overgrown night garden: a painted floor (StageFloor:
##                     grass with flagstone paths and plazas, the paths
##                     running straight and diagonally) and drawn obstacles
##                     (StageProp: statues, graves, fences, trees, ruins)
##                     in place of grey rocks. You start inside a fenced
##                     octagon with gaps north and south
##       GRAVEYARD   - the Zombie Lord's room: the same floor, a crypt above
##                     the start, rows of graves, gibbets and corpse carts
##       DIAGONAL_DOWN / DIAGONAL_UP / DIAGONAL_X - a slanted corridor (top
##                     left to bottom right, top right to bottom left, or
##                     both crossing in an X); like the round hall its walls
##                     are smooth shapes, not squares
##   - one physics body for all blocked squares (stops you and enemies;
##     projectiles check is_blocked() themselves; melee isn't affected)
##   - a "flow field" so enemies can walk around obstacles to the player:
##     every REPATH_TIME seconds, each square near the player learns how many
##     steps it is from the player; enemies step to the neighbour with fewer.

const CELL := 32
const EXTENT := 2048  # the room spans -EXTENT..EXTENT on both axes
const SIZE := EXTENT * 2 / CELL  # squares per side
const REPATH_TIME := 0.25
## How far (in squares) from the player the flow field reaches.
const FLOW_RADIUS := 32

## Layout settings (in squares). Corridors are wider than the screen
## (640x360): standing in the middle, the walls are half a screen past
## its edges, so enemies come in from off-screen at the sides as well as
## along the corridor.
const CORRIDOR_HALF_WIDTH := 20   # VERTICAL: 40 squares (1280 px) wide
const CORRIDOR_HALF_HEIGHT := 11  # HORIZONTAL: 22 squares (704 px) tall
const CROSS_PERIOD := 12          # CROSSES: one cross every 12 squares
const CROSS_ARM := 5              # ... with paths 5 squares (160 px) wide
const ROCK_COUNT := 45
const ROCK_COUNT_IN_CORRIDOR := 25
## No rocks this close (in squares) to where you start.
const SAFE_RADIUS := 4

## REAPER_CIRCLE sizes (pixels): the hall's radius, how far out the
## pillars stand, and a pillar's radius (its round base).
## DIAGONAL_*: half the corridor's width, across it (pixels).
const DIAGONAL_HALF_WIDTH := 380.0

const CIRCLE_RADIUS := 400.0
const PILLAR_RING := 300.0
const PILLAR_RADIUS := 20.0
## Hourglass statues on the four sides, between the columns.
const HOURGLASS_RING := 330.0

const WALL_COLOUR := Color(0.32, 0.29, 0.33)
const ROCK_COLOUR := Color(0.42, 0.39, 0.4)

## The arena of the current room (null outside fights).
static var current: Arena

var layout: MapNode.Layout = MapNode.Layout.OPEN
## 1 = blocked, per square (index = y * SIZE + x).
var _blocked := PackedByteArray()
## Steps to the player per square (-1 = unknown / too far / blocked).
var _flow := PackedInt32Array()
## Merged blocked rectangles (in squares), for drawing and collision.
var _rects: Array[Rect2i] = []
## Which rects are the outer/layout walls (drawn darker) vs rocks.
var _is_rock: Array[bool] = []
## Squares taken by rocks (DIAGONAL_*: rocks are squares, walls are not).
var _rock_cells := {}
## DIAGONAL_*: the wall shapes (convex polygons, pixels).
var _wall_polygons: Array[PackedVector2Array] = []
var _repath_left := 0.0
var _target: Node2D


func _init(layout_: MapNode.Layout = MapNode.Layout.OPEN) -> void:
	layout = layout_


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	z_index = -5  # above the floor, below pickups and characters
	_blocked.resize(SIZE * SIZE)
	_flow.resize(SIZE * SIZE)
	_flow.fill(-1)
	_build_layout()
	if is_painted():
		_build_garden()
	else:
		_build_rocks()
	_build_body()


# --- Queries -----------------------------------------------------------------

func world_to_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x + EXTENT) / CELL), floori((point.y + EXTENT) / CELL))


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL - EXTENT + CELL / 2.0, cell.y * CELL - EXTENT + CELL / 2.0)


func is_cell_blocked(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= SIZE or cell.y >= SIZE:
		return true
	return _blocked[cell.y * SIZE + cell.x] == 1


## Whether a point is inside a wall or rock (projectiles stop there).
func is_blocked(point: Vector2) -> bool:
	if layout == MapNode.Layout.REAPER_CIRCLE:
		# The exact round shapes, not their squares.
		if point.length() > CIRCLE_RADIUS:
			return true
		for pillar in get_pillars():
			if point.distance_to(pillar) < PILLAR_RADIUS:
				return true
		return false
	if is_diagonal():
		if absf(point.x) >= EXTENT - CELL or absf(point.y) >= EXTENT - CELL or not _in_corridor(point):
			return true
		return _rock_cells.has(world_to_cell(point))
	return is_cell_blocked(world_to_cell(point))


func is_diagonal() -> bool:
	return layout in [MapNode.Layout.DIAGONAL_DOWN, MapNode.Layout.DIAGONAL_UP, MapNode.Layout.DIAGONAL_X]


## DIAGONAL_*: the corridors' normals (a point's distance from a corridor's
## middle line is absf(point.dot(normal))).
func _diagonal_normals() -> Array[Vector2]:
	var normals: Array[Vector2] = []
	if layout in [MapNode.Layout.DIAGONAL_DOWN, MapNode.Layout.DIAGONAL_X]:
		normals.append(Vector2(1, -1).normalized())  # the line y = x
	if layout in [MapNode.Layout.DIAGONAL_UP, MapNode.Layout.DIAGONAL_X]:
		normals.append(Vector2(1, 1).normalized())  # the line y = -x
	return normals


func _in_corridor(point: Vector2, margin: float = 0.0) -> bool:
	for normal in _diagonal_normals():
		if absf(point.dot(normal)) <= DIAGONAL_HALF_WIDTH + margin:
			return true
	return false


## REAPER_CIRCLE: where the 4 pillars stand (one per diagonal). Empty otherwise.
func get_pillars() -> Array[Vector2]:
	var pillars: Array[Vector2] = []
	if layout == MapNode.Layout.REAPER_CIRCLE:
		# Carved columns on the diagonals, hourglass statues on the sides.
		for i in 4:
			pillars.append(Vector2.RIGHT.rotated(TAU / 8.0 + TAU / 4.0 * i) * PILLAR_RING)
		for i in 4:
			pillars.append(Vector2.RIGHT.rotated(TAU / 4.0 * i) * HOURGLASS_RING)
	return pillars


## The room's open area (for things that appear "at the edge of the room").
## Rooms that aren't round report a circle around the start.
func get_play_radius() -> float:
	if layout == MapNode.Layout.REAPER_CIRCLE:
		return CIRCLE_RADIUS
	return 600.0


## Whether a circle of this radius fits at point without touching a wall.
func is_walkable(point: Vector2, radius: float = 6.0) -> bool:
	for offset in [Vector2.ZERO, Vector2(radius, 0), Vector2(-radius, 0), Vector2(0, radius), Vector2(0, -radius)]:
		if is_blocked(point + offset):
			return false
	return true


## The nearest open spot to point (searching outwards), for spawning things.
func find_open_spot(point: Vector2, radius: float = 8.0) -> Vector2:
	if is_walkable(point, radius):
		return point
	for ring in range(1, 40):
		for i in 16:
			var candidate := point + Vector2.RIGHT.rotated(TAU * i / 16.0) * ring * CELL / 2.0
			if is_walkable(candidate, radius):
				return candidate
	return point


## True if nothing blocks the straight line from a to b.
func has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	if layout != MapNode.Layout.REAPER_CIRCLE and not is_diagonal():
		return _grid_line_of_sight(a, b)
	var distance := a.distance_to(b)
	var steps := ceili(distance / (CELL / 2.0))
	for i in range(1, steps + 1):
		if is_blocked(a.lerp(b, float(i) / steps)):
			return false
	return true


## Square rooms: walks every square the line passes through (no samples
## to slip between, so a diagonal run of fence squares that only touch at
## their corners still blocks the view). Passing exactly through a corner
## counts both squares beside it.
func _grid_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var cell := world_to_cell(a)
	var last := world_to_cell(b)
	var delta := b - a
	var step := Vector2i(signi(int(signf(delta.x))), signi(int(signf(delta.y))))
	var origin := Vector2(cell * CELL) - Vector2.ONE * EXTENT
	# Distance along the line (0..1) to the next vertical / horizontal grid line.
	var next_x := INF
	var next_y := INF
	var each_x := INF
	var each_y := INF
	if delta.x != 0.0:
		var edge := origin.x + (CELL if step.x > 0 else 0)
		next_x = (edge - a.x) / delta.x
		each_x = CELL / absf(delta.x)
	if delta.y != 0.0:
		var edge := origin.y + (CELL if step.y > 0 else 0)
		next_y = (edge - a.y) / delta.y
		each_y = CELL / absf(delta.y)
	var guard := SIZE * 4
	while cell != last and guard > 0:
		guard -= 1
		if is_equal_approx(next_x, next_y):
			if is_cell_blocked(cell + Vector2i(step.x, 0)) or is_cell_blocked(cell + Vector2i(0, step.y)):
				return false
			cell += step
			next_x += each_x
			next_y += each_y
		elif next_x < next_y:
			cell.x += step.x
			next_x += each_x
		else:
			cell.y += step.y
			next_y += each_y
		if next_x > 1.0 and next_y > 1.0 and cell != last:
			# Rounding: the end square is beside us; check it and stop.
			return not is_cell_blocked(cell) and not is_cell_blocked(last)
		if is_cell_blocked(cell):
			return false
	return true


## Direction an enemy at point should walk to get around walls to the
## player. Vector2.ZERO if it doesn't know (too far, or no path): walk straight.
func get_flow_direction(point: Vector2) -> Vector2:
	var cell := world_to_cell(point)
	if is_cell_blocked(cell):
		# Pressed into a prop's square (only its base is solid): step out to
		# the open neighbour nearest the player.
		var best_steps := 1 << 30
		var out := Vector2i(-1, -1)
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + dir
			if is_cell_blocked(next):
				continue
			var steps := _flow[next.y * SIZE + next.x]
			if steps >= 0 and steps < best_steps:
				best_steps = steps
				out = next
		return Vector2.ZERO if out.x < 0 else point.direction_to(cell_to_world(out))
	var here := _flow[cell.y * SIZE + cell.x]
	if here <= 0:
		return Vector2.ZERO
	var best := Vector2i(-1, -1)
	var best_steps := here
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var next: Vector2i = cell + dir
		if is_cell_blocked(next):
			continue
		# No cutting corners diagonally past a wall.
		if dir.x != 0 and dir.y != 0 and (is_cell_blocked(cell + Vector2i(dir.x, 0)) or is_cell_blocked(cell + Vector2i(0, dir.y))):
			continue
		var steps := _flow[next.y * SIZE + next.x]
		if steps >= 0 and steps < best_steps:
			best_steps = steps
			best = next
	if best.x < 0:
		return Vector2.ZERO
	return point.direction_to(cell_to_world(best))


# --- Flow field --------------------------------------------------------------

## The open square next to `cell` closest to `point` (-1, -1 if none).
func _open_neighbour(cell: Vector2i, point: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
		var next: Vector2i = cell + dir
		if not is_cell_blocked(next):
			var distance := cell_to_world(next).distance_squared_to(point)
			if distance < best_distance:
				best_distance = distance
				best = next
	return best


func _physics_process(delta: float) -> void:
	_repath_left -= delta
	if _repath_left > 0.0:
		return
	_repath_left = REPATH_TIME
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as Node2D
	if _target != null:
		var cell := world_to_cell(_target.global_position)
		if cell != _flow_from:  # same square as last time: same answer
			_update_flow(cell)


## Breadth-first search outwards from the player's square.
## The square the flow field was last worked out from.
var _flow_from := Vector2i(-1, -1)


## (Works on flat indices, y * SIZE + x, so the inner loop is plain
## integer maths; squares on the map's edge count as blocked.)
func _update_flow(start: Vector2i) -> void:
	_flow_from = start
	_flow.fill(-1)
	if is_cell_blocked(start):
		# Standing against a prop's base (its square is blocked for paths,
		# but only the base is solid): work out from the nearest open square.
		start = _open_neighbour(start, _target.global_position if _target != null else cell_to_world(start))
		if start.x < 0:
			return
	var flow := _flow  # (packed arrays are copy-on-write: written back below)
	var blocked := _blocked
	var first := start.y * SIZE + start.x
	var queue := PackedInt32Array([first])
	flow[first] = 0
	var head := 0
	while head < queue.size():
		var index := queue[head]
		head += 1
		var steps := flow[index]
		if steps >= FLOW_RADIUS:
			continue
		var x := index % SIZE
		var next := steps + 1
		# Right, left, down, up (no wrapping round the map's edges).
		if x < SIZE - 1 and blocked[index + 1] == 0 and flow[index + 1] == -1:
			flow[index + 1] = next
			queue.append(index + 1)
		if x > 0 and blocked[index - 1] == 0 and flow[index - 1] == -1:
			flow[index - 1] = next
			queue.append(index - 1)
		if index + SIZE < SIZE * SIZE and blocked[index + SIZE] == 0 and flow[index + SIZE] == -1:
			flow[index + SIZE] = next
			queue.append(index + SIZE)
		if index >= SIZE and blocked[index - SIZE] == 0 and flow[index - SIZE] == -1:
			flow[index - SIZE] = next
			queue.append(index - SIZE)
	_flow = flow


# --- Building ----------------------------------------------------------------

func _set_blocked(cell: Vector2i) -> void:
	if cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE:
		_blocked[cell.y * SIZE + cell.x] = 1
		_flow_from = Vector2i(-1, -1)  # the walls changed: work the flow out again


func _build_layout() -> void:
	var middle := SIZE / 2  # the square just right/below of (0, 0)
	for y in SIZE:
		for x in SIZE:
			var cell := Vector2i(x, y)
			var blocked := x == 0 or y == 0 or x == SIZE - 1 or y == SIZE - 1  # outer wall
			match layout:
				MapNode.Layout.VERTICAL:
					blocked = blocked or absi(x - middle) > CORRIDOR_HALF_WIDTH
				MapNode.Layout.HORIZONTAL:
					blocked = blocked or absi(y - middle) > CORRIDOR_HALF_HEIGHT
				MapNode.Layout.REAPER_CIRCLE:
					# A square is blocked if its middle is outside the hall or on a pillar
					# (for paths; collision and projectiles use the exact circles).
					var centre := cell_to_world(cell)
					blocked = blocked or centre.length() > CIRCLE_RADIUS
					for pillar in get_pillars():
						blocked = blocked or centre.distance_to(pillar) < PILLAR_RADIUS + CELL / 2.0
				MapNode.Layout.DIAGONAL_DOWN, MapNode.Layout.DIAGONAL_UP, MapNode.Layout.DIAGONAL_X:
					# For paths only: a square is open if (most of) it is in a corridor.
					blocked = blocked or not _in_corridor(cell_to_world(cell), CELL * 0.35)
				MapNode.Layout.CROSSES:
					# Square position inside its cross tile; the start is a cross's middle.
					var half := CROSS_PERIOD / 2
					var local := Vector2i(posmod(x - middle + half, CROSS_PERIOD), posmod(y - middle + half, CROSS_PERIOD))
					var arm_start := half - CROSS_ARM / 2
					var in_arm_x := local.x >= arm_start and local.x < arm_start + CROSS_ARM
					var in_arm_y := local.y >= arm_start and local.y < arm_start + CROSS_ARM
					blocked = blocked or not (in_arm_x or in_arm_y)
			if blocked:
				_set_blocked(cell)


## Rocks: 1x1 to 3x2 squares, away from the start, never sealing a path
## (each rock needs a free ring around it).
func _build_rocks() -> void:
	if layout == MapNode.Layout.CROSSES or layout == MapNode.Layout.REAPER_CIRCLE:
		return  # the pillars are obstacles enough
	var count := ROCK_COUNT if layout == MapNode.Layout.OPEN else ROCK_COUNT_IN_CORRIDOR
	var middle := SIZE / 2
	var spread := 24  # squares from the middle
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var size := Vector2i(randi_range(1, 3), randi_range(1, 2))
		if randf() < 0.5:
			size = Vector2i(size.y, size.x)
		var pos := Vector2i(middle + randi_range(-spread, spread), middle + randi_range(-spread, spread))
		if Vector2(pos - Vector2i(middle, middle)).length() < SAFE_RADIUS + 2:
			continue
		# Needs open ground all around (1 square), so paths stay open.
		var clear := true
		for y in range(pos.y - 1, pos.y + size.y + 1):
			for x in range(pos.x - 1, pos.x + size.x + 1):
				if is_cell_blocked(Vector2i(x, y)):
					clear = false
		if not clear:
			continue
		# A corridor must stay passable: leave at least 4 open squares across it.
		if layout == MapNode.Layout.VERTICAL and size.x > CORRIDOR_HALF_WIDTH * 2 - 7:
			continue
		if layout == MapNode.Layout.HORIZONTAL and size.y > CORRIDOR_HALF_HEIGHT * 2 - 7:
			continue
		for y in range(pos.y, pos.y + size.y):
			for x in range(pos.x, pos.x + size.x):
				_set_blocked(Vector2i(x, y))
				_rock_cells[Vector2i(x, y)] = true
		_rects.append(Rect2i(pos, size))
		_is_rock.append(true)
		placed += 1


## One StaticBody2D ("Terrain" layer) with a rectangle per run of blocked squares.
func _build_body() -> void:
	if layout == MapNode.Layout.REAPER_CIRCLE:
		_build_circle_body()
		return
	if is_diagonal():
		_build_diagonal_body()
		return
	var rock_cells := {}
	for rect in _rects:
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				rock_cells[Vector2i(x, y)] = true
	# Walls (not rocks): merge each row into runs, then stack equal runs.
	var open_runs := {}  # Vector2i(start_x, end_x) -> Rect2i being grown
	var wall_rects: Array[Rect2i] = []
	for y in SIZE + 1:
		var runs := {}
		if y < SIZE:
			var x := 0
			while x < SIZE:
				if is_cell_blocked(Vector2i(x, y)) and not rock_cells.has(Vector2i(x, y)):
					var start := x
					while x < SIZE and is_cell_blocked(Vector2i(x, y)) and not rock_cells.has(Vector2i(x, y)):
						x += 1
					runs[Vector2i(start, x)] = true
				else:
					x += 1
		for key in open_runs.keys():
			if runs.has(key):
				open_runs[key].size.y += 1
			else:
				wall_rects.append(open_runs[key])
				open_runs.erase(key)
		for key in runs:
			if not open_runs.has(key):
				open_runs[key] = Rect2i(key.x, y, key.y - key.x, 1)
	for rect in wall_rects:
		_rects.append(rect)
		_is_rock.append(false)

	var body := StaticBody2D.new()
	body.collision_layer = 1 << 0  # "Terrain": you and enemies collide with it
	body.collision_mask = 0
	for i in _rects.size():
		if _is_rock[i] and is_painted():
			continue  # props collide with their bases (_prop_shapes), not their squares
		var rect := _rects[i]
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(rect.size * CELL)
		shape.shape = box
		shape.position = Vector2(rect.position * CELL) - Vector2.ONE * EXTENT + box.size / 2.0
		body.add_child(shape)
	for shape in _prop_shapes:
		body.add_child(shape)
	_prop_shapes.clear()
	add_child(body)
	_build_occluders()
	queue_redraw()


## DIAGONAL_*: the walls are the parts of the room outside every corridor:
## for each side of each corridor, the room square cut by the corridor
## edges (convex shapes: 2 for one corridor, 4 wedges for the X). Rocks
## are still squares. Each wall shape collides and casts shadows.
func _build_diagonal_body() -> void:
	var square := PackedVector2Array([Vector2(-EXTENT, -EXTENT), Vector2(EXTENT, -EXTENT),
		Vector2(EXTENT, EXTENT), Vector2(-EXTENT, EXTENT)])
	var normals := _diagonal_normals()
	for combo in 1 << normals.size():
		var polygon := square
		for i in normals.size():
			var side := 1.0 if combo & (1 << i) else -1.0
			polygon = _clip(polygon, normals[i] * side, DIAGONAL_HALF_WIDTH)
		if polygon.size() >= 3:
			_wall_polygons.append(_clockwise(polygon))
	var body := StaticBody2D.new()
	body.collision_layer = 1 << 0
	body.collision_mask = 0
	for polygon in _wall_polygons:
		var shape := CollisionShape2D.new()
		var convex := ConvexPolygonShape2D.new()
		convex.points = polygon
		shape.shape = convex
		body.add_child(shape)
	# The room's outer edge (the corridors run into it).
	for i in 4:
		var edge := CollisionShape2D.new()
		var segment := SegmentShape2D.new()
		segment.a = square[i] * (1.0 - float(CELL) / EXTENT)
		segment.b = square[(i + 1) % 4] * (1.0 - float(CELL) / EXTENT)
		edge.shape = segment
		body.add_child(edge)
	for i in _rects.size():
		if _is_rock[i] and is_painted():
			continue  # props collide with their bases (_prop_shapes), not their squares
		var rect := _rects[i]
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(rect.size * CELL)
		shape.shape = box
		shape.position = Vector2(rect.position * CELL) - Vector2.ONE * EXTENT + box.size / 2.0
		body.add_child(shape)
	for shape in _prop_shapes:
		body.add_child(shape)
	_prop_shapes.clear()
	add_child(body)
	_build_occluders()
	for polygon in _wall_polygons:
		var occluder_polygon := OccluderPolygon2D.new()
		occluder_polygon.cull_mode = OccluderPolygon2D.CULL_COUNTER_CLOCKWISE
		occluder_polygon.polygon = polygon
		var occluder := LightOccluder2D.new()
		occluder.occluder = occluder_polygon
		add_child(occluder)
	queue_redraw()


## The part of a convex polygon where point.dot(normal) >= offset.
static func _clip(polygon: PackedVector2Array, normal: Vector2, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var da := a.dot(normal) - offset
		var db := b.dot(normal) - offset
		if da >= 0.0:
			out.append(a)
		if (da >= 0.0) != (db >= 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


## Same turning order as the wall rectangles (their shadows use it).
static func _clockwise(polygon: PackedVector2Array) -> PackedVector2Array:
	var area := 0.0
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		area += a.x * b.y - b.x * a.y
	if area < 0.0:
		polygon.reverse()
	return polygon


## DIAGONAL_*: the wall edges that face a corridor, as [from, to, facing]
## (facing points from the wall into the corridor).
func _diagonal_faces() -> Array:
	var faces := []
	for polygon in _wall_polygons:
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			for normal in _diagonal_normals():
				var da := a.dot(normal)
				var db := b.dot(normal)
				if absf(absf(da) - DIAGONAL_HALF_WIDTH) < 0.5 and absf(absf(db) - DIAGONAL_HALF_WIDTH) < 0.5 and signf(da) == signf(db):
					faces.append([a, b, -normal * signf(da)])
	return faces


## The round hall: a ring of wall segments and a circle per pillar or
## statue. They're drawn by StageProp sprites (so they sort with the
## characters: you can stand behind one); none of them block light.
const CIRCLE_SEGMENTS := 96

func _build_circle_body() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1 << 0
	body.collision_mask = 0
	var ring := ConcavePolygonShape2D.new()
	var points := PackedVector2Array()
	for i in CIRCLE_SEGMENTS:
		points.append(Vector2.RIGHT.rotated(TAU * i / CIRCLE_SEGMENTS) * CIRCLE_RADIUS)
		points.append(Vector2.RIGHT.rotated(TAU * (i + 1) / CIRCLE_SEGMENTS) * CIRCLE_RADIUS)
	ring.segments = points
	var ring_shape := CollisionShape2D.new()
	ring_shape.shape = ring
	body.add_child(ring_shape)
	light_mask = Lighting.WALL_LAYER
	for pillar in get_pillars():
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = PILLAR_RADIUS
		shape.shape = circle
		shape.position = pillar
		body.add_child(shape)
		var statue := StageProp.make("reaper_pillar" if pillar.length() < HOURGLASS_RING - 1.0 else "hourglass_statue", "south", Vector2(22, 7))
		statue.position = pillar + Vector2(0, PILLAR_RADIUS * 0.5)
		_pillar_nodes.append(statue)
	# Round the rim (walk-over decoration): soul braziers by the hourglasses,
	# coffins and skull candles between them.
	for i in 4:
		var side := Vector2.RIGHT.rotated(TAU / 4.0 * i)
		for k in [-1, 1]:
			var brazier := StageProp.make("soul_brazier", "south", Vector2(10, 3))
			brazier.position = side * (HOURGLASS_RING + 12.0) + side.orthogonal() * 44.0 * k
			_pillar_nodes.append(brazier)
		for angle in [TAU / 8.0 - 0.22, TAU / 8.0 + 0.22]:
			var spot := side.rotated(angle) * (CIRCLE_RADIUS - 34.0)
			var name_ := "open_coffin" if randf() < 0.5 else "skull_candles"
			var prop := StageProp.make(name_, StageProp.DIRECTIONS.pick_random(), Vector2(14, 4))
			prop.position = spot
			_pillar_nodes.append(prop)
	add_child(body)
	_add_pillars.call_deferred()
	queue_redraw()


var _pillar_nodes: Array[Node2D] = []


## Pillars go into the world (the y-sorted parent), not the arena.
func _add_pillars() -> void:
	for column in _pillar_nodes:
		if get_parent() != null:
			get_parent().add_child(column)
	_pillar_nodes.clear()


## Walls and rocks block light: each rectangle casts a shadow away from
## lights. Only the far sides cast (cull mode), so a lit wall face stays lit.
func _build_occluders() -> void:
	light_mask = Lighting.WALL_LAYER
	for i in _rects.size():
		if _is_rock[i] and is_painted():
			continue  # garden props don't block light
		var rect := _rects[i]
		var area := Rect2(Vector2(rect.position * CELL) - Vector2.ONE * EXTENT, Vector2(rect.size * CELL))
		var polygon := OccluderPolygon2D.new()
		polygon.cull_mode = OccluderPolygon2D.CULL_COUNTER_CLOCKWISE
		polygon.polygon = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y),
			area.end, Vector2(area.position.x, area.end.y)])
		var occluder := LightOccluder2D.new()
		occluder.occluder = polygon
		add_child(occluder)


## Torches on wall faces that look into the room (one every few squares,
## mostly near where you play) and, in open fields, braziers on the floor.
## Uses the room's seed (call after reseeding), so a room always looks the same.
const TORCH_SPACING := 7  # squares between torches
const TORCH_AREA := 40    # squares from the middle that get torches
const BRAZIER_SPACING := 11

func place_torches() -> Array[Torch]:
	var torches: Array[Torch] = []
	if layout == MapNode.Layout.REAPER_CIRCLE:
		# Braziers around the rim, between the pillars, and two by the middle.
		for i in 8:
			var brazier := Torch.new()
			brazier.brazier = true
			brazier.position = Vector2.RIGHT.rotated(TAU * i / 8.0 + TAU / 16.0) * (CIRCLE_RADIUS - 28.0)  # between the statues
			torches.append(brazier)
		for x in [-90.0, 90.0]:
			var brazier := Torch.new()
			brazier.brazier = true
			brazier.position = Vector2(x, 40.0)
			torches.append(brazier)
		_add_torches(torches)
		return torches
	if is_diagonal():
		_place_diagonal_torches(torches)
	var middle := SIZE / 2
	var rock_cells := {}
	for i in _rects.size():
		if _is_rock[i]:
			for y in range(_rects[i].position.y, _rects[i].end.y):
				for x in range(_rects[i].position.x, _rects[i].end.x):
					rock_cells[Vector2i(x, y)] = true
	var used := {}
	for y in range(maxi(middle - TORCH_AREA, 1), mini(middle + TORCH_AREA, SIZE - 1)):
		for x in range(maxi(middle - TORCH_AREA, 1), mini(middle + TORCH_AREA, SIZE - 1)):
			var cell := Vector2i(x, y)
			if is_diagonal():
				break  # wall torches go along the slanted walls instead
			if not is_cell_blocked(cell) or rock_cells.has(cell):
				continue
			# A wall square with open floor below it or beside it (a face you can see).
			var face := Vector2i.ZERO
			for side in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if not is_cell_blocked(cell + side):
					face = side
					break
			if face == Vector2i.ZERO:
				continue
			var bucket := Vector2i(floori(float(x) / TORCH_SPACING), floori(float(y) / TORCH_SPACING))
			if used.has(bucket) or randf() < 0.35:
				continue
			used[bucket] = true
			var torch := Torch.new()
			torch.facing = Vector2(face)
			torch.position = cell_to_world(cell) + Vector2(face) * (CELL / 2.0 - 4.0)
			torches.append(torch)
	# Open ground far from walls stays dark otherwise: braziers.
	for by in range(-TORCH_AREA / BRAZIER_SPACING, TORCH_AREA / BRAZIER_SPACING + 1):
		for bx in range(-TORCH_AREA / BRAZIER_SPACING, TORCH_AREA / BRAZIER_SPACING + 1):
			if randf() < 0.45 or (bx == 0 and by == 0):
				continue
			var spot := Vector2(bx, by) * BRAZIER_SPACING * CELL + Vector2(randf_range(-3, 3), randf_range(-3, 3)) * CELL
			if not is_walkable(spot, 14.0):
				continue
			var nearest_wall := INF
			for torch in torches:
				nearest_wall = minf(nearest_wall, torch.position.distance_to(spot))
			if nearest_wall < BRAZIER_SPACING * CELL * 0.6:
				continue
			var brazier := Torch.new()
			brazier.brazier = true
			brazier.position = spot
			torches.append(brazier)
	_add_torches(torches)
	return torches


## DIAGONAL_*: wall torches every few squares along the slanted walls that
## face down into a corridor (you see their front; walls below the corridor
## show their top, so they get none: the braziers light those parts).
func _place_diagonal_torches(torches: Array[Torch]) -> void:
	var step := TORCH_SPACING * CELL
	var reach := TORCH_AREA * CELL
	for face in _diagonal_faces():
		var from: Vector2 = face[0]
		var to: Vector2 = face[1]
		var facing: Vector2 = face[2]
		if facing.y <= 0.0:
			continue
		var length := from.distance_to(to)
		var along := fposmod(-from.dot((to - from).normalized()), float(step))  # lined up on the room's middle
		while along < length:
			var spot := from.lerp(to, along / length)
			along += step
			if spot.length() > reach or not is_walkable(spot + facing * 12.0, 6.0) or randf() < 0.25:
				continue
			var torch := Torch.new()
			torch.facing = Vector2.DOWN
			torch.position = spot - facing * 2.0
			torches.append(torch)


## Wall torches go on the walls (under everyone); standing ones join the
## room's y-sorted world, so you walk behind or in front of them.
func _add_torches(torches: Array[Torch]) -> void:
	for torch in torches:
		if torch.brazier and get_parent() != null:
			torch.position += position
			get_parent().add_child(torch)
		else:
			add_child(torch)


## The round hall: dark rock all around a circle of floor, a lit stone
## rim, and a faint green ritual circle carved into the floor.
const CIRCLE_RIM_COLOUR := Color(0.4, 0.37, 0.42)
const RITUAL_COLOUR := Color(0.35, 1.0, 0.55, 0.13)

func _draw_circle_hall() -> void:
	var far := float(EXTENT) * 1.5
	draw_arc(Vector2.ZERO, (CIRCLE_RADIUS + far) / 2.0, 0.0, TAU, 160, WALL_COLOUR.darkened(0.35), far - CIRCLE_RADIUS)
	draw_arc(Vector2.ZERO, CIRCLE_RADIUS + 7.0, 0.0, TAU, 160, CIRCLE_RIM_COLOUR, 14.0)
	draw_arc(Vector2.ZERO, CIRCLE_RADIUS + 1.5, 0.0, TAU, 160, CIRCLE_RIM_COLOUR.lightened(0.25), 3.0)
	draw_arc(Vector2.ZERO, CIRCLE_RADIUS + 14.0, 0.0, TAU, 160, CIRCLE_RIM_COLOUR.darkened(0.5), 2.0)
	# Flagstone rings and spokes on the floor.
	for ring in [120.0, 230.0, 345.0]:
		draw_arc(Vector2.ZERO, ring, 0.0, TAU, 128, Color(0, 0, 0, 0.18), 2.0)
	for i in 16:
		var direction := Vector2.RIGHT.rotated(TAU * i / 16.0 + TAU / 32.0)
		draw_line(direction * 120.0, direction * (CIRCLE_RADIUS - 2.0), Color(0, 0, 0, 0.12), 2.0)
	# The ritual circle: two rings, a five-pointed star and rune ticks.
	draw_arc(Vector2.ZERO, 105.0, 0.0, TAU, 96, RITUAL_COLOUR, 2.0)
	draw_arc(Vector2.ZERO, 92.0, 0.0, TAU, 96, RITUAL_COLOUR, 1.0)
	var star := PackedVector2Array()
	for k in 6:
		star.append(Vector2.UP.rotated(TAU * (k * 2 % 5) / 5.0) * 92.0)
	draw_polyline(star, RITUAL_COLOUR, 1.5)
	for k in 24:
		var direction := Vector2.RIGHT.rotated(TAU * k / 24.0)
		draw_line(direction * 94.0, direction * 103.0, RITUAL_COLOUR, 1.0)


func _draw() -> void:
	if layout == MapNode.Layout.REAPER_CIRCLE:
		_draw_circle_hall()
		return
	if is_diagonal():
		_draw_diagonal_walls()
	for i in _rects.size():
		var rect := Rect2(Vector2(_rects[i].position * CELL) - Vector2.ONE * EXTENT, Vector2(_rects[i].size * CELL))
		if _is_rock[i] and is_painted():
			continue  # props draw themselves
		var colour := ROCK_COLOUR if _is_rock[i] else WALL_COLOUR
		draw_rect(rect, colour)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3)), colour.lightened(0.25))  # lit top edge
		draw_rect(rect, colour.darkened(0.45), false, 1.0)


## DIAGONAL_*: the wall shapes, with a lit rim along every face that looks
## into a corridor (like the lit top edge of the square walls).
func _draw_diagonal_walls() -> void:
	for polygon in _wall_polygons:
		draw_colored_polygon(polygon, WALL_COLOUR)
	for face in _diagonal_faces():
		var from: Vector2 = face[0]
		var to: Vector2 = face[1]
		var facing: Vector2 = face[2]
		# A band of wall face (lighter on walls you see from the front).
		var rim := 12.0 if facing.y > 0.0 else 5.0
		var shade := WALL_COLOUR.lightened(0.12) if facing.y > 0.0 else WALL_COLOUR.darkened(0.15)
		draw_colored_polygon(PackedVector2Array([from, to, to - facing * rim, from - facing * rim]), shade)
		draw_line(from - facing * 1.5, to - facing * 1.5, WALL_COLOUR.lightened(0.3), 3.0)
		draw_line(from - facing * rim, to - facing * rim, WALL_COLOUR.darkened(0.3), 1.0)
		draw_line(from, to, WALL_COLOUR.darkened(0.45), 1.0)


# --- GARDEN / GRAVEYARD --------------------------------------------------------
## Painted rooms: a tile floor (StageFloor) and sprite props (StageProp)
## standing on blocked squares, instead of grey rocks.
##   GARDEN    - you start in a fenced octagonal courtyard with an opening
##               north and south: enemies walk round to the gaps to reach
##               you. Paths lead out of the gaps into an overgrown garden.
##   GRAVEYARD - the Zombie Lord's room: a ruined crypt north of the start,
##               rows of graves, gibbets and corpse carts.

func is_painted() -> bool:
	return layout == MapNode.Layout.GARDEN or layout == MapNode.Layout.GRAVEYARD


const GARDEN_TILESET := "gloom_path"
## Squares from the middle that get props.
const GARDEN_SPREAD := 34
const PLAZA_RADIUS := 4.5
const PATH_HALF_WIDTH := 1.0

## The courtyard (pixels): the octagon's inradius, fence pieces per side,
## and which pieces the north and south sides leave out (the openings).
const COURT_RADIUS := 224.0
const COURT_PIECES := 4
const COURT_GAP := [1, 2]
## No props this close to the courtyard's middle (pixels).
const COURT_CLEARANCE := COURT_RADIUS * 1.08 + 64.0

## Base of each solid prop (pixels, facing south): a number is a round
## base's radius, a Vector2 a rectangle (width along the prop, depth).
## Only the base is solid, so you can stand behind a tree or a statue (in
## the y-sorted world it then hides you), like the Reaper's pillars.
const BASES := {
	"dead_tree": 11.0, "praying_statue": 12.0, "pillar_broken": 12.0, "pillar_leaning": 12.0,
	"obelisk": 12.0, "stone_well": 22.0, "urn_planter": 9.0, "rubble": 12.0, "brazier": 9.0,
	"crate_stack": 12.0, "gibbet_cage": 9.0, "hourglass_statue": 16.0,
	"gravestone": Vector2(20, 8), "tilted_tombs": Vector2(34, 10), "lion_statue": Vector2(36, 14),
	"ruin_wall_piece": Vector2(52, 12), "sarcophagus": Vector2(46, 18), "wooden_cart": Vector2(50, 18),
	"barrels": Vector2(36, 14), "stone_bench": Vector2(42, 10), "open_grave": Vector2(46, 22),
	"corpse_cart": Vector2(50, 18), "crypt_ruin": Vector2(86, 40),
	"pot_clay": 13.0, "vase_tall": 8.0, "chest_iron": Vector2(40, 16),
}
## Contact shadow size per prop (default 14 x 5).
const SHADOWS := {
	"dead_tree": Vector2(22, 7), "stone_well": Vector2(24, 8), "lion_statue": Vector2(20, 6),
	"sarcophagus": Vector2(24, 7), "crypt_ruin": Vector2(46, 10), "wooden_cart": Vector2(24, 7),
	"corpse_cart": Vector2(24, 7), "open_grave": Vector2(0, 0), "gravestone": Vector2(11, 4),
	"urn_planter": Vector2(10, 4), "ruin_wall_piece": Vector2(26, 6), "tilted_tombs": Vector2(18, 5),
	"pot_clay": Vector2(16, 5), "chest_iron": Vector2(22, 6), "vase_tall": Vector2(10, 4),
}
## Things you walk over (no collision).
const GARDEN_DECOR := ["candle_cluster", "bone_pile"]
const GRAVEYARD_DECOR := ["bone_pile", "skull_candles", "candle_cluster"]
## GRAVEYARD: the crypt the Zombie Lord comes out of (squares above the start).
const CRYPT_DISTANCE := 11
## Fence piece length (post to post, pixels) for plots and the courtyard.
const FENCE_PIECE := 52.0
## Prefab groups per room, how far apart they stand, and lone props/decor.
const PREFAB_COUNT := 18
const PREFAB_SPACING := 250.0
## The one big prefab per room (a walled orchard or a great cemetery):
## its size in fence pieces, and how much farther other groups keep away.
const BIG_ACROSS := 11
const BIG_DEEP := 8
const BIG_SPACING := 560.0
const SINGLE_COUNT := 14
const DECOR_COUNT := 16

## 1 = flagstone at this square corner (vertex), (SIZE + 1)^2 values.
var _paths := PackedByteArray()
var _garden_plazas: Array[Vector3] = []
## Fence posts already standing (rounded points), shared by runs that meet.
var _fence_posts := {}
## Where the room's big prefab stands (INF if it didn't fit).
var big_prefab_centre := Vector2.INF
## Collision shapes for prop bases, added to the arena's body.
var _prop_shapes: Array[CollisionShape2D] = []


func _build_garden() -> void:
	_paint_garden_paths()
	var floor_layer := StageFloor.new()
	floor_layer.name = "Floor"
	floor_layer.light_mask = 1
	floor_layer.show_behind_parent = true  # under the arena's own walls
	floor_layer.paint(GARDEN_TILESET, _paths, SIZE, SIZE, -Vector2.ONE * EXTENT)
	add_child(floor_layer)
	if layout == MapNode.Layout.GARDEN:
		_build_court()
	else:
		_place_group([_piece("crypt_ruin", "south", Vector2.ZERO)], Vector2(0, -CRYPT_DISTANCE * CELL + 40.0), true)
	_place_garden_props()
	_add_pillars.call_deferred()


## The octagon's corners (pixels), flat sides facing up, down, left, right.
func _court_corners() -> Array[Vector2]:
	var corners: Array[Vector2] = []
	var reach := COURT_RADIUS / cos(PI / 8.0)
	for k in 8:
		corners.append(Vector2.RIGHT.rotated(PI / 8.0 + k * PI / 4.0) * reach)
	return corners


## GARDEN: fence pieces round the octagon with gaps north and south.
func _build_court() -> void:
	var corners := _court_corners()
	var pieces: Array = []
	for k in 8:
		var a := corners[k]
		var b := corners[(k + 1) % 8]
		for i in COURT_PIECES:
			if absf(b.y - a.y) < 1.0 and i in COURT_GAP:
				continue  # the openings
			pieces.append(_fence(a.lerp(b, float(i) / COURT_PIECES), a.lerp(b, float(i + 1) / COURT_PIECES)))
	_place_group(pieces, Vector2.ZERO, true)


# --- Prefabs ------------------------------------------------------------------
## A prefab is a list of pieces placed round a middle point: props (name,
## facing, offset of the base from the middle, solid or not) and fence
## runs (from, to). It's placed whole or not at all.

func _piece(name_: String, direction: String, offset: Vector2, solid := true) -> Dictionary:
	return {"name": name_, "direction": direction, "offset": offset, "solid": solid}


## A fence piece between two points (its sprite is picked by the slope).
func _fence(from: Vector2, to: Vector2) -> Dictionary:
	var along := to - from
	var direction := "south"
	if absf(along.x) < 1.0:
		direction = "east"
	elif absf(along.y) > 1.0:
		direction = "south-east" if along.x * along.y > 0.0 else "north-east"
	return {"name": "iron_fence", "direction": direction, "offset": (from + to) / 2.0, "solid": true,
		"from": from, "to": to}


## Fence round a plot `across` x `deep` pieces, with a gap (gate) in the
## middle of the front side (and the back, if `back_gate`), and the plot's
## contents in a row inside. `turn` swings the whole plot round its middle
## (PI / 4 or -PI / 4: a diagonal plot, built from the slanted fence pieces).
func _fenced_plot(across: int, deep: int, stones: Array, turn := 0.0, back_gate := false) -> Array:
	var w := across * FENCE_PIECE
	var h := deep * FENCE_PIECE
	var tl := Vector2(-w / 2.0, -h / 2.0)
	var pieces: Array = []
	for i in across:
		if not (back_gate and i == across / 2):
			pieces.append(_fence(tl + Vector2(i * FENCE_PIECE, 0), tl + Vector2((i + 1) * FENCE_PIECE, 0)))
		if i != across / 2:
			pieces.append(_fence(tl + Vector2(i * FENCE_PIECE, h), tl + Vector2((i + 1) * FENCE_PIECE, h)))
	for j in deep:
		pieces.append(_fence(tl + Vector2(0, j * FENCE_PIECE), tl + Vector2(0, (j + 1) * FENCE_PIECE)))
		pieces.append(_fence(tl + Vector2(w, j * FENCE_PIECE), tl + Vector2(w, (j + 1) * FENCE_PIECE)))
	var count := stones.size()
	for i in count:
		var x := -w / 2.0 + w * (i + 0.5) / count
		# Along the back fence, leaving the middle and the gate side open.
		pieces.append(_piece(stones[i], "south", Vector2(x, -h / 2.0 + 36.0)))
	return _turned(pieces, turn)


## The way a facing name looks (a unit vector on screen: south is down).
func _facing_vector(direction: String) -> Vector2:
	var index := StageProp.DIRECTIONS.find(direction)
	return Vector2.DOWN.rotated(-index * PI / 4.0) if index >= 0 else Vector2.DOWN


## The facing name nearest to a screen direction.
func _facing_name(way: Vector2) -> String:
	var index := roundi(-Vector2.DOWN.angle_to(way) / (PI / 4.0))
	return StageProp.DIRECTIONS[posmod(index, 8)]


## The pieces swung round the prefab's middle by `turn` (props turn to
## face the nearest of the 8 directions; fence runs pick their slant).
func _turned(pieces: Array, turn: float, face_gate := true) -> Array:
	if is_zero_approx(turn):
		return pieces
	var steps := roundi(turn / (PI / 4.0))
	var out: Array = []
	for piece: Dictionary in pieces:
		if piece.has("from"):
			out.append(_fence((piece["from"] as Vector2).rotated(turn), (piece["to"] as Vector2).rotated(turn)))
			continue
		# Props in a turned plot face its gate (the front side, turned).
		var direction: String = _facing_name(Vector2.DOWN.rotated(turn)) if face_gate else _facing_name(_facing_vector(piece["direction"]).rotated(turn))
		out.append(_piece(piece["name"], direction, (piece["offset"] as Vector2).rotated(turn), piece["solid"]))
	return out


## Headstones in a line along `angle`, all facing the same way, an urn at
## the end (a diagonal angle gives a slanted row).
func _grave_row(angle: float, count: int) -> Array:
	var along := Vector2.RIGHT.rotated(angle)
	var pieces: Array = []
	# Stones stand side by side, facing out of the row on the near side.
	var out := along.orthogonal()
	var facing := _facing_name(out if out.y > 0.0 else -out)
	for i in count:
		var name_: String = "tilted_tombs" if i % 3 == 1 else "gravestone"
		pieces.append(_piece(name_, facing, along * (i - (count - 1) / 2.0) * 50.0))
	pieces.append(_piece("vase_tall", "south", along * ((count + 1) / 2.0) * 50.0))
	pieces.append(_piece("candle_cluster", "south", along * ((count + 1) / 2.0) * 50.0 + Vector2(0, 18), false))
	return pieces


## The room's one big prefab: a fenced square BIG_ACROSS x BIG_DEEP pieces
## with gates front and back, filled with a grid of trees round a well
## (garden), or rows of graves round an obelisk (graveyard).
func _big_prefab() -> Array:
	var w := BIG_ACROSS * FENCE_PIECE
	var h := BIG_DEEP * FENCE_PIECE
	var pieces := _fenced_plot(BIG_ACROSS, BIG_DEEP, [], 0.0, true)
	var corners := [Vector2(-w / 2.0 - 40, -h / 2.0 - 8), Vector2(w / 2.0 + 40, -h / 2.0 - 8),
		Vector2(-w / 2.0 - 40, h / 2.0 + 30), Vector2(w / 2.0 + 40, h / 2.0 + 30)]
	if layout == MapNode.Layout.GRAVEYARD:
		# Graves line the fences, leaving the middle open to walk through:
		# a row along the back (split by the back gate), more down each side.
		for x: float in [-230.0, -170.0, -110.0, 110.0, 170.0, 230.0]:
			pieces.append(_piece("tilted_tombs" if absf(x) == 170.0 else "gravestone", "south", Vector2(x, -h / 2.0 + 36.0)))
		for side: float in [-1.0, 1.0]:
			for y: float in [-70.0, 0.0, 70.0]:
				pieces.append(_piece("gravestone" if y != 0.0 else "tilted_tombs", "south", Vector2(side * (w / 2.0 - 34.0), y)))
			pieces.append(_piece("sarcophagus", "south", Vector2(side * 196.0, h / 2.0 - 30.0)))
			pieces.append(_piece("obelisk", "south", Vector2(side * 52.0, -h / 2.0 + 30.0)))
		pieces.append(_piece("skull_candles", "south", Vector2(0, -h / 2.0 + 60.0), false))
		pieces.append(_piece("pot_clay", "south", Vector2(-252, h / 2.0 - 34.0)))
		pieces.append(_piece("chest_iron", "south", Vector2(250, h / 2.0 - 34.0)))
		for corner: Vector2 in corners:
			pieces.append(_piece("dead_tree", "south", corner))
	else:
		# An orchard: trees in the four quarters round a well.
		for y: float in [-120.0, 110.0]:
			for x: float in [-210.0, -110.0, 110.0, 210.0]:
				pieces.append(_piece("dead_tree", ["south", "south-east", "south-west"].pick_random(), Vector2(x, y)))
		pieces.append(_piece("stone_well", "south", Vector2(0, -10)))
		pieces.append(_piece("pot_clay", "south", Vector2(-60, 20)))
		pieces.append(_piece("pot_clay", "south", Vector2(60, -30)))
		pieces.append(_piece("stone_bench", "south", Vector2(-170, 0)))
		pieces.append(_piece("stone_bench", "south", Vector2(170, 0)))
		pieces.append(_piece("chest_iron", "south", Vector2(250, 172)))
		for corner: Vector2 in corners:
			pieces.append(_piece("vase_tall", "south", corner))
	return pieces


## Two parallel rows of trees along `angle` (an avenue to walk down).
func _tree_avenue(angle: float, per_row: int) -> Array:
	var along := Vector2.RIGHT.rotated(angle)
	var across := along.orthogonal()
	var pieces: Array = []
	for side: float in [-1.0, 1.0]:
		for i in per_row:
			var spot := along * (i - (per_row - 1) / 2.0) * 76.0 + across * side * 64.0
			pieces.append(_piece("dead_tree", ["south", "south-east", "south-west"].pick_random(), spot))
	return pieces


func _garden_prefabs() -> Array:
	var angle: float = [0.0, PI / 2.0, PI / 4.0, -PI / 4.0].pick_random()
	return [
		_fenced_plot(4, 3, ["gravestone", "gravestone", "gravestone"]),
		_fenced_plot(5, 3, ["gravestone", "praying_statue", "praying_statue", "gravestone"]),
		_tree_avenue(angle, 4),
		_tree_avenue(angle, 3),
		# A row of hooded statues with candles at their feet.
		[_piece("praying_statue", "south", Vector2(-60, 0)), _piece("praying_statue", "south", Vector2(0, -8)),
			_piece("praying_statue", "south", Vector2(60, 0)), _piece("candle_cluster", "south", Vector2(-60, 20), false),
			_piece("candle_cluster", "south", Vector2(60, 20), false)],
		# A shrine: an obelisk ringed by urns.
		[_piece("obelisk", "south", Vector2.ZERO), _piece("urn_planter", "south", Vector2(-46, -36)),
			_piece("urn_planter", "south", Vector2(46, -36)), _piece("urn_planter", "south", Vector2(-46, 36)),
			_piece("urn_planter", "south", Vector2(46, 36)), _piece("candle_cluster", "south", Vector2(0, 26), false)],
		# A ruined corner: two wall pieces in an L, a broken column, rubble.
		[_piece("ruin_wall_piece", "south", Vector2(-26, 0)), _piece("ruin_wall_piece", "east", Vector2(6, 56)),
			_piece("pillar_broken", "south", Vector2(-76, 4)), _piece("rubble", "south", Vector2(44, 24)),
			_piece("pillar_leaning", "south-west", Vector2(-40, 70))],
		# Two lions guarding a way through.
		[_piece("lion_statue", "east", Vector2(-58, 0)), _piece("lion_statue", "west", Vector2(58, 0)),
			_piece("urn_planter", "south", Vector2(-58, -48)), _piece("urn_planter", "south", Vector2(58, -48))],
		# A well with barrels and a cart.
		[_piece("stone_well", "south", Vector2.ZERO), _piece("barrels", "south", Vector2(60, -16)),
			_piece("wooden_cart", "south-west", Vector2(-70, 18)), _piece("crate_stack", "south", Vector2(46, 34))],
		# A bench under two trees.
		[_piece("stone_bench", "south", Vector2.ZERO), _piece("dead_tree", "south", Vector2(-58, -20)),
			_piece("dead_tree", "south-west", Vector2(58, -20))],
		# Slanted plots and a slanted row of headstones.
		_fenced_plot(4, 3, ["gravestone", "urn_planter", "gravestone"], PI / 4.0),
		_fenced_plot(4, 3, ["praying_statue", "gravestone", "praying_statue"], -PI / 4.0),
		_grave_row([PI / 4.0, -PI / 4.0].pick_random(), 4),
		# A trader's stash: a cart, a chest and pots.
		[_piece("wooden_cart", "south-east", Vector2(-40, 0)), _piece("chest_iron", "south", Vector2(44, -14)),
			_piece("pot_clay", "south", Vector2(30, 34)), _piece("pot_clay", "south", Vector2(72, 24)),
			_piece("barrels", "south", Vector2(-20, -52))],
		# Tall urns flanking a statue, pots at its feet.
		[_piece("praying_statue", "south", Vector2.ZERO), _piece("vase_tall", "south", Vector2(-40, 4)),
			_piece("vase_tall", "south", Vector2(40, 4)), _piece("pot_clay", "south", Vector2(-28, 44)),
			_piece("pot_clay", "south", Vector2(28, 44))],
	]


func _graveyard_prefabs() -> Array:
	var angle: float = [0.0, PI / 2.0, PI / 4.0, -PI / 4.0].pick_random()
	return [
		_fenced_plot(4, 3, ["tilted_tombs", "gravestone", "tilted_tombs"]),
		_fenced_plot(5, 3, ["gravestone", "gravestone", "gravestone", "gravestone"]),
		_fenced_plot(3, 3, ["open_grave", "open_grave"]),
		_tree_avenue(angle, 3),
		# Freshly dug graves in a row, a gibbet at the end.
		[_piece("open_grave", "south", Vector2(-64, 0)), _piece("open_grave", "south", Vector2(0, 0)),
			_piece("open_grave", "south", Vector2(64, 0)), _piece("gibbet_cage", "south", Vector2(118, -6))],
		# A corpse cart left by a heap of rubble.
		[_piece("corpse_cart", "south-east", Vector2.ZERO), _piece("rubble", "south", Vector2(60, 10)),
			_piece("bone_pile", "south", Vector2(-40, 30), false)],
		# Two sarcophagi side by side, candles in front.
		[_piece("sarcophagus", "south", Vector2(-36, 0)), _piece("sarcophagus", "south", Vector2(36, 0)),
			_piece("skull_candles", "south", Vector2(0, 26), false)],
		# Rows of headstones.
		[_piece("gravestone", "south", Vector2(-56, -30)), _piece("gravestone", "south", Vector2(0, -30)),
			_piece("gravestone", "south", Vector2(56, -30)), _piece("tilted_tombs", "south", Vector2(-28, 30)),
			_piece("tilted_tombs", "south", Vector2(28, 30))],
		# Hooded mourners.
		[_piece("praying_statue", "south", Vector2(-40, 0)), _piece("praying_statue", "south", Vector2(40, 0)),
			_piece("skull_candles", "south", Vector2(0, 18), false)],
		# Slanted plots and slanted rows of headstones.
		_fenced_plot(4, 3, ["gravestone", "tilted_tombs", "gravestone"], PI / 4.0),
		_fenced_plot(5, 3, ["gravestone", "vase_tall", "vase_tall", "gravestone"], -PI / 4.0),
		_grave_row(PI / 4.0, 5),
		_grave_row(-PI / 4.0, 4),
		# Grave goods: a sarcophagus with a chest and pots beside it.
		[_piece("sarcophagus", "south", Vector2.ZERO), _piece("chest_iron", "south", Vector2(64, 6)),
			_piece("pot_clay", "south", Vector2(-56, 4)), _piece("vase_tall", "south", Vector2(-40, -30)),
			_piece("vase_tall", "south", Vector2(40, -30))],
	]


func _place_garden_props() -> void:
	var middle := Vector2.ZERO
	var reach := GARDEN_SPREAD * CELL
	var prefabs := _graveyard_prefabs() if layout == MapNode.Layout.GRAVEYARD else _garden_prefabs()
	var centres: Array[Vector2] = []
	# The big one first, while there's room for it (others keep farther off).
	var big := Vector2.INF
	big_prefab_centre = Vector2.INF
	for i in 300:
		var spot := Vector2(randf_range(-reach, reach), randf_range(-reach, reach)) * 0.8
		if spot.length() > COURT_CLEARANCE + 360.0 and _place_group(_big_prefab(), spot, false):
			big = spot
			big_prefab_centre = spot
			centres.append(spot)
			break
	var tries := 0
	while centres.size() < PREFAB_COUNT and tries < PREFAB_COUNT * 40:
		tries += 1
		var spot := middle + Vector2(randf_range(-reach, reach), randf_range(-reach, reach))
		var crowded := big.distance_to(spot) < BIG_SPACING if big != Vector2.INF else false
		for other in centres:
			crowded = crowded or other.distance_to(spot) < PREFAB_SPACING
		if crowded:
			continue
		# Mostly a different prefab each time (tree avenues get a new heading).
		if tries % 5 == 0:
			prefabs = _graveyard_prefabs() if layout == MapNode.Layout.GRAVEYARD else _garden_prefabs()
		if _place_group(prefabs.pick_random(), spot, false):
			centres.append(spot)
	# A few lone props and some decoration between the groups.
	var singles := ["dead_tree", "rubble", "gravestone", "urn_planter", "pillar_broken"]
	if layout == MapNode.Layout.GRAVEYARD:
		singles = ["dead_tree", "rubble", "gravestone", "tilted_tombs", "gibbet_cage"]
	var decor: Array = GRAVEYARD_DECOR if layout == MapNode.Layout.GRAVEYARD else GARDEN_DECOR
	var singles_left := SINGLE_COUNT
	for i in SINGLE_COUNT * 6:
		if singles_left <= 0:
			break
		var spot := Vector2(randf_range(-reach, reach), randf_range(-reach, reach))
		var crowded := false
		for other in centres:
			crowded = crowded or other.distance_to(spot) < PREFAB_SPACING * 0.5
		if not crowded and _place_group([_piece(singles.pick_random(), StageProp.DIRECTIONS.pick_random(), Vector2.ZERO)], spot, false):
			centres.append(spot)
			singles_left -= 1
	for i in DECOR_COUNT:
		var spot := Vector2(randf_range(-reach, reach), randf_range(-reach, reach))
		_place_group([_piece(decor.pick_random(), StageProp.DIRECTIONS.pick_random(), Vector2.ZERO, false)], spot, false)


## Places a prefab (all its pieces) round `centre` if every solid piece's
## squares and a ring of 1 round them are free, off the flagstones and
## away from the start. `forced` skips the checks (the courtyard, crypt).
func _place_group(pieces: Array, centre: Vector2, forced: bool) -> bool:
	var cells_per_piece: Array = []
	for piece: Dictionary in pieces:
		var cells := _piece_cells(piece, centre)
		cells_per_piece.append(cells)
		if forced:
			continue
		for cell: Vector2i in cells:
			if _on_path(cell) or _near_start(cell):
				return false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if is_cell_blocked(cell + Vector2i(dx, dy)):
						return false
		if cells.is_empty() and (is_cell_blocked(world_to_cell(centre + piece["offset"])) or _near_start(world_to_cell(centre + piece["offset"]))):
			return false
	for i in pieces.size():
		var piece: Dictionary = pieces[i]
		var name_: String = piece["name"]
		if piece.has("from"):
			_pillar_nodes.append_array(Fence.build(centre + piece["from"], centre + piece["to"], _fence_posts))
			for cell: Vector2i in cells_per_piece[i]:
				_block_prop_cell(cell)
			_prop_shapes.append(_base_shape(piece, centre))
			continue
		var prop := StageProp.make(name_, piece["direction"], SHADOWS.get(name_, Vector2(14, 5) if piece["solid"] else Vector2(9, 3)))
		prop.position = centre + piece["offset"]
		_pillar_nodes.append(prop)
		for cell: Vector2i in cells_per_piece[i]:
			_block_prop_cell(cell)
		if piece["solid"]:
			_prop_shapes.append(_base_shape(piece, centre))
	return true


## Squares a solid piece blocks for paths and projectiles: every square its
## base touches (fence runs: squares along the run, joined edge to edge).
func _piece_cells(piece: Dictionary, centre: Vector2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not piece["solid"]:
		return cells
	if piece.has("from"):
		var from: Vector2 = centre + piece["from"]
		var to: Vector2 = centre + piece["to"]
		var steps := ceili(from.distance_to(to) / 4.0)
		var last := Vector2i(-1, -1)
		for i in steps + 1:
			var cell := world_to_cell(from.lerp(to, float(i) / steps))
			if last.x >= 0 and cell.x != last.x and cell.y != last.y and not Vector2i(cell.x, last.y) in cells:
				cells.append(Vector2i(cell.x, last.y))
			if not cell in cells:
				cells.append(cell)
			last = cell
		return cells
	var shape := _base_shape(piece, centre)
	var reach := 48.0
	var foot: Vector2 = centre + piece["offset"]
	var first := world_to_cell(foot - Vector2.ONE * reach)
	var last_cell := world_to_cell(foot + Vector2.ONE * reach)
	for y in range(first.y, last_cell.y + 1):
		for x in range(first.x, last_cell.x + 1):
			if _shape_touches_cell(shape, Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	var own := world_to_cell(foot - Vector2(0, 4))
	if not own in cells:
		cells.append(own)
	return cells


## The solid base of a piece: a circle, or a rectangle turned to the
## prop's facing; fence runs are thin bars along the run.
func _base_shape(piece: Dictionary, centre: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var foot: Vector2 = centre + piece["offset"]
	if piece.has("from"):
		var from: Vector2 = centre + piece["from"]
		var to: Vector2 = centre + piece["to"]
		var bar := RectangleShape2D.new()
		bar.size = Vector2(from.distance_to(to) + 6.0, 10.0)
		shape.shape = bar
		shape.position = (from + to) / 2.0
		shape.rotation = from.angle_to_point(to)
		return shape
	var base: Variant = BASES.get(piece["name"], 10.0)
	if base is float:
		var circle := CircleShape2D.new()
		circle.radius = base
		shape.shape = circle
		shape.position = foot - Vector2(0, base * 0.5)
		return shape
	var size: Vector2 = base
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	match piece["direction"]:
		"east", "west":
			shape.rotation = PI / 2.0
		# A prop facing south-east is seen turned: its long side runs up-right.
		"south-east", "north-west":
			shape.rotation = -PI / 4.0
		"north-east", "south-west":
			shape.rotation = PI / 4.0
	# The base sits just above the foot point, its long side facing you.
	var depth := size.y if absf(shape.rotation) < 0.1 else (size.x if absf(absf(shape.rotation) - PI / 2.0) < 0.1 else (size.x + size.y) / 2.0)
	shape.position = foot - Vector2(0, depth * 0.5)
	return shape


func _shape_touches_cell(shape: CollisionShape2D, cell: Vector2i) -> bool:
	# The square's middle, and points 10 px in from its corners.
	var middle := cell_to_world(cell)
	for corner in [Vector2.ZERO, Vector2(-6, -6), Vector2(6, -6), Vector2(-6, 6), Vector2(6, 6)]:
		var local: Vector2 = (middle + corner - shape.position).rotated(-shape.rotation)
		if shape.shape is CircleShape2D:
			if local.length() <= (shape.shape as CircleShape2D).radius:
				return true
		else:
			var half: Vector2 = (shape.shape as RectangleShape2D).size / 2.0
			if absf(local.x) <= half.x and absf(local.y) <= half.y:
				return true
	return false


func _block_prop_cell(cell: Vector2i) -> void:
	if _rock_cells.has(cell):
		return
	_set_blocked(cell)
	_rock_cells[cell] = true
	_rects.append(Rect2i(cell, Vector2i.ONE))
	_is_rock.append(true)


## Flagstones: GARDEN paves the courtyard and runs paths out of both
## openings (straight on and diagonally, with small plazas); GRAVEYARD has
## a plaza at the start and paths winding off in all directions.
func _paint_garden_paths() -> void:
	var row := SIZE + 1
	_paths.resize(row * row)
	var middle := Vector2(SIZE / 2, SIZE / 2)
	var plazas: Array[Vector3] = []
	var lines: Array[PackedVector2Array] = []
	var starts: Array = []  # [start vertex, angle]
	if layout == MapNode.Layout.GARDEN:
		var gap := COURT_RADIUS / CELL
		for angle: float in [270.0, 225.0, 315.0]:
			starts.append([middle + Vector2(0, -gap), angle])
		for angle: float in [90.0, 45.0, 135.0]:
			starts.append([middle + Vector2(0, gap), angle])
	else:
		plazas.append(Vector3(middle.x, middle.y, 3.0))
		# Three paths off into the graves (the crypt is to the north).
		for angle: float in [90.0 + randf_range(-15, 15), 45.0, 135.0]:
			starts.append([middle, angle])
		# The yard in front of the crypt.
		plazas.append(Vector3(middle.x, middle.y - CRYPT_DISTANCE + 3, 2.5))
	for start: Array in starts:
		var point: Vector2 = start[0]
		var direction := Vector2.RIGHT.rotated(deg_to_rad(start[1]))
		var line := PackedVector2Array([point])
		var length := randf_range(26.0, 42.0)
		var travelled := 0.0
		while travelled < length:
			var step := randf_range(5.0, 9.0)
			# Mostly straight; now and then a 45-degree kink and back.
			var turn := 0.0 if randf() < 0.6 or travelled < 4.0 else (PI / 4.0 if randf() < 0.5 else -PI / 4.0)
			point += direction.rotated(turn) * step
			line.append(point)
			travelled += step
		lines.append(line)
		var stop := line[randi_range(2, line.size() - 1)]
		plazas.append(Vector3(stop.x, stop.y, randf_range(2.5, 3.6)))
	var court := _court_corners()
	for y in row:
		for x in row:
			var v := Vector2(x, y)
			var on := false
			if layout == MapNode.Layout.GARDEN:
				var world := (v - middle) * CELL
				on = _in_octagon(world, COURT_RADIUS - 6.0)
			if not on:
				for plaza in plazas:
					if v.distance_to(Vector2(plaza.x, plaza.y)) <= plaza.z:
						on = true
						break
			if not on:
				for line in lines:
					for i in line.size() - 1:
						if Geometry2D.get_closest_point_to_segment(v, line[i], line[i + 1]).distance_to(v) <= PATH_HALF_WIDTH:
							on = true
							break
					if on:
						break
			_paths[y * row + x] = 1 if on else 0
	_garden_plazas = plazas


func _in_octagon(point: Vector2, inradius: float) -> bool:
	return absf(point.x) <= inradius and absf(point.y) <= inradius \
		and absf(point.x) + absf(point.y) <= inradius * sqrt(2.0)


func _on_path(cell: Vector2i) -> bool:
	var row := SIZE + 1
	for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var v: Vector2i = cell + corner
		if v.x < 0 or v.y < 0 or v.x > SIZE or v.y > SIZE:
			continue
		if _paths[v.y * row + v.x] == 1:
			return true
	return false


## Too close to the start for props (the courtyard, or room to fight).
func _near_start(cell: Vector2i) -> bool:
	var spot := cell_to_world(cell)
	if layout == MapNode.Layout.GARDEN:
		return spot.length() < COURT_CLEARANCE
	return spot.length() < (SAFE_RADIUS + 1) * CELL
