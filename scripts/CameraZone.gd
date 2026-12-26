class_name CameraZone
extends Area3D

## A framing volume (Area3D with BoxShape3D collider).
## When the bottle enters this zone, CameraManager smoothly transitions
## to this zone's PhantomCamera3D (either a fixed room shot or custom follow framing).
## If overlapping zones exist, highest zone_priority wins; ties break by weight_at().

enum ZoneMode {
	FOLLOW = 0,     ## Freestyle follow using this zone's offset, damping, dead zone, and zoom.
	ROOM_FIXED = 1, ## Frames this room/zone center with optional gentle bottle tracking bias.
}

@export_group("Zone")
@export var zone_mode: ZoneMode = ZoneMode.ROOM_FIXED
@export var zone_priority: int = 0
## Optional designer-placed PhantomCamera3D. If empty, one is created automatically as a child at runtime.
@export var phantom_camera: PhantomCamera3D = null
## How much a ROOM_FIXED camera gently nudges toward the bottle (0 = completely locked, 0.25 = subtle life).
@export_range(0.0, 1.0, 0.01) var room_follow_influence: float = 0.22
## Maximum XY nudge in meters when room_follow_influence > 0.
@export var room_follow_max_shift: Vector2 = Vector2(2.2, 1.4)

@export_group("Framing")
@export var offset: Vector3 = Vector3(0.0, 0.5, 0.0)
@export var follow_distance: float = 18.0
@export var ortho_size: float = 11.5
@export var look_ahead: float = 2.8
@export var velocity_look_ahead: float = 2.2
@export var look_ahead_smoothing: float = 5.5
@export var damping: Vector3 = Vector3(0.18, 0.20, 0.1)
@export var dead_zone_width: Vector2 = Vector2(0.16, 0.16)
@export var dead_zone_height: Vector2 = Vector2(0.14, 0.14)

@export_group("Transition")
@export var tween_duration: float = 0.85
@export var tween_transition: PhantomCameraTween.TransitionType = PhantomCameraTween.TransitionType.CUBIC
@export var tween_ease: PhantomCameraTween.EaseType = PhantomCameraTween.EaseType.EASE_IN_OUT

@export_group("Bounds")
@export var use_bounds: bool = false
@export var bounds_clamp: Rect2 = Rect2()

var _collision_shape: CollisionShape3D = null
var _zone_pcam: PhantomCamera3D = null
var _room_anchor_position: Vector3 = Vector3.ZERO
var _bodies_inside: Array[Node3D] = []

func _ready() -> void:
	add_to_group("CameraZone")
	monitoring = true
	monitorable = false

	_find_or_create_collision_shape()
	_setup_zone_pcam()

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _find_or_create_collision_shape() -> void:
	for child in get_children():
		if child is CollisionShape3D:
			_collision_shape = child as CollisionShape3D
			break

	if not _collision_shape:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "ZoneShape"
		var box := BoxShape3D.new()
		box.size = Vector3(12.0, 10.0, 6.0)
		_collision_shape.shape = box
		add_child(_collision_shape)

func _setup_zone_pcam() -> void:
	if phantom_camera:
		_zone_pcam = phantom_camera
	else:
		for child in get_children():
			if child is PhantomCamera3D:
				_zone_pcam = child as PhantomCamera3D
				break

	if not _zone_pcam and zone_mode == ZoneMode.ROOM_FIXED:
		_zone_pcam = PhantomCamera3D.new()
		_zone_pcam.name = "%s_PCam" % name
		add_child(_zone_pcam)

	if _zone_pcam:
		_zone_pcam.tween_on_load = false
		_apply_resources_to_pcam(_zone_pcam)
		if zone_mode == ZoneMode.ROOM_FIXED:
			_zone_pcam.follow_mode = PhantomCamera3D.FollowMode.NONE
			_zone_pcam.rotation = Vector3.ZERO
			_room_anchor_position = Vector3(
				global_position.x + offset.x,
				global_position.y + offset.y,
				global_position.z + follow_distance + offset.z
			)
			_zone_pcam.global_position = _room_anchor_position
		if _zone_pcam.priority != 0:
			_zone_pcam.priority = 0

func _apply_resources_to_pcam(pcam: PhantomCamera3D) -> void:
	var tween := PhantomCameraTween.new()
	tween.duration = tween_duration
	tween.transition = tween_transition
	tween.ease = tween_ease
	pcam.tween_resource = tween

	var cam_res := pcam.camera_3d_resource
	if not cam_res:
		cam_res = Camera3DResource.new()
	else:
		cam_res = cam_res.duplicate()
	cam_res.projection = Camera3DResource.ProjectionType.ORTHOGONAL
	cam_res.size = ortho_size
	pcam.camera_3d_resource = cam_res

func get_zone_pcam() -> PhantomCamera3D:
	return _zone_pcam

func get_room_anchor() -> Vector3:
	return _room_anchor_position

func get_framing_settings() -> CameraSettings:
	var s := CameraSettings.new()
	s.offset = offset
	s.follow_distance = follow_distance
	s.ortho_size = ortho_size
	s.look_ahead = look_ahead
	s.velocity_look_ahead = velocity_look_ahead
	s.look_ahead_smoothing = look_ahead_smoothing
	s.damping = damping
	s.dead_zone_width = dead_zone_width
	s.dead_zone_height = dead_zone_height
	s.tween_duration = tween_duration
	s.tween_transition = tween_transition
	s.tween_ease = tween_ease
	s.use_bounds = use_bounds
	s.bounds_clamp = bounds_clamp
	return s

func _on_body_entered(body: Node3D) -> void:
	if not _bodies_inside.has(body):
		_bodies_inside.append(body)

func _on_body_exited(body: Node3D) -> void:
	_bodies_inside.erase(body)

## True if the body was reported inside by Area3D physics OR its position lies inside the zone box.
func contains_body(body: Node3D) -> bool:
	if _bodies_inside.has(body):
		return true
	return contains_point(body.global_position)

func contains_point(world_pos: Vector3) -> bool:
	if not _collision_shape or not (_collision_shape.shape is BoxShape3D):
		return false
	var box := _collision_shape.shape as BoxShape3D
	var local_pos := _collision_shape.to_local(world_pos)
	var half := box.size * 0.5
	return (
		absf(local_pos.x) <= half.x
		and absf(local_pos.y) <= half.y
		and absf(local_pos.z) <= half.z
	)

## Returns normalized closeness to zone center (0 outside, 1 at center) for overlap tie-breaking.
func weight_at(world_pos: Vector3) -> float:
	if not _collision_shape or not (_collision_shape.shape is BoxShape3D):
		return 0.0
	if not contains_point(world_pos):
		return 0.0
	var box := _collision_shape.shape as BoxShape3D
	var local_pos := _collision_shape.to_local(world_pos)
	var half := box.size * 0.5
	var nx := absf(local_pos.x) / maxf(half.x, 0.001)
	var ny := absf(local_pos.y) / maxf(half.y, 0.001)
	var edge_dist := maxf(nx, ny)
	return clampf(1.0 - edge_dist, 0.01, 1.0)
