extends Node3D
## Option 3: a real 3D room (stone walls, pillars, torch light with moving
## shadows) with the 2D sprites standing in it, like a 2.5D game.
##
## The camera follows the hero at a fixed angle, and every sprite faces it.
## Q / E turn the view 45 degrees (8 views, matching the props' 8 drawn
## facings): the camera glides round, and halfway every prop swaps to the
## picture drawn for the new side, and walls that would block the view hide.
## When the hero is behind something, their outline shows through it.
## Run this scene (F6) to watch it; it turns by itself until you press Q or E.

const PX := 1.0 / 32.0
const WALL_TILE := "res://assets/environment/stage/tilesets/temple_stairs/tile_00.png"
const BRAZIER := "res://assets/environment/torches/tripod_brazier.png"
const WALL_HEIGHT := 2.6
## Torches: room-pixel positions.
const TORCHES := [Vector2(150, 40), Vector2(490, 40), Vector2(40, 250), Vector2(600, 250), Vector2(320, 350)]
const CAMERA_DISTANCE := 6.5
const CAMERA_HEIGHT := 4.6
const BEHIND := preload("res://prototypes/popup_book/behind.gdshader")
## Degrees per Q / E press, and how long the glide takes.
const TURN_STEP := 45.0
const TURN_TIME := 0.6
## Turns the demo makes by itself: [at second, +1 = E / -1 = Q].
const DEMO_TURNS := [[2.6, 1], [4.0, 1], [5.4, 1], [6.8, 1], [8.6, -1], [10.0, -1], [11.4, -1]]

var sim := PopupSim.new()
var _camera: Camera3D
var _props: Array[Dictionary] = []  # {holder, sprite, name, facing}
var _zombies := {}
var _hero: Dictionary
var _hero_light: OmniLight3D
var _torch_lights: Array[OmniLight3D] = []
var _torch_sprites: Array[Sprite3D] = []
var _brazier_frames: Array[Texture2D] = []
var _arrows: Array[MeshInstance3D] = []
var _hero_info: Dictionary
var _zombie_info: Dictionary
var _look := Vector3.ZERO
var _stone: StandardMaterial3D
## The view: yaw of the side the camera looks from (0 = from the south).
var _yaw_from := 0.0
var _yaw_to := 0.0
var _turn := 1.0  # 0..1 through the current turn
## The side the sprites are drawn for; switches halfway through a turn.
var _shown_yaw := 0.0
## Where the camera is right now (radians), sliding during a turn.
var _camera_yaw := 0.0
var _demo := true
var _demo_next := 0
## Walls by the side they're on (0 south, 90 east, 180 north, 270 west).
var _walls := {}
## The hero's see-through outline (drawn only where something hides them).
var _hero_ghost: Sprite3D
var _ghost_mat: ShaderMaterial


static func to_3d(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x * PX, height, p.y * PX)


func _ready() -> void:
	_hero_info = PopupArt.sheet(PopupArt.HERO_SHEET)
	_zombie_info = PopupArt.sheet(PopupArt.ZOMBIE_SHEET)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.025, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.4, 0.6)
	e.ambient_light_energy = 0.35
	e.fog_enabled = true
	e.fog_light_color = Color(0.08, 0.07, 0.12)
	e.fog_density = 0.035
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.15
	env.environment = e
	add_child(env)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-60, 25, 0)
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	add_child(moon)
	_stone = StandardMaterial3D.new()
	_stone.albedo_texture = load(WALL_TILE)
	_stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_stone.uv1_triplanar = true
	_stone.uv1_scale = Vector3(1, 1, 1)
	_stone.albedo_color = Color(0.75, 0.75, 0.85)
	_build_room()
	_build_torches()
	for row in PopupSim.PROPS:
		var card := _make_sprite(PopupArt.prop_texture(row[0], row[1]))
		card["holder"].position = to_3d(row[2])
		card["name"] = row[0]
		card["facing"] = PopupArt.DIRS.find(row[1]) * 45.0
		_props.append(card)
	_hero = _make_sprite(PopupArt.frame(_hero_info, "run", 0.0))
	_hero_light = OmniLight3D.new()
	_hero_light.light_color = Color(0.7, 0.85, 1.0)
	_hero_light.light_energy = 0.8
	_hero_light.omni_range = 3.0
	_hero_light.position = Vector3(0, 1.2, 0.3)
	_hero["holder"].add_child(_hero_light)
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = BEHIND
	_ghost_mat.set_shader_parameter("colour", Color(0.45, 0.85, 1.0, 0.75))
	_ghost_mat.render_priority = 10
	_hero_ghost = Sprite3D.new()
	_hero_ghost.pixel_size = PX
	_hero_ghost.material_override = _ghost_mat
	_hero_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hero_ghost.position.z = 0.03  # a hair nearer the camera than the hero
	_hero["holder"].add_child(_hero_ghost)
	_camera = Camera3D.new()
	_camera.fov = 42.0
	add_child(_camera)
	_look = to_3d(sim.hero_pos)
	PopupArt.caption(self, "Option 3: 2.5D room, fixed camera. Q / E turn the view 45 (8 ways). Hero outline shows behind objects")


