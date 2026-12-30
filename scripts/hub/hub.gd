extends Node2D
class_name Hub
## The hub: a round stone hall where every run starts.
##
## You walk around as the hero you last played (RunState.hero_index).
##  - Your other two heroes wait in the hall: talk to one (E) to play as it.
##  - At the top, up the steps on a raised platform under a great statue, is
##    the waypoint: stand on it to start a run.
##  - At the foot of the steps: the code tablet on the left (enter a code)
##    and the skull altar on the right (change the difficulty).
## The hero, difficulty and code are saved (RunState.save_profile), so the
## hub is set up the same way next time.

const RADIUS := 230.0
const WALL := 22.0
## The raised platform: x from -PLATFORM_HALF to PLATFORM_HALF, its top
## surface ends at PLATFORM_FRONT and its front face drops FACE pixels.
const PLATFORM_HALF := 96.0
const PLATFORM_FRONT := -112.0
const FACE := 14.0
## The steps up, in the middle of the front face.
const STEP_HALF := 26.0
const STEP_COUNT := 3
const STEP_DEPTH := 7.0
const WAYPOINT := Vector2(0, -160)
const STATUE := Vector2(0, -196)
const CODE_SPOT := Vector2(-66, -72)
const SKULL_SPOT := Vector2(66, -72)
const NPC_SPOTS: Array[Vector2] = [Vector2(-118, 40), Vector2(118, 40)]
const START := Vector2(0, 120)
const INTERACT_RADIUS := 26.0
## Stand this close to the waypoint's middle, for WAYPOINT_CHARGE seconds.
const WAYPOINT_RADIUS := 14.0
const WAYPOINT_CHARGE := 0.8
const WAYPOINT_COLOUR := Color(0.45, 0.8, 1.0)
const STONE := Color(0.3, 0.28, 0.33)
const STONE_DARK := Color(0.17, 0.15, 0.19)
const STONE_LIGHT := Color(0.44, 0.42, 0.48)

var player: BaseCharacter
var npcs: Array[HubHero] = []
var _time := 0.0
var _charge := 0.0
var _leaving := false
var _popup: CodeMenu
var _prompt: Label
var _info: Label
var _banner: Label
var _banner_time := 0.0
var _waypoint_fx: Node2D
var _statue: Node2D
var _tablet: Node2D
var _skull: Node2D
var _skull_light: PointLight2D
var _waypoint_light: PointLight2D
var _tablet_light: PointLight2D
## What E would do right now: {"pos", "prompt", "action"} or empty.
var _focus: Dictionary = {}

static var _hero_names: Dictionary = {}


## "Witch", "Ranger" or "Barbarian" for an index into RunState.heroes.
static func hero_name_of(index: int) -> String:
	if not _hero_names.has(index):
		var hero: BaseCharacter = RunState.heroes[index].new()
		_hero_names[index] = hero.character_name
		hero.free()
	return _hero_names[index]


func _ready() -> void:
	add_to_group("interactable")  # the touch controls' Use button
	RunState.end_run()
	y_sort_enabled = true

	var ground := Node2D.new()
	ground.name = "Ground"
	ground.z_index = -10
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground)
	_waypoint_fx = _add_prop("Waypoint", WAYPOINT, _draw_waypoint)
	_waypoint_fx.z_index = -9
	_statue = _add_prop("Statue", STATUE, _draw_statue)
	_tablet = _add_prop("CodeTablet", CODE_SPOT, _draw_tablet)
	_skull = _add_prop("SkullAltar", SKULL_SPOT, _draw_skull_altar)
	_build_collision()
	Lighting.add_ambient(self)
	for spot: Vector2 in [Vector2(-70, -150), Vector2(70, -150), Vector2(-196, -20), Vector2(196, -20),
			Vector2(-120, 170), Vector2(120, 170)]:
		var torch := Torch.new()
		torch.brazier = true
		torch.variant = "tripod_brazier" if spot.y < -100 else "stone_pillar"
		torch.position = spot
		add_child(torch)
	_waypoint_light = Lighting.make_light(WAYPOINT_COLOUR, 90.0, 0.9)
	_waypoint_light.position = WAYPOINT
	add_child(_waypoint_light)
	_skull_light = Lighting.make_light(Color.WHITE, 46.0, 0.8)
	_skull_light.position = SKULL_SPOT + Vector2(0, -24)
	add_child(_skull_light)
	_tablet_light = Lighting.make_light(Color(1.0, 0.8, 0.4), 40.0, 0.6)
	_tablet_light.position = CODE_SPOT + Vector2(0, -26)
	add_child(_tablet_light)

	# Your other heroes, in the order of the hero list.
	var others: Array[int] = []
	for i in RunState.heroes.size():
		if i != RunState.hero_index:
			others.append(i)
	for n in mini(others.size(), NPC_SPOTS.size()):
		var npc := HubHero.new()
		npc.hero_index = others[n]
		npc.position = NPC_SPOTS[n]
		add_child(npc)
		npcs.append(npc)

	_spawn_player(START)
	_build_ui()
	_refresh_props()


