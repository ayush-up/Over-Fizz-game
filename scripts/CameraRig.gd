class_name CameraRig
extends Node3D

## CameraRig — coordinates Camera3D, PhantomCameraHost, and the freestyle FollowPCam.
## Uses a non-rotating FollowProxy Node3D as the PhantomCamera3D target so bottle flips
## NEVER rotate the camera offset or dead zone.
## Applies smooth aim/velocity look-ahead and bounds clamping right after PhantomCameraHost
## updates Camera3D (via process_priority = 100).

@export var camera_path: NodePath
@export var follow_pcam_path: NodePath
@export var base_ortho_size: float = 11.5
@export var active_priority: int = 20
@export var inactive_priority: int = 0

var _camera: Camera3D = null
var _pcam_host: PhantomCameraHost = null
var _follow_pcam: PhantomCamera3D = null
var _follow_proxy: Node3D = null

var _settings: CameraSettings = CameraSettings.new()
var _active_zone: CameraZone = null
var _active_zone_pcam: PhantomCamera3D = null
var _global_bounds: CameraBounds = null

var _current_look_ahead: Vector2 = Vector2.ZERO
var _current_room_bias: Vector2 = Vector2.ZERO
var _applied_post_offset: Vector3 = Vector3.ZERO
var _last_final_pos: Vector3 = Vector3.ZERO
var _has_applied_once: bool = false
var _last_bottle_pos: Vector3 = Vector3.ZERO
var _has_initialized_proxy: bool = false

func _ready() -> void:
	# Run strictly AFTER PhantomCameraHost._process() (which sets process_priority = 300)
	# so look-ahead & bounds clamp apply on the exact same frame with zero overwrite or lag.
	process_priority = 310

	_camera = get_node_or_null(camera_path) as Camera3D if camera_path else null
	if not _camera:
		_camera = get_viewport().get_camera_3d()

	if _camera:
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = base_ortho_size
		_camera.rotation = Vector3.ZERO
		for child in _camera.get_children():
			if child is PhantomCameraHost:
				_pcam_host = child as PhantomCameraHost
				break
		if not _pcam_host:
			_pcam_host = PhantomCameraHost.new()
			_pcam_host.name = "PhantomCameraHost"
			_camera.add_child(_pcam_host)

	# Non-rotating follow proxy so the bottle's 360-degree flips never spin the camera offset!
	_follow_proxy = Node3D.new()
	_follow_proxy.name = "FollowProxy"
	_follow_proxy.top_level = true
	add_child(_follow_proxy)

	_follow_pcam = get_node_or_null(follow_pcam_path) as PhantomCamera3D if follow_pcam_path else null
	if not _follow_pcam:
		for child in get_children():
			if child is PhantomCamera3D:
				_follow_pcam = child as PhantomCamera3D
				break
	if not _follow_pcam:
		_follow_pcam = PhantomCamera3D.new()
		_follow_pcam.name = "FollowPCam"
		add_child(_follow_pcam)

	_configure_follow_pcam(_follow_pcam, _settings)
	if _follow_pcam.priority != active_priority:
		_follow_pcam.priority = active_priority

func _configure_follow_pcam(pcam: PhantomCamera3D, settings: CameraSettings) -> void:
	pcam.follow_mode = PhantomCamera3D.FollowMode.FRAMED
	pcam.follow_target = _follow_proxy
	pcam.follow_offset = Vector3(settings.offset.x, settings.offset.y, 0.0)
	pcam.follow_distance = settings.follow_distance
	pcam.follow_damping = true
	pcam.follow_damping_value = settings.damping
	pcam.dead_zone_width = settings.dead_zone_width
	pcam.dead_zone_height = settings.dead_zone_height
	pcam.dead_zone_depth = Vector2(0.5, 0.5)
	pcam.center_on_active = true
	pcam.follow_lookahead = false # Handled cleanly in XY with aim+velocity blending below
	pcam.tween_on_load = false
	pcam.rotation = Vector3.ZERO

	var tween := PhantomCameraTween.new()
	tween.duration = settings.tween_duration
	tween.transition = settings.tween_transition
	tween.ease = settings.tween_ease
	pcam.tween_resource = tween

	var cam_res := pcam.camera_3d_resource
	if not cam_res:
		cam_res = Camera3DResource.new()
	else:
		cam_res = cam_res.duplicate()
	cam_res.projection = Camera3DResource.ProjectionType.ORTHOGONAL
	cam_res.size = settings.ortho_size
	pcam.camera_3d_resource = cam_res