func _block(size: Vector3, centre: Vector3) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = centre
	mesh.material_override = _stone
	add_child(mesh)
	return mesh


func _build_room() -> void:
	var w := PopupSim.ROOM.x * PX
	var d := PopupSim.ROOM.y * PX
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w, d)
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(w / 2.0, 0, d / 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(PopupArt.floor_image(Vector2i(PopupSim.ROOM)))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(0.8, 0.78, 0.85)
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	# Four walls (the one on the camera's side hides), a raised step round
	# the fountain, and corner pillars.
	_walls[180] = _block(Vector3(w + 1.2, WALL_HEIGHT, 0.6), Vector3(w / 2.0, WALL_HEIGHT / 2.0, -0.3))
	_walls[0] = _block(Vector3(w + 1.2, WALL_HEIGHT, 0.6), Vector3(w / 2.0, WALL_HEIGHT / 2.0, d + 0.3))
	_walls[270] = _block(Vector3(0.6, WALL_HEIGHT, d), Vector3(-0.3, WALL_HEIGHT / 2.0, d / 2.0))
	_walls[90] = _block(Vector3(0.6, WALL_HEIGHT, d), Vector3(w + 0.3, WALL_HEIGHT / 2.0, d / 2.0))
	_block(Vector3(4.2, 0.12, 3.0), to_3d(Vector2(320, 205), 0.06))
	for p in [Vector2(20, 30), Vector2(620, 30), Vector2(20, 360), Vector2(620, 360)]:
		_block(Vector3(0.8, WALL_HEIGHT * 1.1, 0.8), to_3d(p, WALL_HEIGHT * 0.55))


func _build_torches() -> void:
	var sheet: Texture2D = load(BRAZIER)
	for i in 8:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(i * 24, 0, 24, 40)
		_brazier_frames.append(atlas)
	for p in TORCHES:
		var sprite := Sprite3D.new()
		sprite.texture = _brazier_frames[0]
		sprite.pixel_size = PX * 1.3
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.shaded = false
		sprite.offset = Vector2(0, 20 - 3)
		sprite.position = to_3d(p)
		add_child(sprite)
		_torch_sprites.append(sprite)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.6, 0.28)
		light.light_energy = 2.2
		light.omni_range = 6.5
		light.shadow_enabled = true
		light.position = to_3d(p, 1.3)
		add_child(light)
		_torch_lights.append(light)


## A sprite standing in the room, turned each frame to face the camera.
func _make_sprite(texture: Texture2D) -> Dictionary:
	var holder := Node3D.new()
	add_child(holder)
	var sprite := Sprite3D.new()
	sprite.pixel_size = PX
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(sprite)
	var card := {"holder": holder, "sprite": sprite}
	_set_texture(card, texture)
	return card


func _set_texture(card: Dictionary, texture: Texture2D) -> void:
	var sprite: Sprite3D = card["sprite"]
	sprite.texture = texture
	sprite.offset = Vector2(0, texture.get_height() / 2.0 - PopupArt.bottom_padding(texture))


## Every sprite stays turned to the camera (all the same way, like cards
## stood up for the reader), following it round during a turn. Props show
## the picture drawn for the side being viewed, swapped halfway round.
func _face_camera(card: Dictionary) -> void:
	var holder: Node3D = card["holder"]
	holder.rotation.y = _camera_yaw
	if card.has("name"):
		var shown := fposmod(float(card["facing"]) - _shown_yaw, 360.0)
		var index := int(round(shown / 45.0)) % 8
		var key := "%s/%d" % [card["name"], index]
		if card.get("shown", "") != key:
			card["shown"] = key
			_set_texture(card, PopupArt.prop_texture(card["name"], PopupArt.DIRS[index]))


## Q / E: turn the view 90 degrees left / right.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_Q:
		_demo = false
		turn_view(-1)
	elif key.physical_keycode == KEY_E:
		_demo = false
		turn_view(1)