func _add_prop(prop_name: String, at: Vector2, drawer: Callable) -> Node2D:
	var prop := Node2D.new()
	prop.name = prop_name
	prop.position = at
	prop.draw.connect(drawer.bind(prop))
	add_child(prop)
	return prop


## You, as the chosen hero. Weapons don't fire in the hub.
func _spawn_player(at: Vector2) -> void:
	player = PlayerFactory.create(RunState.heroes[RunState.hero_index])
	player.position = at
	add_child(player)
	for child in player.get_children():
		if child is Weapon:
			(child as Weapon).auto_attack = false
		elif child is Camera2D:
			(child as Camera2D).make_current()
	Lighting.attach_player_light(player)


# --- Update --------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_waypoint_fx.queue_redraw()
	_statue.queue_redraw()
	_tablet.queue_redraw()
	_skull.queue_redraw()
	_waypoint_light.energy = 0.8 + 0.15 * sin(_time * 3.0) + _charge * 1.2
	_skull_light.energy = 0.7 + 0.2 * sin(_time * 5.0 + 1.0)
	if _banner_time > 0.0:
		_banner_time -= delta
		_banner.modulate.a = clampf(_banner_time / 0.5, 0.0, 1.0)
	if _leaving or not is_instance_valid(player):
		return
	_update_waypoint(delta)
	_update_focus()


func _update_waypoint(delta: float) -> void:
	if _popup != null:
		return
	if player.global_position.distance_to(WAYPOINT) <= WAYPOINT_RADIUS:
		if _charge <= 0.0:
			Sfx.play("waypoint_charge", -4.0, 0.0, 0.5)
		_charge += delta / WAYPOINT_CHARGE
		if _charge >= 1.0:
			_start_run()
	else:
		_charge = maxf(_charge - delta * 2.0, 0.0)


## The nearest thing you can use, and its prompt above it.
func _update_focus() -> void:
	_focus = {}
	var best := INTERACT_RADIUS
	for option in _interactables():
		var distance: float = player.global_position.distance_to(option["pos"])
		if distance <= best:
			best = distance
			_focus = option
	if _focus.is_empty() or _popup != null:
		_prompt.visible = false
		if player.global_position.distance_to(WAYPOINT) <= WAYPOINT_RADIUS * 2.5 and _popup == null:
			_prompt.visible = true
			_prompt.text = "Stand on the waypoint to begin"
			_prompt.position = WAYPOINT + Vector2(-80, -34)
		return
	_prompt.visible = true
	_prompt.text = TouchControls.prompt(_focus["prompt"])
	_prompt.position = (_focus["pos"] as Vector2) + Vector2(-80, -46)


func _interactables() -> Array[Dictionary]:
	var list: Array[Dictionary] = [
		{"pos": CODE_SPOT, "prompt": "E: Enter a code", "action": _open_code_menu},
		{"pos": SKULL_SPOT, "prompt": "E: Difficulty (%s)" % Difficulty.NAMES[RunState.difficulty], "action": _next_difficulty},
	]
	for npc in npcs:
		list.append({"pos": npc.position, "prompt": "E: Play as " + npc.hero_name, "action": _swap_with.bind(npc)})
	return list


