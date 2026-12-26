class_name LevelManager
extends Node

@export var bottle: Node
@export var mobile_controls: Node
@export var kill_y: float = -10.0

var current_checkpoint: Transform3D

func _ready() -> void:
	if bottle:
		current_checkpoint = bottle.global_transform

func _process(_delta: float) -> void:
	if bottle and bottle.global_position.y < kill_y:
		respawn_bottle()

func set_checkpoint(new_pos: Vector3) -> void:
	current_checkpoint = Transform3D(Basis.IDENTITY, new_pos)
	if mobile_controls and mobile_controls.has_method("set_status"):
		mobile_controls.set_status("Checkpoint reached!")

func respawn_bottle() -> void:
	if bottle and bottle.has_method("reset_to"):
		bottle.reset_to(current_checkpoint)
	if mobile_controls and mobile_controls.has_method("set_status"):
		mobile_controls.set_status("Respawned")

func complete_level() -> void:
	if mobile_controls and mobile_controls.has_method("set_status"):
		mobile_controls.set_status("Area E Complete! You Win!")