func turn_view(direction: int) -> void:
	if _turn < 1.0:
		return  # one turn at a time
	_yaw_from = _yaw_to
	_yaw_to += TURN_STEP * direction
	_turn = 0.0


func _process(delta: float) -> void:
	sim.step(delta)
	# The demo presses Q / E by itself at set times.
	if _demo and _demo_next < DEMO_TURNS.size() and sim.time >= float(DEMO_TURNS[_demo_next][0]):
		turn_view(int(DEMO_TURNS[_demo_next][1]))
		_demo_next += 1
	if _turn < 1.0:
		_turn = minf(_turn + delta / TURN_TIME, 1.0)
	# Halfway round, everything switches to the new side.
	_shown_yaw = _yaw_to if _turn >= 0.5 else _yaw_from
	# Walls on the camera's side (one, or two on a diagonal view) hide.
	for wall_side in _walls:
		var off := absf(angle_difference(deg_to_rad(float(wall_side)), deg_to_rad(_shown_yaw)))
		(_walls[wall_side] as Node3D).visible = off > deg_to_rad(50.0)
	# The camera follows the hero from a fixed angle, gliding round on a turn.
	var target := to_3d(sim.hero_pos)
	_look = _look.lerp(target, 1.0 - exp(-delta * 4.0))
	var yaw := deg_to_rad(lerpf(_yaw_from, _yaw_to, smoothstep(0.0, 1.0, _turn)))
	_camera_yaw = yaw
	var arm := Vector3(sin(yaw), 0.0, cos(yaw)) * CAMERA_DISTANCE + Vector3(0, CAMERA_HEIGHT, 0)
	_camera.position = _look + arm
	_camera.look_at(_look + Vector3(0, 0.7, 0))
	# Flickering torches.
	for i in _torch_lights.size():
		_torch_lights[i].light_energy = 2.0 + 0.35 * sin(sim.time * 11.0 + i * 2.1) + 0.2 * sin(sim.time * 23.0 + i)
		_torch_sprites[i].texture = _brazier_frames[int(sim.time * 10.0 + i * 3) % 8]
	for card in _props:
		var age := sim.time - 0.0
		(card["holder"] as Node3D).visible = age >= 0.0
		_face_camera(card)
	_set_texture(_hero, PopupArt.frame(_hero_info, sim.hero_anim(), sim.time))
	_hero["holder"].position = to_3d(sim.hero_pos)
	_face_camera(_hero)
	var aim: Vector2 = sim.hero_pos - _hero.get("last", sim.hero_pos)
	if sim.time < sim.hero_shooting_until and not sim.shots.is_empty():
		var shot: Dictionary = sim.shots[-1]
		aim = (shot["to"] as Vector2) - (shot["from"] as Vector2)
	_hero["last"] = sim.hero_pos
	var hero_sprite: Sprite3D = _hero["sprite"]
	hero_sprite.flip_h = _screen_left(_hero, aim) == not bool(_hero_info["faces_left"])
	_update_ghost(hero_sprite)
	var seen := {}
	for z in sim.zombies:
		var id: int = z["id"]
		seen[id] = true
		if not _zombies.has(id):
			_zombies[id] = _make_sprite(PopupArt.frame(_zombie_info, "move", 0.0))
		var card: Dictionary = _zombies[id]
		var age: float = sim.time - float(z["born"])
		# Zombies claw up out of the ground, and topple when shot.
		var rise := clampf(age / 0.6, 0.0, 1.0)
		card["holder"].position = to_3d(z["pos"], -1.4 * (1.0 - ease(rise, 0.4)))
		var anim_age := age
		if float(z["died"]) >= 0.0 and sim.time >= float(z["died"]):
			anim_age = float(z["died"]) - float(z["born"])  # frozen on the frame it was hit
		_set_texture(card, PopupArt.frame(_zombie_info, "move", anim_age))
		_face_camera(card)
		var sprite: Sprite3D = card["sprite"]
		var zpos: Vector2 = z["pos"]
		sprite.flip_h = _screen_left(card, zpos - card.get("last", zpos)) == not bool(_zombie_info["faces_left"])
		card["last"] = zpos
		var died: float = z["died"]
		if died >= 0.0 and sim.time >= died:
			_pose_death(card, zpos, sim.time - died)
	for id in _zombies.keys():
		if not seen.has(id):
			(_zombies[id]["holder"] as Node).queue_free()
			_zombies.erase(id)
	_update_arrows()