## Whether "interact" (E / Use) would do something now.
func can_interact() -> bool:
	return not _leaving and _popup == null and not _focus.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _popup != null:
		return
	if event.is_action_pressed("interact") and not _focus.is_empty():
		get_viewport().set_input_as_handled()
		(_focus["action"] as Callable).call()
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		SceneTransition.change_scene(RunState.MAIN_MENU_SCENE)


# --- Actions -------------------------------------------------------------------

## Play as this hero; the one you were steps into its place.
func _swap_with(npc: HubHero) -> void:
	var previous := RunState.hero_index
	RunState.hero_index = npc.hero_index
	RunState.save_profile()
	var at := player.position
	remove_child(player)
	player.queue_free()
	npc.set_hero(previous)
	_spawn_player(at)
	Sfx.play("hub_swap", -2.0)
	Lighting.flash(self, at, Color(1.0, 0.9, 0.6), 60.0, 0.5)
	_show_banner("Now playing as " + hero_name_of(RunState.hero_index))
	_refresh_props()


## Normal -> Hard -> Hell -> Normal.
func _next_difficulty() -> void:
	var levels := Difficulty.NAMES.keys()
	var next: int = levels[(levels.find(RunState.difficulty) + 1) % levels.size()]
	RunState.difficulty = next as Difficulty.Level
	RunState.save_profile()
	Sfx.play(["skull_normal", "skull_hard", "skull_hell"][RunState.difficulty], -2.0, 0.0, 0.0)
	Lighting.flash(self, SKULL_SPOT + Vector2(0, -24), Difficulty.COLOURS[RunState.difficulty], 70.0, 0.5)
	_show_banner("Difficulty: %s\n%s" % [Difficulty.NAMES[RunState.difficulty], Difficulty.describe(RunState.difficulty)])
	_refresh_props()


func _open_code_menu() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED  # typing WASD shouldn't walk
	Sfx.play("tablet_open", -3.0)
	_popup = CodeMenu.new()
	$UI.add_child(_popup)
	_popup.closed.connect(func():
		_popup = null
		player.process_mode = Node.PROCESS_MODE_INHERIT
		_refresh_props())


func _start_run() -> void:
	_leaving = true
	_prompt.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Lighting.flash(self, WAYPOINT, WAYPOINT_COLOUR, 120.0, 0.6)
	Sfx.play("waypoint_go", -2.0)
	RunState.start_run(RunState.hero_index, RunState.difficulty)
	SceneTransition.change_scene(RunState.MAP_SCENE)


# --- UI ------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	_info = _make_label(layer, Vector2(0, 6), 10, HORIZONTAL_ALIGNMENT_CENTER)
	var hint := _make_label(layer, Vector2(0, 344), 8, HORIZONTAL_ALIGNMENT_CENTER)
	hint.text = "WASD: move    E: interact    Esc: main menu"
	hint.modulate.a = 0.6
	_banner = _make_label(layer, Vector2(0, 40), 10, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.modulate.a = 0.0

	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 8)
	_prompt.add_theme_constant_override("outline_size", 3)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.size = Vector2(160, 10)
	_prompt.z_index = 50
	_prompt.modulate = Color(1.0, 0.9, 0.6)
	_prompt.visible = false
	add_child(_prompt)


