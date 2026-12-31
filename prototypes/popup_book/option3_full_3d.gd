extends Node3D
## Option 3: a real 3D room (stone walls, pillars, torch light with moving
## shadows) with the 2D sprites standing in it, turned to face the camera.
## The camera swings round the room, and the props switch between their 8
## drawn facings as it does, so they read as solid objects.
## Run this scene (F6) to watch it.

const PX := 1.0 / 32.0
const WALL_TILE := "res://assets/environment/stage/tilesets/temple_stairs/tile_00.png"
const BRAZIER := "res://assets/environment/torches/tripod_brazier.png"
const WALL_HEIGHT := 2.6
## Torches: room-pixel positions.
const TORCHES := [Vector2(150, 40), Vector2(490, 40), Vector2(40, 250), Vector2(600, 250)]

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
	_camera = Camera3D.new()
	_camera.fov = 42.0
	add_child(_camera)
	_look = to_3d(sim.hero_pos)
	PopupArt.caption(self, "Option 3: full 3D room (stone walls, torch shadows, 8-facing props, orbiting camera)")


func _block(size: Vector3, centre: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = centre
	mesh.material_override = _stone
	add_child(mesh)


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
	# Back and side walls (the front is left open for the camera), a raised
	# step round the fountain, and corner pillars.
	_block(Vector3(w + 1.2, WALL_HEIGHT, 0.6), Vector3(w / 2.0, WALL_HEIGHT / 2.0, -0.3))
	_block(Vector3(0.6, WALL_HEIGHT, d), Vector3(-0.3, WALL_HEIGHT / 2.0, d / 2.0))
	_block(Vector3(0.6, WALL_HEIGHT, d), Vector3(w + 0.3, WALL_HEIGHT / 2.0, d / 2.0))
	_block(Vector3(4.2, 0.12, 3.0), to_3d(Vector2(320, 205), 0.06))
	for p in [Vector2(20, 370), Vector2(620, 370)]:
		_block(Vector3(0.8, WALL_HEIGHT * 0.8, 0.8), to_3d(p, WALL_HEIGHT * 0.4))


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


## Turns a sprite to the camera; for props, picks the drawn facing that
## matches the angle it's seen from.
func _face_camera(card: Dictionary) -> void:
	var holder: Node3D = card["holder"]
	var to_cam := _camera.global_position - holder.global_position
	holder.rotation.y = atan2(to_cam.x, to_cam.z)
	if card.has("name"):
		var seen_from := rad_to_deg(atan2(to_cam.x, to_cam.z))
		var shown := fposmod(float(card["facing"]) - seen_from, 360.0)
		var index := int(round(shown / 45.0)) % 8
		_set_texture(card, PopupArt.prop_texture(card["name"], PopupArt.DIRS[index]))


func _process(delta: float) -> void:
	sim.step(delta)
	# The camera swings round the hero, left to right and back.
	var target := to_3d(sim.hero_pos)
	_look = _look.lerp(target, 1.0 - exp(-delta * 3.0))
	var yaw := sin(sim.time * 0.45) * deg_to_rad(55.0)
	var arm := Vector3(sin(yaw), 0.0, cos(yaw)) * 6.5 + Vector3(0, 4.2, 0)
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
	(_hero["sprite"] as Sprite3D).flip_h = _screen_left(sim.hero_left) == not bool(_hero_info["faces_left"])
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
		_set_texture(card, PopupArt.frame(_zombie_info, "move", age))
		_face_camera(card)
		var sprite: Sprite3D = card["sprite"]
		sprite.flip_h = _screen_left(z["left"]) == not bool(_zombie_info["faces_left"])
		var died: float = z["died"]
		if died >= 0.0 and sim.time >= died:
			var fall := ease(clampf((sim.time - died) / 0.4, 0.0, 1.0), 2.0)
			sprite.rotation.x = -PI / 2.0 * fall
			sprite.modulate = Color(1, 1 - fall * 0.5, 1 - fall * 0.5)
	for id in _zombies.keys():
		if not seen.has(id):
			(_zombies[id]["holder"] as Node).queue_free()
			_zombies.erase(id)
	_update_arrows()


## Movement left/right in the room, turned into left/right on screen.
func _screen_left(room_left: bool) -> bool:
	var right := _camera.global_basis.x
	return room_left if right.x >= 0.0 else not room_left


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
