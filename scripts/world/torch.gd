extends Node2D
class_name Torch
## A burning torch on a wall, or a standing torch / brazier on the floor,
## that lights up the room around it, flickering, with embers and smoke
## rising off it (GPU particles). Purely decoration: nothing collides with it.
##
## Art: assets/environment/torches/<variant>.png (+ .json), drawn by
## tools/make_torch_sprites.py: a back layer, 8 flame frames and a front
## layer (bowl rims, lantern bars) that goes over the flame. The flame and
## the embers are drawn unshaded, so they glow even where it's dark.

const RADIUS := 150.0
const COLOUR := Color(1.0, 0.62, 0.3)
const FOLDER := "res://assets/environment/torches/"
## Each art pixel is 2/3 of a game pixel (2 screen pixels), like the heroes.
const ART_SCALE := 2.0 / 3.0
const FLAME_FPS := 10.0
## Torches for each spot: a wall facing down at you, a wall beside you (art
## faces right; mirrored for walls on the right), and standing on the floor.
const FRONT := ["wall_sconce", "wall_lantern"]
const SIDE := ["side_torch", "side_bowl"]
const STANDING := ["tripod_brazier", "stone_pillar", "pole_torch"]

## false: a torch fixed to the wall face above it. true: standing on the floor.
var brazier := false
## Which way the wall face looks (down, left or right): the light sits in front.
var facing := Vector2.DOWN
## Which art (see FRONT / SIDE / STANDING); "" = a random one for the spot.
var variant := ""
var _light: PointLight2D
## Set by the light budget (Lighting): only the torches nearest you are lit
## (the flame always shows). The light fades in and out instead of popping.
var lit := false
var _brightness := 0.0
var _time := 0.0
var _seed := 0.0
var _meta: Dictionary
var _art: Node2D
var _flame: Node2D
var _frame := -1

static var _sheets := {}  # variant -> {"meta", "back", "front", "flames"}
static var _ember_texture: Texture2D
static var _smoke_texture: Texture2D
static var _ember_ramp: GradientTexture1D
static var _smoke_ramp: GradientTexture1D
static var _smoke_scale: CurveTexture
static var _ember_canvas: CanvasItemMaterial
static var _unshaded: CanvasItemMaterial


func _ready() -> void:
	add_to_group("torch")
	_seed = randf() * 100.0
	if variant == "":
		var choices: Array = STANDING if brazier else (FRONT if facing == Vector2.DOWN else SIDE)
		variant = choices.pick_random()
	var sheet := _load(variant)
	_meta = sheet["meta"]
	z_index = 0 if brazier else 1
	var mirror := -1.0 if facing == Vector2.LEFT else 1.0

	# The art: back here, the flame (unshaded) and the front on top of it.
	_art = Node2D.new()
	_art.scale = Vector2(mirror, 1.0) * ART_SCALE
	add_child(_art)
	_art.draw.connect(_draw_layer.bind(_art, sheet["back"]))
	_flame = Node2D.new()
	_flame.material = _unshaded_material()
	_art.add_child(_flame)
	_flame.draw.connect(_draw_flame)
	var front := Node2D.new()
	_art.add_child(front)
	front.draw.connect(_draw_layer.bind(front, sheet["front"]))

	var tip := _to_local_art(Vector2(_meta["tip"][0], _meta["tip"][1]), mirror)
	_light = Lighting.make_light(COLOUR, _radius(), 1.0, Lighting.torch_shadows)
	# Wall torches: a little in front of the wall so the wall doesn't block it.
	_light.position = tip + Vector2(0, 4) + (facing * 5.0 if not brazier else Vector2.ZERO)
	_light.enabled = false
	add_child(_light)
	_add_particles(tip)
	_frame = int(_seed) % int(_meta["frames"])
	# Embers and smoke only run while the torch is on (or near) the screen:
	# a maze room has well over a hundred torches.
	var notifier := VisibleOnScreenNotifier2D.new()
	notifier.rect = Rect2(-60, -90, 120, 130)
	notifier.screen_entered.connect(_set_particles.bind(true))
	notifier.screen_exited.connect(_set_particles.bind(false))
	add_child(notifier)
	_set_particles(false)