func _make_label(parent: Node, at: Vector2, font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.horizontal_alignment = align
	label.position = at
	label.size = Vector2(640, 12)
	parent.add_child(label)
	return label


func _show_banner(text: String, seconds: float = 2.5) -> void:
	_banner.text = text
	_banner_time = seconds
	_banner.modulate.a = 1.0


## Updates the top line and the skull/tablet colours after a change.
func _refresh_props() -> void:
	var code := RunState.map_code if RunState.map_code != "" else "none"
	_info.text = "%s    Difficulty: %s    Code: %s" % [hero_name_of(RunState.hero_index),
		Difficulty.NAMES[RunState.difficulty], code]
	_skull_light.color = Difficulty.COLOURS[RunState.difficulty]
	_tablet_light.energy = 0.9 if RunState.map_code != "" else 0.35


# --- Collision -----------------------------------------------------------------

func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	body.collision_layer = 1  # "Terrain"
	body.collision_mask = 0
	add_child(body)
	var segments := PackedVector2Array()
	# The round wall.
	var sides := 64
	for i in sides:
		segments.append(Vector2.from_angle(TAU * i / sides) * RADIUS)
		segments.append(Vector2.from_angle(TAU * (i + 1) / sides) * RADIUS)
	# The platform's front face (with a gap for the steps) and its sides.
	var bottom := PLATFORM_FRONT + FACE
	var side_top := -sqrt(RADIUS * RADIUS - PLATFORM_HALF * PLATFORM_HALF)
	for sign_x: float in [-1.0, 1.0]:
		segments.append(Vector2(sign_x * PLATFORM_HALF, bottom))
		segments.append(Vector2(sign_x * STEP_HALF, bottom))
		segments.append(Vector2(sign_x * PLATFORM_HALF, bottom))
		segments.append(Vector2(sign_x * PLATFORM_HALF, side_top))
		# The step sides, so you walk up the front of the steps.
		segments.append(Vector2(sign_x * STEP_HALF, bottom))
		segments.append(Vector2(sign_x * STEP_HALF, PLATFORM_FRONT + STEP_COUNT * STEP_DEPTH))
	var shape := ConcavePolygonShape2D.new()
	shape.segments = segments
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	# The statue's plinth and the two altars.
	_add_block(body, STATUE + Vector2(0, -8), Vector2(70, 18))
	_add_block(body, CODE_SPOT + Vector2(0, -3), Vector2(20, 8))
	_add_block(body, SKULL_SPOT + Vector2(0, -3), Vector2(22, 8))
	for spot in NPC_SPOTS:
		_add_block(body, spot + Vector2(0, 6), Vector2(10, 6))


func _add_block(body: StaticBody2D, at: Vector2, size: Vector2) -> void:
	var rect := RectangleShape2D.new()
	rect.size = size
	var collision := CollisionShape2D.new()
	collision.shape = rect
	collision.position = at
	body.add_child(collision)


# --- Drawing -------------------------------------------------------------------

func _draw_ground(node: Node2D) -> void:
	node.draw_rect(Rect2(-900, -900, 1800, 1800), Color(0.04, 0.035, 0.05))
	# The floor: rings of flagstones around a sunburst in the middle.
	node.draw_circle(Vector2.ZERO, RADIUS, Color(0.2, 0.18, 0.22))
	var line := Color(0, 0, 0, 0.28)
	var rings: Array[float] = [34.0, 70.0, 108.0, 148.0, 190.0, RADIUS]
	var inner := 0.0
	for r in rings.size():
		var outer: float = rings[r]
		node.draw_arc(Vector2.ZERO, outer, 0, TAU, 96, line, 1.0)
		var stones := 8 + r * 6
		var offset := 0.5 * (r % 2)
		for i in stones:
			var angle := TAU * (i + offset) / stones
			node.draw_line(Vector2.from_angle(angle) * inner, Vector2.from_angle(angle) * outer, line, 1.0)
		# A slightly different shade per stone, so it isn't flat.
		for i in stones:
			var a0 := TAU * (i + offset) / stones
			var shade := 0.03 * sin(i * 12.9898 + r * 78.233)
			node.draw_arc(Vector2.ZERO, (inner + outer) * 0.5, a0 + 0.02, a0 + TAU / stones - 0.02, 6,
				Color(1, 1, 1, 0.02 + shade) if shade > 0.0 else Color(0, 0, 0, -shade), outer - inner - 3.0)
		inner = outer
	# Sunburst inlay.
	var points := PackedVector2Array()
	for i in 16:
		var r := 26.0 if i % 2 == 0 else 11.0
		points.append(Vector2.from_angle(TAU * i / 16 - PI / 2) * r)
	node.draw_colored_polygon(points, Color(0.55, 0.45, 0.3, 0.35))
	node.draw_circle(Vector2.ZERO, 7.0, Color(0.6, 0.5, 0.32, 0.5))

	_draw_platform(node)

	# The round wall: a thick stone ring with blocks and a lit inner lip.
	node.draw_arc(Vector2.ZERO, RADIUS + WALL * 0.5, 0, TAU, 128, STONE_DARK, WALL)
	var blocks := 56
	for i in blocks:
		var angle := TAU * i / blocks
		node.draw_line(Vector2.from_angle(angle) * RADIUS, Vector2.from_angle(angle) * (RADIUS + WALL), Color(0, 0, 0, 0.4), 1.0)
	node.draw_arc(Vector2.ZERO, RADIUS + 2.0, 0, TAU, 128, STONE, 4.0)
	node.draw_arc(Vector2.ZERO, RADIUS + WALL, 0, TAU, 128, Color(0, 0, 0, 0.6), 2.0)


func _draw_platform(node: Node2D) -> void:
	var side_top := -sqrt(RADIUS * RADIUS - PLATFORM_HALF * PLATFORM_HALF)
	var start_angle := Vector2(-PLATFORM_HALF, side_top).angle()
	var end_angle := Vector2(PLATFORM_HALF, side_top).angle()
	var top := PackedVector2Array([Vector2(-PLATFORM_HALF, PLATFORM_FRONT), Vector2(-PLATFORM_HALF, side_top)])
	for i in range(1, 16):
		top.append(Vector2.from_angle(lerpf(start_angle, end_angle, i / 16.0)) * RADIUS)
	top.append(Vector2(PLATFORM_HALF, side_top))
	top.append(Vector2(PLATFORM_HALF, PLATFORM_FRONT))
	node.draw_colored_polygon(top, Color(0.27, 0.25, 0.3))
	# Square tiles on top.
	var tile := 16.0
	var y := PLATFORM_FRONT
	while y > side_top - tile:
		node.draw_line(Vector2(-PLATFORM_HALF, y), Vector2(PLATFORM_HALF, y), Color(0, 0, 0, 0.22), 1.0)
		y -= tile
	var x := -PLATFORM_HALF
	while x <= PLATFORM_HALF:
		var edge := -sqrt(maxf(RADIUS * RADIUS - x * x, 0.0))
		node.draw_line(Vector2(x, PLATFORM_FRONT), Vector2(x, edge), Color(0, 0, 0, 0.22), 1.0)
		x += tile
	# A carpet from the steps to the waypoint.
	node.draw_rect(Rect2(-14, WAYPOINT.y, 28, PLATFORM_FRONT - WAYPOINT.y), Color(0.42, 0.12, 0.14, 0.85))
	node.draw_rect(Rect2(-14, WAYPOINT.y, 28, PLATFORM_FRONT - WAYPOINT.y), Color(0.85, 0.65, 0.3, 0.7), false, 1.0)
	# The front face, lit edge on top.
	var bottom := PLATFORM_FRONT + FACE
	node.draw_rect(Rect2(-PLATFORM_HALF, PLATFORM_FRONT, PLATFORM_HALF * 2.0, FACE), STONE_DARK)
	for bx in range(-int(PLATFORM_HALF), int(PLATFORM_HALF), 12):
		var row_shift := 6 if bx % 24 == 0 else 0
		node.draw_line(Vector2(bx + row_shift, PLATFORM_FRONT + 7), Vector2(bx + row_shift, bottom), Color(0, 0, 0, 0.35), 1.0)
	node.draw_line(Vector2(-PLATFORM_HALF, PLATFORM_FRONT + 7), Vector2(PLATFORM_HALF, PLATFORM_FRONT + 7), Color(0, 0, 0, 0.3), 1.0)
	node.draw_line(Vector2(-PLATFORM_HALF, PLATFORM_FRONT), Vector2(PLATFORM_HALF, PLATFORM_FRONT), STONE_LIGHT, 2.0)
	node.draw_line(Vector2(-PLATFORM_HALF, PLATFORM_FRONT), Vector2(-PLATFORM_HALF, side_top), STONE_LIGHT.darkened(0.2), 2.0)
	node.draw_line(Vector2(PLATFORM_HALF, PLATFORM_FRONT), Vector2(PLATFORM_HALF, side_top), STONE_LIGHT.darkened(0.2), 2.0)
	# The steps: each one a little lower and further out.
	for i in STEP_COUNT:
		var step_y := PLATFORM_FRONT + i * STEP_DEPTH
		var rect := Rect2(-STEP_HALF, step_y, STEP_HALF * 2.0, STEP_DEPTH)
		node.draw_rect(rect, STONE.lerp(STONE_LIGHT, 0.4 - i * 0.12))
		node.draw_line(Vector2(-STEP_HALF, step_y), Vector2(STEP_HALF, step_y), STONE_LIGHT, 1.0)
		node.draw_line(Vector2(-STEP_HALF, step_y + STEP_DEPTH - 1), Vector2(STEP_HALF, step_y + STEP_DEPTH - 1), Color(0, 0, 0, 0.45), 1.0)
	node.draw_rect(Rect2(-STEP_HALF, PLATFORM_FRONT, STEP_HALF * 2.0, STEP_COUNT * STEP_DEPTH), Color(0, 0, 0, 0.5), false, 1.0)
	# The carpet runs down the steps.
	node.draw_rect(Rect2(-14, PLATFORM_FRONT, 28, STEP_COUNT * STEP_DEPTH), Color(0.42, 0.12, 0.14, 0.7))


## A ring of runes on the platform; it brightens and fills while you stand on it.
func _draw_waypoint(node: Node2D) -> void:
	var glow := WAYPOINT_COLOUR
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	node.draw_circle(Vector2.ZERO, 22.0, Color(0.08, 0.1, 0.16))
	node.draw_circle(Vector2.ZERO, 20.0, Color(glow, 0.12 + 0.1 * pulse + _charge * 0.4))
	node.draw_arc(Vector2.ZERO, 22.0, 0, TAU, 48, Color(0.6, 0.55, 0.5), 2.0)
	node.draw_arc(Vector2.ZERO, 17.0, 0, TAU, 48, Color(glow, 0.7), 1.0)
	# Runes turning around the ring.
	for i in 8:
		var angle := _time * 0.6 + TAU * i / 8
		var at := Vector2.from_angle(angle) * 19.5
		node.draw_line(at - Vector2.from_angle(angle + PI / 2) * 1.5, at + Vector2.from_angle(angle + PI / 2) * 1.5, Color(glow, 0.9), 1.0)
	# Inner star turning the other way.
	var star := PackedVector2Array()
	for i in 5:
		star.append(Vector2.from_angle(-_time * 0.8 + TAU * i * 2 / 5) * 12.0)
	star.append(star[0])
	node.draw_polyline(star, Color(glow, 0.55 + 0.3 * pulse), 1.0)
	if _charge > 0.0:
		node.draw_arc(Vector2.ZERO, 25.0, -PI / 2, -PI / 2 + TAU * _charge, 48, Color(1, 1, 1, 0.9), 2.5)
	node.draw_set_transform(Vector2.ZERO)
	# A soft column of light rising from it.
	for i in 6:
		var h := 18.0 + i * 9.0
		node.draw_rect(Rect2(-10 + i * 1.5, -h, 20 - i * 3.0, h), Color(glow, (0.035 + _charge * 0.05) * (1.0 + pulse * 0.5)))
	for i in 6:
		var t := fmod(_time * 0.5 + i / 6.0, 1.0)
		var x := sin(i * 2.3 + _time) * 9.0
		node.draw_circle(Vector2(x, -t * 46.0), 0.9, Color(glow.lightened(0.5), 1.0 - t))


## A great winged guardian on a plinth, both hands resting on a sword.
func _draw_statue(node: Node2D) -> void:
	var stone := Color(0.5, 0.5, 0.56)
	var shade := Color(0.33, 0.33, 0.4)
	var dark := Color(0.2, 0.2, 0.26)
	# Plinth.
	node.draw_rect(Rect2(-36, -16, 72, 16), dark)
	node.draw_rect(Rect2(-36, -16, 72, 3), shade)
	node.draw_rect(Rect2(-30, -26, 60, 10), shade)
	node.draw_rect(Rect2(-30, -26, 60, 2), stone)
	for px in [-24, -8, 8, 24]:
		node.draw_line(Vector2(px, -13), Vector2(px, 0), Color(0, 0, 0, 0.3), 1.0)
	# Wings behind the shoulders, swept up.
	for side: float in [-1.0, 1.0]:
		var wing := PackedVector2Array([
			Vector2(side * 10, -84), Vector2(side * 30, -104), Vector2(side * 52, -126),
			Vector2(side * 60, -118), Vector2(side * 56, -100), Vector2(side * 50, -86),
			Vector2(side * 42, -70), Vector2(side * 30, -58), Vector2(side * 16, -60)])
		node.draw_colored_polygon(wing, shade)
		for f in 4:
			var root := Vector2(side * (14 + f * 4), -64 - f * 6)
			node.draw_line(root, Vector2(side * (34 + f * 7), -62 - f * 17), Color(0, 0, 0, 0.25), 1.0)
		node.draw_polyline(PackedVector2Array([Vector2(side * 10, -84), Vector2(side * 30, -104), Vector2(side * 52, -126)]), stone, 1.5)
	# Robe.
	var robe := PackedVector2Array([Vector2(-22, -26), Vector2(-17, -60), Vector2(-15, -84),
		Vector2(15, -84), Vector2(17, -60), Vector2(22, -26)])
	node.draw_colored_polygon(robe, stone)
	node.draw_colored_polygon(PackedVector2Array([Vector2(4, -26), Vector2(6, -84), Vector2(15, -84),
		Vector2(17, -60), Vector2(22, -26)]), shade)
	for fx in [-12, -5, 9, 15]:
		node.draw_line(Vector2(fx, -28), Vector2(fx * 0.7, -56), Color(0, 0, 0, 0.22), 1.0)
	# Shoulders and hood.
	node.draw_rect(Rect2(-18, -88, 36, 8), stone)
	node.draw_rect(Rect2(4, -88, 14, 8), shade)
	node.draw_circle(Vector2(0, -95), 9.0, shade)
	node.draw_circle(Vector2(-1, -96), 7.5, stone)
	node.draw_circle(Vector2(0, -94), 5.0, dark)  # the face in shadow
	var eye := Color(0.55, 0.85, 1.0, 0.6 + 0.3 * sin(_time * 1.7))
	node.draw_rect(Rect2(-3, -95, 2, 1), eye)
	node.draw_rect(Rect2(1, -95, 2, 1), eye)
	# The sword, point down, hands on the pommel.
	node.draw_rect(Rect2(-2, -64, 4, 40), Color(0.6, 0.62, 0.68))
	node.draw_line(Vector2(0, -64), Vector2(0, -26), Color(0.75, 0.78, 0.85), 1.0)
	node.draw_colored_polygon(PackedVector2Array([Vector2(-2, -24), Vector2(2, -24), Vector2(0, -20)]), Color(0.6, 0.62, 0.68))
	node.draw_rect(Rect2(-11, -67, 22, 3), shade)
	node.draw_rect(Rect2(-2, -75, 4, 8), dark)
	node.draw_rect(Rect2(-6, -78, 12, 5), stone)  # hands
	node.draw_circle(Vector2(0, -80), 2.5, Color(0.55, 0.8, 1.0, 0.8))  # gem in the pommel
	# Cracks and moss.
	node.draw_polyline(PackedVector2Array([Vector2(-14, -40), Vector2(-10, -46), Vector2(-12, -52)]), Color(0, 0, 0, 0.35), 1.0)
	node.draw_circle(Vector2(-20, -28), 2.5, Color(0.25, 0.4, 0.2, 0.7))
	node.draw_circle(Vector2(18, -27), 2.0, Color(0.25, 0.4, 0.2, 0.7))


## A stone lectern with a carved tablet; its runes glow when a code is set.
func _draw_tablet(node: Node2D) -> void:
	var on := RunState.map_code != ""
	node.draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.4))
	node.draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.35))
	node.draw_set_transform(Vector2.ZERO)
	node.draw_rect(Rect2(-10, -4, 20, 5), STONE_DARK)
	node.draw_rect(Rect2(-4, -22, 8, 18), STONE)
	node.draw_rect(Rect2(1, -22, 3, 18), STONE_DARK)
	var slab := PackedVector2Array([Vector2(-14, -24), Vector2(14, -24), Vector2(11, -36), Vector2(-11, -36)])
	node.draw_colored_polygon(slab, STONE_LIGHT)
	node.draw_polyline(PackedVector2Array([Vector2(-14, -24), Vector2(14, -24), Vector2(11, -36), Vector2(-11, -36), Vector2(-14, -24)]), STONE_DARK, 1.0)
	var glow := Color(1.0, 0.8, 0.35, (0.85 if on else 0.35) + 0.15 * sin(_time * 4.0))
	for row in 3:
		var y := -33.0 + row * 3.5
		var x := -9.0 + row * 0.8
		while x < 8.0 - row * 0.8:
			var w := 1.5 + fmod(absf(sin(x * 3.1 + row * 7.0)) * 3.0, 2.5)
			node.draw_line(Vector2(x, y), Vector2(x + w, y), glow, 1.0)
			x += w + 1.2
	if on:
		for i in 3:
			var t := fmod(_time * 0.7 + i / 3.0, 1.0)
			node.draw_circle(Vector2(sin(i * 4.0 + _time) * 8.0, -36 - t * 14.0), 0.8, Color(1.0, 0.85, 0.4, 1.0 - t))


