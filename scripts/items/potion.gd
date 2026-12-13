extends Node
class_name Potion
## A life or mana potion on the hero (key 1 / key 2). It holds charges and
## a drink uses CHARGES_PER_USE of them to restore part of your life or mana
## over DURATION seconds. Kills fill it back up: magic, rare, unique enemies
## and bosses give more charges than normal ones (see KILL_CHARGES).
## The potions are children of the hero, so they keep their charges from room
## to room (the hero is carried over, see RunState).

enum Kind { LIFE, MANA }

const MAX_CHARGES := 30.0
const CHARGES_PER_USE := 10.0
## Charges per kill, by Enemy.EnemyType (normal, magic, rare, unique, boss).
const KILL_CHARGES := { 0: 1.0, 1: 3.0, 2: 6.0, 3: 10.0, 4: 30.0 }
## This script, so it can refer to itself without the global class list.
const SELF := preload("res://scripts/items/potion.gd")
## Share of max life / max mana one drink restores.
const RECOVERY := { Kind.LIFE: 0.4, Kind.MANA: 0.5 }
## Seconds a drink takes to restore it all.
const DURATION := 2.0
const NAMES := { Kind.LIFE: "Life Potion", Kind.MANA: "Mana Potion" }

signal drunk
signal charges_changed

var kind := Kind.LIFE
var charges := MAX_CHARGES
## Still to restore from drinks in progress, and how fast.
var _left := 0.0
var _rate := 0.0


## The hero's potion of this kind, made (full) the first time it is asked for.
static func get_for(character: BaseCharacter, kind_: Kind) -> Node:
	var node_name := "LifePotion" if kind_ == Kind.LIFE else "ManaPotion"
	var potion := character.get_node_or_null(node_name)
	if potion == null:
		potion = SELF.new()
		potion.kind = kind_
		potion.name = node_name
		character.add_child(potion)
	return potion


## A kill fills the hero's potions (only ones they already have).
static func on_kill(character: BaseCharacter, enemy_type: int) -> void:
	if not is_instance_valid(character):
		return
	var amount: float = KILL_CHARGES.get(enemy_type, 1.0)
	for child in character.get_children():
		if child.get_script() == SELF:
			child.add_charges(amount)


func add_charges(amount: float) -> void:
	var before := charges
	charges = minf(charges + amount, MAX_CHARGES)
	if charges != before:
		charges_changed.emit()


## How many drinks it holds right now.
func get_uses() -> int:
	return floori(charges / CHARGES_PER_USE)


func is_drinking() -> bool:
	return _left > 0.0


## Why it can't be drunk now ("" if it can).
func get_block_reason() -> String:
	var character := get_parent() as BaseCharacter
	if character == null or character.health <= 0.0:
		return "dead"
	if charges < CHARGES_PER_USE:
		return "Not enough charges"
	if _current() >= _maximum():
		return "Life is full" if kind == Kind.LIFE else "Mana is full"
	return ""


## Drinks it. Drinking again while one is still working adds to it.
func drink() -> bool:
	if get_block_reason() != "":
		return false
	charges -= CHARGES_PER_USE
	_left += _maximum() * RECOVERY[kind]
	_rate = _left / DURATION
	charges_changed.emit()
	drunk.emit()
	Sfx.play("potion", -4.0)
	var glow := DrinkGlow.new()
	glow.colour = Color(1.0, 0.3, 0.3) if kind == Kind.LIFE else Color(0.4, 0.65, 1.0)
	get_parent().add_child(glow)
	return true


func _current() -> float:
	var character := get_parent() as BaseCharacter
	return character.health if kind == Kind.LIFE else character.mana


func _maximum() -> float:
	var character := get_parent() as BaseCharacter
	return character.max_health if kind == Kind.LIFE else character.max_mana


func _physics_process(delta: float) -> void:
	if _left <= 0.0:
		return
	var character := get_parent() as BaseCharacter
	if character == null or character.health <= 0.0:
		_left = 0.0
		return
	var amount := minf(_rate * delta, _left)
	_left -= amount
	if kind == Kind.LIFE:
		character.heal(amount)
	else:
		character.restore_mana(amount)


## Motes of the potion's colour rising round the hero while it works.
class DrinkGlow extends Node2D:
	const MOTES := 16
	var colour := Color.RED
	var _time := 0.0
	var _seeds: Array[Vector3] = []  # x offset, start delay, speed

	func _ready() -> void:
		z_index = 1
		material = CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # glows in the dark
		for i in MOTES:
			_seeds.append(Vector3(randf_range(-7, 7), randf() * 0.5, randf_range(14, 24)))

	func _process(delta: float) -> void:
		_time += delta
		if _time >= SELF.DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - smoothstep(SELF.DURATION - 0.5, SELF.DURATION, _time)
		for s in _seeds:
			var t := fmod(_time + s.y, 0.6) / 0.6  # each mote loops every 0.6s
			var at := Vector2(roundf(s.x + sin(_time * 5.0 + s.x) * 1.5), roundf(6.0 - t * s.z))
			var a := sin(t * PI) * fade
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color(colour, 0.35 * a))
			draw_rect(Rect2(at, Vector2.ONE), Color(colour.lightened(0.6), a))
