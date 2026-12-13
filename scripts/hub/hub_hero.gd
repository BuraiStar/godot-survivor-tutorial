extends Node2D
class_name HubHero
## One of your other heroes, waiting in the hub. Idles (breathing, glancing
## at the middle of the hub); talk to it (E) to play as it instead.

## Index into RunState.heroes.
var hero_index := 0
var hero_name := ""
var _sprite: Sprite2D
var _animator: HeroAnimator
var _shadow: CharacterShadow
var _label: Label
var _time := 0.0


func _ready() -> void:
	_shadow = CharacterShadow.new()
	_shadow.radius = Vector2(7, 2.6)
	_shadow.position = Vector2(0, 9)
	add_child(_shadow)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-40, -34)
	_label.size = Vector2(80, 10)
	_label.modulate = Color(0.85, 0.8, 0.7, 0.8)
	_label.z_index = 20
	add_child(_label)
	set_hero(hero_index)


## Shows this hero (rebuilds the sprite and its animations).
func set_hero(index: int) -> void:
	hero_index = index
	hero_name = Hub.hero_name_of(index)
	if _sprite != null:
		_sprite.queue_free()
	if _animator != null:
		_animator.queue_free()
	_sprite = Sprite2D.new()
	_sprite.texture = HeroSprites.get_texture(hero_name)
	_sprite.scale = Vector2.ONE * HeroSprites.SCALE
	add_child(_sprite)
	_animator = HeroSprites.make_animator(hero_name)
	if _animator != null:
		_sprite.scale = Vector2.ONE * HeroSprites.ANIMATED_SCALE
		add_child(_animator)
		_animator.attach(_sprite)
	if _label != null:
		_label.text = hero_name


func _process(delta: float) -> void:
	_time += delta
	# Face the middle of the hub.
	var facing := -signf(position.x) if position.x != 0.0 else 1.0
	if _animator != null:
		_animator.update(delta, Vector2.ZERO, facing)
	elif _sprite != null:
		_sprite.flip_h = facing < 0.0
	if _sprite != null:
		_sprite.position.y = sin(_time * 2.2) * 0.4