func _set_particles(on: bool) -> void:
	on = on and GameSettings.torch_particles
	for child in get_children():
		if child is GPUParticles2D:
			child.emitting = on
			child.visible = on


func _radius() -> float:
	return RADIUS * (1.15 if brazier else 1.0)


## A point of the art (in sheet pixels) in this node's space.
func _to_local_art(point: Vector2, mirror: float) -> Vector2:
	var origin := Vector2(_meta["origin"][0], _meta["origin"][1])
	return (point - origin) * Vector2(mirror, 1.0) * ART_SCALE


func _process(delta: float) -> void:
	_time += delta
	# Flicker: two waves and a little noise.
	var flicker := 0.08 * sin(_time * 11.0 + _seed) + 0.05 * sin(_time * 23.0 + _seed * 2.0) + randf_range(-0.03, 0.03)
	_brightness = move_toward(_brightness, 1.0 if lit else 0.0, delta * 4.0)
	_light.enabled = _brightness > 0.0
	_light.energy = (1.0 + flicker) * _brightness
	_light.texture_scale = (_radius() * (1.0 + flicker * 0.3)) * 2.0 / 256.0
	# Only redraw the flame when its frame changes (10 times a second).
	var frame := int(_time * FLAME_FPS + _seed) % int(_meta["frames"])
	if frame != _frame:
		_frame = frame
		_flame.queue_redraw()


## Whether its light is on (or still fading out).
func is_light_on() -> bool:
	return _light != null and _light.enabled


func _draw() -> void:
	if brazier:
		# A soft shadow round its feet.
		draw_set_transform(Vector2(0, 0.5), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, _meta["cell"][0] * ART_SCALE * 0.42, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)


func _draw_layer(node: Node2D, texture: Texture2D) -> void:
	var origin := Vector2(_meta["origin"][0], _meta["origin"][1])
	node.draw_texture(texture, -origin)


func _draw_flame() -> void:
	var origin := Vector2(_meta["origin"][0], _meta["origin"][1])
	var flames: Array = _sheets[variant]["flames"]
	_flame.draw_texture(flames[maxi(_frame, 0) % flames.size()], -origin)


# --- Embers and smoke ---------------------------------------------------------

func _add_particles(tip: Vector2) -> void:
	var box := Vector2(_meta["ember_box"][0], _meta["ember_box"][1]) * ART_SCALE
	var big := brazier
	var smoke := GPUParticles2D.new()
	smoke.name = "Smoke"
	smoke.texture = _smoke_tex()
	smoke.amount = 5 if big else 3
	smoke.lifetime = 2.4
	smoke.preprocess = smoke.lifetime
	smoke.randomness = 0.5
	smoke.local_coords = false
	smoke.position = tip + Vector2(0, -1)
	smoke.process_material = _smoke_material(box)
	smoke.visibility_rect = Rect2(-30, -60, 60, 70)
	add_child(smoke)
	if not bool(_meta.get("embers", true)):
		return
	var embers := GPUParticles2D.new()
	embers.name = "Embers"
	embers.texture = _ember_tex()
	embers.amount = 7 if big else 4
	embers.lifetime = 1.6
	embers.preprocess = embers.lifetime
	embers.randomness = 0.6
	embers.local_coords = false
	embers.position = tip + Vector2(0, 2)
	embers.material = _ember_canvas_material()
	embers.process_material = _ember_material(box)
	embers.visibility_rect = Rect2(-30, -50, 60, 60)
	add_child(embers)


static func _ember_material(box: Vector2) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(box.x, box.y, 0.0)
	m.direction = Vector3(0, -1, 0)
	m.spread = 28.0
	m.initial_velocity_min = 14.0
	m.initial_velocity_max = 30.0
	m.gravity = Vector3(0, -10, 0)  # hot: they float up
	m.damping_min = 2.0
	m.damping_max = 5.0
	m.scale_min = ART_SCALE
	m.scale_max = 1.0
	m.color_ramp = _ember_gradient()
	# They wander as they rise.
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 2.0
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.2
	return m


