class_name CameraManager
extends Node

## Tracks active CameraZone volumes, resolves overlap priority,
## hands zone transitions to CameraRig (PhantomCamera3D), and streams
## live BottleController CameraIntent every physics tick.

@export var bottle: NodePath
@export var camera_rig: NodePath

@export_group("Default Freestyle Follow")
@export var default_offset: Vector3 = Vector3(1.5, 1.4, 0.0)
@export var default_follow_distance: float = 18.0
@export var default_ortho_size: float = 11.5
@export var default_look_ahead: float = 3.2
@export var default_velocity_look_ahead: float = 2.6
@export var default_look_ahead_smoothing: float = 5.5
@export var default_damping: Vector3 = Vector3(0.18, 0.20, 0.1)
@export var default_dead_zone_width: Vector2 = Vector2(0.16, 0.16)
@export var default_dead_zone_height: Vector2 = Vector2(0.14, 0.14)
@export var default_tween_duration: float = 0.75

var _bottle: Node3D = null
var _camera_rig: CameraRig = null
var _default_settings: CameraSettings = CameraSettings.new()
var _current_settings: CameraSettings = CameraSettings.new()
var _target_settings: CameraSettings = CameraSettings.new()
var _active_zone: CameraZone = null
var _has_evaluated_initial_zone: bool = false

func _ready() -> void:
	_bottle = get_node_or_null(bottle) as Node3D if bottle else null
	_camera_rig = get_node_or_null(camera_rig) as CameraRig if camera_rig else null

	_default_settings.offset = default_offset
	_default_settings.follow_distance = default_follow_distance
	_default_settings.ortho_size = default_ortho_size
	_default_settings.look_ahead = default_look_ahead
	_default_settings.velocity_look_ahead = default_velocity_look_ahead
	_default_settings.look_ahead_smoothing = default_look_ahead_smoothing
	_default_settings.damping = default_damping
	_default_settings.dead_zone_width = default_dead_zone_width
	_default_settings.dead_zone_height = default_dead_zone_height
	_default_settings.tween_duration = default_tween_duration

	_current_settings = _default_settings.duplicate_settings()
	_target_settings = _default_settings.duplicate_settings()

	# Bind highest-priority global CameraBounds if present
	call_deferred("_bind_global_bounds")

func _bind_global_bounds() -> void:
	if not _camera_rig:
		return
	var best_bounds: CameraBounds = null
	var best_priority := -999999
	for node in get_tree().get_nodes_in_group("CameraBounds"):
		if node is CameraBounds:
			var b := node as CameraBounds
			if b.bounds_priority > best_priority:
				best_priority = b.bounds_priority
				best_bounds = b
	_camera_rig.set_global_bounds(best_bounds)

func _physics_process(delta: float) -> void:
	if not _camera_rig or not _bottle:
		return

	# --- Pick active CameraZone (highest priority, then highest closeness weight) ---
	var best_zone: CameraZone = null
	var best_priority: int = -999999
	var best_weight: float = 0.0
	var bottle_pos: Vector3 = _bottle.global_position

	for node in get_tree().get_nodes_in_group("CameraZone"):
		if not (node is CameraZone):
			continue
		var zone := node as CameraZone
		if not zone.contains_body(_bottle):
			continue
		var w := zone.weight_at(bottle_pos)
		if w <= 0.0:
			w = 0.01
		if zone.zone_priority > best_priority or (zone.zone_priority == best_priority and w > best_weight):
			best_priority = zone.zone_priority
			best_weight = w
			best_zone = zone

	# Switch zone (including exiting all zones back to freestyle follow = null)
	if not _has_evaluated_initial_zone or best_zone != _active_zone:
		_has_evaluated_initial_zone = true
		_active_zone = best_zone
		if _active_zone:
			_target_settings = _active_zone.get_framing_settings()
		else:
			_target_settings = _default_settings.duplicate_settings()
		_camera_rig.activate_zone(_active_zone, _target_settings)

	# Smoothly interpolate scalar settings (look_ahead, damping, ortho size, etc.)
	_current_settings = _current_settings.interpolate(_target_settings, delta * 5.0)

	# --- Read live CameraIntent properties directly from BottleController ---
	var aim_dir: Vector2 = _bottle.get("aim_direction") if "aim_direction" in _bottle else Vector2.ZERO
	var thrust_dir: Vector2 = _bottle.get("thrust_direction") if "thrust_direction" in _bottle else Vector2.ZERO
	var vel: Vector3 = _bottle.get("velocity") if "velocity" in _bottle else Vector3.ZERO
	if _bottle is RigidBody3D and vel.is_zero_approx():
		vel = (_bottle as RigidBody3D).linear_velocity
	var aiming: bool = _bottle.get("is_aiming") if "is_aiming" in _bottle else false
	var grounded: bool = _bottle.get("is_grounded") if "is_grounded" in _bottle else false

	var intent: Dictionary = {
		"aim_direction": aim_dir,
		"thrust_direction": thrust_dir,
		"velocity": vel,
		"is_aiming": aiming,
		"is_grounded": grounded,
		"position": bottle_pos,
	}
	_camera_rig.update_camera(delta, _current_settings, intent)

func get_active_zone() -> CameraZone:
	return _active_zone