## A shot zombie: white hit flash, a hop back away from the hero, a topple
## sideways (in the screen's plane, so the sprite never goes paper-thin),
## then a puff of dust as it sinks back into the ground it rose from.
func _pose_death(card: Dictionary, pos: Vector2, t: float) -> void:
	var holder: Node3D = card["holder"]
	var sprite: Sprite3D = card["sprite"]
	if not card.has("death_dir"):
		var away := (pos - sim.hero_pos).normalized()
		card["death_dir"] = away
		var yaw := deg_to_rad(_shown_yaw)
		# Topple the way it was knocked, as seen on screen.
		card["death_side"] = -1.0 if away.dot(Vector2(cos(yaw), -sin(yaw))) >= 0.0 else 1.0
		_dust(holder.position)
	var away: Vector2 = card["death_dir"]
	var knock := ease(clampf(t / 0.25, 0.0, 1.0), 0.4) * 12.0
	var hop := sin(clampf(t / 0.3, 0.0, 1.0) * PI) * 0.25
	var sink := ease(clampf((t - 0.45) / 0.45, 0.0, 1.0), 1.6) * 0.9
	holder.position = to_3d(pos + away * knock, hop - sink)
	sprite.rotation.z = float(card["death_side"]) * PI * 0.44 * ease(clampf((t - 0.05) / 0.3, 0.0, 1.0), 2.4)
	# Hit flash: for a moment the sprite ignores the room's light, so it
	# shows at full brightness against the dark.
	sprite.shaded = t >= 0.1
	if t < 0.1:
		sprite.modulate = Color(1.0, 0.92, 0.85)
	else:
		var fade := clampf((t - 0.5) / 0.4, 0.0, 1.0)
		sprite.modulate = Color(0.9, 0.8, 0.8, 1.0 - fade)
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if fade > 0.0 else SpriteBase3D.ALPHA_CUT_DISCARD
	if t > 0.45 and not card.has("dusted"):
		card["dusted"] = true
		_dust(holder.position)


## A small one-shot puff of grave dust.
func _dust(at: Vector3) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.emitting = true
	puff.amount = 14
	puff.lifetime = 0.6
	puff.explosiveness = 0.9
	puff.direction = Vector3.UP
	puff.spread = 70.0
	puff.initial_velocity_min = 0.6
	puff.initial_velocity_max = 1.4
	puff.gravity = Vector3(0, -1.5, 0)
	puff.scale_amount_min = 0.6
	puff.scale_amount_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.5, 0.45, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	quad.material = m
	puff.mesh = quad
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	puff.color_ramp = fade
	puff.position = at + Vector3(0, 0.15, 0)
	add_child(puff)
	get_tree().create_timer(1.2).timeout.connect(puff.queue_free)


## Keeps the outline sprite matching the hero's current frame.
func _update_ghost(sprite: Sprite3D) -> void:
	_hero_ghost.texture = sprite.texture
	_hero_ghost.offset = sprite.offset
	_hero_ghost.flip_h = sprite.flip_h
	var atlas := sprite.texture as AtlasTexture
	# The sprite's UVs point into the whole sheet, so the shader reads that.
	_ghost_mat.set_shader_parameter("sheet", atlas.atlas if atlas != null else sprite.texture)


## Whether a sprite moving by `motion` (room pixels) goes left on screen.
## Keeps its last look while standing still.
func _screen_left(card: Dictionary, motion: Vector2) -> bool:
	var yaw := deg_to_rad(_shown_yaw)
	var screen_right := Vector2(cos(yaw), -sin(yaw))
	var along := motion.dot(screen_right)
	if absf(along) > 0.05:
		card["left"] = along < 0.0
	return card.get("left", false)


func _update_arrows() -> void:
	while _arrows.size() < sim.shots.size():
		var arrow := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.04, 0.5)
		arrow.mesh = box
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.9, 0.6)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.8, 0.4)
		arrow.material_override = m
		add_child(arrow)
		_arrows.append(arrow)
	for i in _arrows.size():
		var arrow := _arrows[i]
		arrow.visible = i < sim.shots.size()
		if not arrow.visible:
			continue
		var shot: Dictionary = sim.shots[i]
		var t := clampf((sim.time - float(shot["born"])) / 0.15, 0.0, 1.0)
		var from := to_3d(shot["from"], 0.5)
		var to := to_3d(shot["to"], 0.5)
		arrow.position = from.lerp(to, t)
		if from.distance_to(to) > 0.01:
			arrow.look_at_from_position(arrow.position, arrow.position + (to - from), Vector3.UP)