func set_global_bounds(bounds: CameraBounds) -> void:
	_global_bounds = bounds

func _set_pcam_priority(pcam: PhantomCamera3D, value: int) -> void:
	if pcam and pcam.priority != value:
		pcam.priority = value

func activate_zone(zone: CameraZone, settings: CameraSettings) -> void:
	if _active_zone_pcam and _active_zone_pcam != _follow_pcam:
		_set_pcam_priority(_active_zone_pcam, inactive_priority)

	_active_zone = zone
	_settings = settings.duplicate_settings()

	if not zone:
		# Return to default freestyle follow camera
		_active_zone_pcam = _follow_pcam
		_apply_live_follow_settings(_follow_pcam, _settings)
		_set_pcam_priority(_follow_pcam, active_priority)
		return

	var zone_pcam := zone.get_zone_pcam()
	if zone.zone_mode == CameraZone.ZoneMode.ROOM_FIXED and zone_pcam:
		_set_pcam_priority(_follow_pcam, inactive_priority)
		_active_zone_pcam = zone_pcam
		_set_pcam_priority(zone_pcam, active_priority)
	else:
		# Custom FOLLOW zone (either its own PhantomCamera3D or reusing FollowPCam smoothly)
		if zone_pcam and zone_pcam != _follow_pcam:
			zone_pcam.follow_target = _follow_proxy
			_configure_follow_pcam(zone_pcam, _settings)
			_set_pcam_priority(_follow_pcam, inactive_priority)
			_active_zone_pcam = zone_pcam
			_set_pcam_priority(zone_pcam, active_priority)
		else:
			_active_zone_pcam = _follow_pcam
			_apply_live_follow_settings(_follow_pcam, _settings)
			_set_pcam_priority(_follow_pcam, active_priority)

func _apply_live_follow_settings(pcam: PhantomCamera3D, settings: CameraSettings) -> void:
	pcam.follow_offset = Vector3(settings.offset.x, settings.offset.y, 0.0)
	pcam.follow_distance = settings.follow_distance
	pcam.follow_damping_value = settings.damping
	pcam.dead_zone_width = settings.dead_zone_width
	pcam.dead_zone_height = settings.dead_zone_height
	if pcam.camera_3d_resource:
		pcam.camera_3d_resource.size = settings.ortho_size
	if pcam.tween_resource:
		pcam.tween_resource.duration = settings.tween_duration
		pcam.tween_resource.transition = settings.tween_transition
		pcam.tween_resource.ease = settings.tween_ease

