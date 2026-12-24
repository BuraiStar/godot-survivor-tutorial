class_name Lighting
## 2D lights for rooms: a dark tint over the world (CanvasModulate; the UI
## is on its own layer so it isn't darkened), torches, a light that follows
## the player and casts wall shadows, and short-lived glows for spells.
##
## Light layers: 1 = floor and characters (get lit and shadowed),
## 2 = walls and rocks (lit, never shadowed, so the wall you look at
## doesn't go black).

const AMBIENT := Color(0.52, 0.5, 0.62)
const WALL_LAYER := 2
const PLAYER_LIGHT := Color(1.0, 0.92, 0.78)
## Godot draws at most 16 lights on one canvas item, and the floor and the
## walls are each ONE big item covering the room, so every light in the
## room counts. Past the limit lights drop out at random (flicker), so we
## keep the total under it: your light + at most MAX_TORCH_LIGHTS torches
## (the MAX_TORCHES nearest + ones fading out) + MAX_GLOWS spell glows = 14.
## (Set by the Graphics quality option, GameSettings.apply_quality.)
static var MAX_TORCHES := 7
## Torch lights on at once, counting ones still fading out.
static var MAX_TORCH_LIGHTS := 10
const TORCH_RANGE := 520.0
static var MAX_GLOWS := 3
## Torches cast wall shadows (off on Low: shadows are the dearest lights).
static var torch_shadows := true

static var _texture: Texture2D
static var glows := 0


## A soft round light texture (white in the middle, fading out).
static func get_texture() -> Texture2D:
	if _texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.45, Color(1, 1, 1, 0.55))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		texture.width = 256
		texture.height = 256
		_texture = texture
	return _texture


## A point light with this colour and radius (pixels).
static func make_light(colour: Color, radius: float, energy: float = 1.0, shadows: bool = false) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = get_texture()
	light.texture_scale = radius * 2.0 / 256.0
	light.color = colour
	light.energy = energy
	light.range_item_cull_mask = 1 | WALL_LAYER
	light.shadow_enabled = shadows
	if shadows:
		light.shadow_item_cull_mask = 1  # floor and characters only
		light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		light.shadow_filter_smooth = 2.0
		light.shadow_color = Color(0, 0, 0, 0.75)
	return light


## Darkens the room and starts the torch light budget (once per room scene).
static func add_ambient(world: Node) -> void:
	var tint := CanvasModulate.new()
	tint.name = "Darkness"
	tint.color = AMBIENT
	world.add_child(tint)
	var budget := LightBudget.new()
	budget.name = "LightBudget"
	world.add_child(budget)


## The light you carry: lights the way and casts shadows from walls.
static func attach_player_light(character: BaseCharacter) -> void:
	if character.has_node("CarriedLight"):
		return
	var light := make_light(PLAYER_LIGHT, 220.0, 0.9, true)
	light.name = "CarriedLight"
	character.add_child(light)


## A short glow that fades out (explosions, spell impacts).
static func flash(world: Node, at: Vector2, colour: Color, radius: float, lifetime: float) -> void:
	if world == null or glows >= MAX_GLOWS:
		return
	var light := make_light(colour, radius, 1.2)
	light.position = at
	light.tree_exiting.connect(_on_glow_gone)
	glows += 1
	world.add_child(light)
	var tween := light.create_tween()
	tween.tween_property(light, "energy", 0.0, lifetime)
	tween.tween_callback(light.queue_free)


## A glow that follows a node (projectiles). Removed with the node.
static func attach_glow(node: Node2D, colour: Color, radius: float) -> void:
	if glows >= MAX_GLOWS:
		return
	var light := make_light(colour, radius, 0.8)
	light.tree_exiting.connect(_on_glow_gone)
	glows += 1
	node.add_child(light)


static func _on_glow_gone() -> void:
	glows = maxi(glows - 1, 0)
