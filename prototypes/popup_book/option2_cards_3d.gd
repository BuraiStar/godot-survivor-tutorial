extends Node3D
## Option 2: the same 2D game, seen through a tilted 3D camera. The floor is
## a flat page, and every prop and character is a paper card standing on it,
## hinged at the base: cards swing up out of the page when they appear and
## fall back flat when they die. Real perspective and real cast shadows.
## Run this scene (F6) to watch it.

const PX := 1.0 / 32.0  # room pixels -> metres
const CAMERA_HEIGHT := 7.5
const CAMERA_BACK := 7.0

var sim := PopupSim.new()
var _camera: Camera3D
var _props: Array[Dictionary] = []  # {hinge, sprite, appear}
var _zombies := {}
var _hero: Dictionary
var _arrows: Array[MeshInstance3D] = []
var _hero_info: Dictionary
var _zombie_info: Dictionary
var _look := Vector3.ZERO


static func to_3d(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x * PX, height, p.y * PX)


func _ready() -> void:
	_hero_info = PopupArt.sheet(PopupArt.HERO_SHEET)
	_zombie_info = PopupArt.sheet(PopupArt.ZOMBIE_SHEET)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.07, 0.11)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.52, 0.65)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	# The page: the floor, with a paper-coloured border round it.
	var paper := MeshInstance3D.new()
	var paper_mesh := PlaneMesh.new()
	paper_mesh.size = Vector2(PopupSim.ROOM.x * PX + 1.2, PopupSim.ROOM.y * PX + 1.2)
	paper.mesh = paper_mesh
	paper.position = to_3d(PopupSim.ROOM / 2.0, -0.01)
	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.86, 0.82, 0.72)
	paper.material_override = paper_mat
	add_child(paper)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = PopupSim.ROOM * PX
	floor_mesh.mesh = plane
	floor_mesh.position = to_3d(PopupSim.ROOM / 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(PopupArt.floor_image(Vector2i(PopupSim.ROOM)))
	mat.albedo_color = Color(0.75, 0.72, 0.8)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	floor_mesh.material_override = mat
	add_child(floor_mesh)
	for row in PopupSim.PROPS:
		var card := _make_card(PopupArt.prop_texture(row[0], row[1]), true)
		card["hinge"].position = to_3d(row[2])
		card["appear"] = row[3]
		_props.append(card)
	_hero = _make_card(PopupArt.frame(_hero_info, "run", 0.0), false)
	_camera = Camera3D.new()
	_camera.fov = 38.0
	add_child(_camera)
	_look = to_3d(sim.hero_pos)
	PopupArt.caption(self, "Option 2: 2D game, 3D camera (paper cards hinged on a flat page)")


## A card: a hinge on the floor with the sprite standing on it. Props get a
## paper tab folded flat at the base, like the glued tab of a pop-up.
func _make_card(texture: Texture2D, tab: bool) -> Dictionary:
	var hinge := Node3D.new()
	add_child(hinge)
	var sprite := Sprite3D.new()
	sprite.pixel_size = PX
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hinge.add_child(sprite)
	if tab:
		var strip := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(texture.get_width() * PX * 0.45, 0.01, 0.12)
		strip.mesh = box
		strip.position = Vector3(0, 0.005, 0.06)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.58, 0.5)
		strip.material_override = m
		hinge.add_child(strip)
	var card := {"hinge": hinge, "sprite": sprite}
	_set_texture(card, texture)
	return card


func _set_texture(card: Dictionary, texture: Texture2D) -> void:
	var sprite: Sprite3D = card["sprite"]
	sprite.texture = texture
	sprite.offset = Vector2(0, texture.get_height() / 2.0 - PopupArt.bottom_padding(texture))


## pop 0 = lying flat (fallen back into the page), 1 = standing.
func _pose(card: Dictionary, pop: float, left: bool = false) -> void:
	var hinge: Node3D = card["hinge"]
	hinge.rotation.x = -PI / 2.0 * (1.0 - pop)
	hinge.visible = pop > 0.001
	(card["sprite"] as Sprite3D).flip_h = left


func _process(delta: float) -> void:
	sim.step(delta)
	# The camera follows the hero; late on it dips lower to show the cards
	# standing up off the page.
	var dip := smoothstep(8.5, 11.0, sim.time)
	var target := to_3d(sim.hero_pos)
	_look = _look.lerp(target, 1.0 - exp(-delta * 3.0))
	var sway := sin(sim.time * 0.4) * 1.2
	_camera.position = _look + Vector3(sway, CAMERA_HEIGHT * (1.0 - dip * 0.55), CAMERA_BACK * (1.0 + dip * 0.15))
	_camera.look_at(_look + Vector3(0, 0.6, 0))
	for card in _props:
		_pose(card, PopupSim.pop_curve(sim.time - float(card["appear"]), 0.6))
	_set_texture(_hero, PopupArt.frame(_hero_info, sim.hero_anim(), sim.time))
	_hero["hinge"].position = to_3d(sim.hero_pos)
	_pose(_hero, PopupSim.pop_curve(sim.time - 0.9, 0.6), sim.hero_left == not bool(_hero_info["faces_left"]))
	var seen := {}
	for z in sim.zombies:
		var id: int = z["id"]
		seen[id] = true
		if not _zombies.has(id):
			_zombies[id] = _make_card(PopupArt.frame(_zombie_info, "move", 0.0), false)
		var card: Dictionary = _zombies[id]
		card["hinge"].position = to_3d(z["pos"])
		var age: float = sim.time - float(z["born"])
		_set_texture(card, PopupArt.frame(_zombie_info, "move", age))
		var pop := PopupSim.pop_curve(age, 0.6)
		var died: float = z["died"]
		if died >= 0.0 and sim.time >= died:
			pop = 1.0 - ease(clampf((sim.time - died) / 0.35, 0.0, 1.0), 2.0)
			(card["sprite"] as Sprite3D).modulate = Color(1, 0.55, 0.5)
		_pose(card, pop, z["left"] == not bool(_zombie_info["faces_left"]))
	for id in _zombies.keys():
		if not seen.has(id):
			(_zombies[id]["hinge"] as Node).queue_free()
			_zombies.erase(id)
	_update_arrows()


func _update_arrows() -> void:
	while _arrows.size() < sim.shots.size():
		var arrow := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.04, 0.5)
		arrow.mesh = box
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.9, 0.8)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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
		var from := to_3d(shot["from"], 0.0) + Vector3(0, 0.5, 0)
		var to := to_3d(shot["to"], 0.0) + Vector3(0, 0.5, 0)
		arrow.position = from.lerp(to, t)
		if from.distance_to(to) > 0.01:
			arrow.look_at_from_position(arrow.position, arrow.position + (to - from), Vector3.UP)