## A skull on an altar between two candles. Its eyes burn in the difficulty's
## colour; on Hard it grows a crack, on Hell horns and flames.
func _draw_skull_altar(node: Node2D) -> void:
	var level := RunState.difficulty
	var colour: Color = Difficulty.COLOURS[level]
	var bone := Color(0.86, 0.82, 0.7)
	var bone_dark := Color(0.6, 0.56, 0.46)
	node.draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.4))
	node.draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.35))
	node.draw_set_transform(Vector2.ZERO)
	# Altar.
	node.draw_rect(Rect2(-13, -14, 26, 15), STONE_DARK)
	node.draw_rect(Rect2(-15, -17, 30, 4), STONE)
	node.draw_rect(Rect2(-15, -17, 30, 1), STONE_LIGHT)
	node.draw_rect(Rect2(-7, -11, 14, 7), Color(colour, 0.25))
	# Candles.
	for side: float in [-1.0, 1.0]:
		var cx := side * 12.0
		node.draw_rect(Rect2(cx - 1.5, -24, 3, 7), Color(0.9, 0.85, 0.7))
		var flicker := sin(_time * 11.0 + side) * 0.5
		node.draw_circle(Vector2(cx + flicker * 0.4, -26), 1.6, Color(1.0, 0.7, 0.3))
		node.draw_circle(Vector2(cx + flicker * 0.4, -26.5), 0.8, Color(1.0, 0.95, 0.7))
	# Hell: horns behind the skull and flames licking up.
	if level == Difficulty.Level.HELL:
		for side: float in [-1.0, 1.0]:
			node.draw_colored_polygon(PackedVector2Array([Vector2(side * 4, -32), Vector2(side * 8, -29),
				Vector2(side * 13, -36), Vector2(side * 12, -42)]), Color(0.3, 0.12, 0.1))
		for i in 5:
			var t := fmod(_time * 1.3 + i / 5.0, 1.0)
			var fx := (i - 2) * 3.0 + sin(_time * 6.0 + i) * 1.0
			node.draw_circle(Vector2(fx, -18 - t * 22.0), 2.0 * (1.0 - t), Color(1.0, 0.35 + 0.4 * (1.0 - t), 0.1, 0.8 * (1.0 - t)))
	# Skull.
	node.draw_circle(Vector2(0, -27), 8.0, bone)
	node.draw_rect(Rect2(-5, -22, 10, 5), bone)
	node.draw_circle(Vector2(2, -27), 7.0, bone_dark)
	node.draw_circle(Vector2(-1, -28), 6.5, bone)
	node.draw_rect(Rect2(-4, -18, 8, 1), bone_dark)
	for tx in [-3, -1, 1, 3]:
		node.draw_line(Vector2(tx, -21), Vector2(tx, -18), bone_dark, 1.0)
	node.draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(-1, -22), Vector2(1, -22)]), Color(0.15, 0.1, 0.1))
	var flare := 0.75 + 0.25 * sin(_time * 5.0)
	for side: float in [-1.0, 1.0]:
		var at := Vector2(side * 3.2, -27)
		node.draw_circle(at, 2.4, Color(0.08, 0.05, 0.06))
		node.draw_circle(at, 1.3, Color(colour, flare))
		node.draw_circle(at, 3.6, Color(colour, 0.15 * flare))
	if level != Difficulty.Level.NORMAL:
		node.draw_polyline(PackedVector2Array([Vector2(-2, -35), Vector2(-3, -32), Vector2(-1, -30)]), Color(0.2, 0.15, 0.12), 1.0)
