class_name CameraController
extends Camera3D

@export var target: Node3D
@export var follow_offset: Vector3 = Vector3(1.5, 1.8, 18.0)
@export var smooth_speed: float = 5.5
@export var base_ortho_size: float = 11.5

func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = base_ortho_size
	rotation_degrees = Vector3()
	get_viewport().size_changed.connect(_adapt_aspect)
	_adapt_aspect()

func _adapt_aspect() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.y <= 0.0:
		return
	var aspect := vp_size.x / vp_size.y
	if aspect < 1.5:
		size = base_ortho_size * (1.5 / aspect)
	else:
		size = base_ortho_size

func _physics_process(_delta: float) -> void:
	if not target:
		return
	# Get aim look direction from bottle if available
	var aim_dir: Vector2 = Vector2()
	var bottle = get_node_or_null("../Bottle") if target else null
	if bottle and bottle.has_method("is_aiming") and bottle.is_aiming():
		aim_dir = bottle.get_aim_look_direction()
	# Camera lookahead: move forward in aim direction when dragging
	var look_ahead: float = aim_dir.length() * 3.0
	# Apply lookahead offset along aim direction on XZ plane
	var aim_offset: Vector3 = Vector3(aim_dir.x, 0.0, -aim_dir.y) * look_ahead
	var new_offset = follow_offset + aim_offset
	# Keep minimum distance from bottle
	var bottle_to_cam = global_position - target.global_position
	if bottle_to_cam.length() < 10.0:
		new_offset = new_offset.normalized() * 10.0
	global_position = target.global_position + new_offset