static func _smoke_material(box: Vector2) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(box.x * 0.6, 0.5, 0.0)
	m.direction = Vector3(0, -1, 0)
	m.spread = 10.0
	m.initial_velocity_min = 7.0
	m.initial_velocity_max = 12.0
	m.gravity = Vector3(0, -3, 0)
	m.damping_min = 0.5
	m.damping_max = 1.0
	m.scale_min = 0.5
	m.scale_max = 0.8
	m.scale_curve = _smoke_scale_curve()
	m.color_ramp = _smoke_gradient()
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.5
	m.turbulence_noise_scale = 2.0
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.12
	return m


static func _ember_gradient() -> GradientTexture1D:
	if _ember_ramp == null:
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.95, 0.65, 1.0))
		g.set_color(1, Color(0.7, 0.12, 0.05, 0.0))
		g.add_point(0.3, Color(1.0, 0.62, 0.2, 1.0))
		g.add_point(0.7, Color(0.9, 0.28, 0.08, 0.85))
		_ember_ramp = GradientTexture1D.new()
		_ember_ramp.gradient = g
	return _ember_ramp


static func _smoke_gradient() -> GradientTexture1D:
	if _smoke_ramp == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.6, 0.55, 0.55, 0.0))
		g.set_color(1, Color(0.42, 0.4, 0.46, 0.0))
		g.add_point(0.12, Color(0.62, 0.58, 0.58, 0.42))
		g.add_point(0.65, Color(0.52, 0.5, 0.55, 0.22))
		_smoke_ramp = GradientTexture1D.new()
		_smoke_ramp.gradient = g
	return _smoke_ramp


static func _smoke_scale_curve() -> CurveTexture:
	if _smoke_scale == null:
		var c := Curve.new()
		c.add_point(Vector2(0.0, 0.35))
		c.add_point(Vector2(1.0, 1.0))
		_smoke_scale = CurveTexture.new()
		_smoke_scale.curve = c
	return _smoke_scale


## One pixel: an ember.
static func _ember_tex() -> Texture2D:
	if _ember_texture == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_ember_texture = ImageTexture.create_from_image(img)
	return _ember_texture


## A small chunky puff (pixel art: a few levels of see-through).
static func _smoke_tex() -> Texture2D:
	if _smoke_texture == null:
		var size := 9
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var centre := (size - 1) / 2.0
		for y in size:
			for x in size:
				var d := Vector2(x - centre, y - centre).length() / (size / 2.0)
				var a := 0.0
				if d < 0.45:
					a = 1.0
				elif d < 0.75:
					a = 0.6
				elif d < 1.0:
					a = 0.25
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_smoke_texture = ImageTexture.create_from_image(img)
	return _smoke_texture


static func _ember_canvas_material() -> CanvasItemMaterial:
	if _ember_canvas == null:
		_ember_canvas = CanvasItemMaterial.new()
		_ember_canvas.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_ember_canvas.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _ember_canvas


static func _unshaded_material() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


# --- Art ----------------------------------------------------------------------

## The layers of one torch's sheet, cut once and shared by every torch.
static func _load(id: String) -> Dictionary:
	if _sheets.has(id):
		return _sheets[id]
	var file := FileAccess.open(FOLDER + id + ".json", FileAccess.READ)
	var meta: Dictionary = JSON.parse_string(file.get_as_text())
	var texture: Texture2D = load(FOLDER + id + ".png")
	var cell := Vector2(meta["cell"][0], meta["cell"][1])
	var cut := func(index: int) -> AtlasTexture:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(cell.x * index, 0), cell)
		return atlas
	var flames: Array[Texture2D] = []
	for i in int(meta["frames"]):
		flames.append(cut.call(2 + i))
	_sheets[id] = {"meta": meta, "back": cut.call(0), "front": cut.call(1), "flames": flames}
	return _sheets[id]
