extends Node2D
## Option 1: stays fully 2D. Things fold up from the floor like a pop-up
## page, standing sprites lean away from the middle of the screen like
## cardboard cut-outs seen from above, and each has a paper edge and a cast
## shadow. Run this scene (F6) to watch it.

const PAPER := preload("res://prototypes/popup_book/paper.gdshader")
## How far standing things lean at the screen's edge (radians of skew).
const LEAN := 0.22
## Lower on screen = nearer the eye = a touch taller.
const DEPTH_STRETCH := 0.12
const SHADOW_DIR := 0.75  # skew of the cast shadows (light from top left)

var sim := PopupSim.new()
var _world: Node2D
var _camera: Camera2D
var _paper: ShaderMaterial
var _props: Array[Dictionary] = []  # {holder, body, shadow, appear}
var _zombies := {}  # id -> {holder, body, shadow}
var _hero: Dictionary
var _arrows: Node2D
var _hero_info: Dictionary
var _zombie_info: Dictionary


func _ready() -> void:
	_paper = ShaderMaterial.new()
	_paper.shader = PAPER
	_hero_info = PopupArt.sheet(PopupArt.HERO_SHEET)
	_zombie_info = PopupArt.sheet(PopupArt.ZOMBIE_SHEET)
	var floor_sprite := Sprite2D.new()
	floor_sprite.texture = ImageTexture.create_from_image(PopupArt.floor_image(Vector2i(PopupSim.ROOM)))
	floor_sprite.centered = false
	floor_sprite.modulate = Color(0.55, 0.53, 0.62)
	floor_sprite.z_index = -10  # under the cast shadows
	add_child(floor_sprite)
	_world = Node2D.new()
	_world.y_sort_enabled = true
	add_child(_world)
	for row in PopupSim.PROPS:
		var card := _make_card(PopupArt.prop_texture(row[0], row[1]))
		card["holder"].position = row[2]
		card["appear"] = row[3]
		_props.append(card)
	_hero = _make_card(PopupArt.frame(_hero_info, "run", 0.0))
	_arrows = Node2D.new()
	_arrows.z_index = 10
	_arrows.draw.connect(_draw_arrows)
	add_child(_arrows)
	_camera = Camera2D.new()
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(PopupSim.ROOM.x)
	_camera.limit_bottom = int(PopupSim.ROOM.y)
	_camera.position_smoothing_enabled = true
	add_child(_camera)
	PopupArt.caption(self, "Option 1: 2D paper cut-outs (fold up, lean, paper edge, cast shadow)")


## A standing thing: a holder at its base, the sprite above it, and a
## shadow cast on the floor behind it.
func _make_card(texture: Texture2D) -> Dictionary:
	var holder := Node2D.new()
	var shadow := Sprite2D.new()
	shadow.texture = texture
	shadow.modulate = Color(0.0, 0.0, 0.05, 0.38)
	shadow.z_index = -1
	holder.add_child(shadow)
	var body := Sprite2D.new()
	body.texture = texture
	body.material = _paper
	holder.add_child(body)
	_world.add_child(holder)
	var card := {"holder": holder, "body": body, "shadow": shadow}
	_set_texture(card, texture)
	return card


func _set_texture(card: Dictionary, texture: Texture2D) -> void:
	var base := float(texture.get_height()) / 2.0 - PopupArt.bottom_padding(texture)
	for key in ["body", "shadow"]:
		var sprite: Sprite2D = card[key]
		sprite.texture = texture
		sprite.offset = Vector2(0, -base)


## Stand a card up: pop is how far it's unfolded (0 flat, 1 standing).
func _pose(card: Dictionary, pop: float, left: bool = false) -> void:
	var holder: Node2D = card["holder"]
	var body: Sprite2D = card["body"]
	var shadow: Sprite2D = card["shadow"]
	var view := get_viewport_rect().size
	var centre := _camera.get_screen_center_position()
	var off := (holder.position - centre) / (view / 2.0)
	var height := pop * (1.0 + off.y * DEPTH_STRETCH)
	body.scale = Vector2(-1.0 if left else 1.0, maxf(height, 0.0))
	body.skew = clampf(off.x, -1.2, 1.2) * LEAN * pop
	# The shadow lies on the floor behind the card and grows as it stands up.
	shadow.scale = Vector2(body.scale.x, maxf(pop, 0.0) * 0.5)
	shadow.skew = SHADOW_DIR * signf(body.scale.x)
	shadow.visible = pop > 0.01
	holder.visible = pop > 0.001


func _process(delta: float) -> void:
	sim.step(delta)
	_camera.position = sim.hero_pos
	for card in _props:
		_pose(card, PopupSim.pop_curve(sim.time - float(card["appear"])))
	# Hero.
	_set_texture(_hero, PopupArt.frame(_hero_info, sim.hero_anim(), sim.time))
	_hero["holder"].position = sim.hero_pos
	_pose(_hero, PopupSim.pop_curve(sim.time - 0.9), sim.hero_left == not bool(_hero_info["faces_left"]))
	# Zombies rise out of the page, fold back down when shot.
	var seen := {}
	for z in sim.zombies:
		var id: int = z["id"]
		seen[id] = true
		if not _zombies.has(id):
			_zombies[id] = _make_card(PopupArt.frame(_zombie_info, "move", 0.0))
		var card: Dictionary = _zombies[id]
		card["holder"].position = z["pos"]
		var age: float = sim.time - float(z["born"])
		_set_texture(card, PopupArt.frame(_zombie_info, "move", age))
		var pop := PopupSim.pop_curve(age)
		var died: float = z["died"]
		if died >= 0.0 and sim.time >= died:
			var fold := clampf((sim.time - died) / 0.3, 0.0, 1.0)
			pop = 1.0 - ease(fold, 2.0)
			card["body"].modulate = Color(1, 1, 1).lerp(Color(1, 0.5, 0.45), fold)
		_pose(card, pop, z["left"] == not bool(_zombie_info["faces_left"]))
	for id in _zombies.keys():
		if not seen.has(id):
			(_zombies[id]["holder"] as Node).queue_free()
			_zombies.erase(id)
	_arrows.queue_redraw()


func _draw_arrows() -> void:
	for shot in sim.shots:
		var t: float = (sim.time - float(shot["born"])) / 0.15
		var from: Vector2 = shot["from"]
		var to: Vector2 = shot["to"]
		var head := from.lerp(to, clampf(t, 0.0, 1.0))
		var tail := from.lerp(to, clampf(t - 0.35, 0.0, 1.0))
		_arrows.draw_line(tail, head, Color(0.95, 0.92, 0.84), 2.0)
		_arrows.draw_line(tail, head, Color(0.45, 0.3, 0.2), 1.0)
