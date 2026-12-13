extends Node
## Autoload "UiSounds": every button in the game clicks when pressed.


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(Sfx.play.bind("ui_click", -6.0, 0.03, 0.03))