func update_camera(delta: float, settings: CameraSettings, intent: Dictionary) -> void:
	if not _camera or not _follow_proxy:
		return

	_settings = settings
	var bottle_pos: Vector3 = intent.get("position", Vector3.ZERO)
	_last_bottle_pos = bottle_pos

	# Keep FollowProxy strictly non-rotated on the bottle's world position
	if not _has_initialized_proxy:
		_follow_proxy.global_position = bottle_pos
		_follow_proxy.global_rotation = Vector3.ZERO
		_has_initialized_proxy = true
	else:
		_follow_proxy.global_position = bottle_pos
		_follow_proxy.global_rotation = Vector3.ZERO

	# --- Desired look-ahead in world XY (matches CAMERA_DESIGN.md) ---
	var target_look := Vector2.ZERO
	var is_aiming: bool = intent.get("is_aiming", false)
	var is_grounded: bool = intent.get("is_grounded", false)
	var aim_dir: Vector2 = intent.get("aim_direction", Vector2.ZERO)
	var vel: Vector3 = intent.get("velocity", Vector3.ZERO)

	if is_aiming and aim_dir.length() > 0.01:
		target_look = aim_dir * _settings.look_ahead
	elif not is_grounded and vel.length() > 0.5:
		var vel_xy := Vector2(vel.x, vel.y)
		var mag := minf(vel_xy.length() * _settings.velocity_look_ahead_speed_scale, _settings.velocity_look_ahead)
		target_look = vel_xy.normalized() * mag
	else:
		# Idle / grounded: decay smoothly back to zero
		target_look = Vector2.ZERO

	var smooth_alpha := clampf(1.0 - exp(-_settings.look_ahead_smoothing * delta), 0.0, 1.0)
	_current_look_ahead = _current_look_ahead.lerp(target_look, smooth_alpha)

	# --- Gentle room tracking bias when inside a ROOM_FIXED zone ---
	if _active_zone and _active_zone.zone_mode == CameraZone.ZoneMode.ROOM_FIXED and _active_zone_pcam:
		var anchor := _active_zone.get_room_anchor()
		var delta_xy := Vector2(bottle_pos.x - anchor.x, bottle_pos.y - anchor.y)
		var max_shift := _active_zone.room_follow_max_shift
		var target_bias := Vector2(
			clampf(delta_xy.x * _active_zone.room_follow_influence, -max_shift.x, max_shift.x),
			clampf(delta_xy.y * _active_zone.room_follow_influence, -max_shift.y, max_shift.y)
		)
		var bias_alpha := clampf(1.0 - exp(-4.0 * delta), 0.0, 1.0)
		_current_room_bias = _current_room_bias.lerp(target_bias, bias_alpha)
		_active_zone_pcam.global_position = Vector3(
			anchor.x + _current_room_bias.x,
			anchor.y + _current_room_bias.y,
			anchor.z
		)
	else:
		_current_room_bias = _current_room_bias.lerp(Vector2.ZERO, clampf(1.0 - exp(-5.0 * delta), 0.0, 1.0))

func _process(_delta: float) -> void:
	if not _camera:
		return

	# If PhantomCameraHost didn't overwrite camera_3d this frame, undo our previous
	# post-offset so look-ahead and bounds clamping can NEVER accumulate across frames.
	var base_pos := _camera.global_position
	if _has_applied_once and base_pos.is_equal_approx(_last_final_pos):
		base_pos -= _applied_post_offset

	var look_scale := 0.55 if (_active_zone and _active_zone.zone_mode == CameraZone.ZoneMode.ROOM_FIXED) else 1.0
	var look_offset := Vector3(_current_look_ahead.x * look_scale, _current_look_ahead.y * look_scale, 0.0)
	var pos := base_pos + look_offset

	# Clamp to active zone bounds first, or global CameraBounds if set
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var ortho_size := _camera.size

	if _settings.use_bounds and _settings.bounds_clamp.size.x > 0.0 and _settings.bounds_clamp.size.y > 0.0:
		pos = _clamp_rect(pos, _settings.bounds_clamp, ortho_size, aspect)
	elif _global_bounds:
		pos = _global_bounds.clamp_position(pos, ortho_size, aspect)

	# Keep camera rotation upright (no drift)
	_applied_post_offset = pos - base_pos
	_last_final_pos = pos
	_has_applied_once = true
	_camera.global_position = pos
	_camera.rotation = Vector3.ZERO

func _clamp_rect(pos: Vector3, r: Rect2, ortho_size: float, aspect: float) -> Vector3:
	var half_h := ortho_size * 0.5
	var half_w := half_h * aspect
	var min_x := r.position.x + half_w
	var max_x := r.end.x - half_w
	var min_y := r.position.y + half_h
	var max_y := r.end.y - half_h
	var out := pos
	out.x = clampf(out.x, min_x, max_x) if min_x <= max_x else r.get_center().x
	out.y = clampf(out.y, min_y, max_y) if min_y <= max_y else r.get_center().y
	return out

func get_camera() -> Camera3D:
	return _camera

func get_follow_pcam() -> PhantomCamera3D:
	return _follow_pcam
