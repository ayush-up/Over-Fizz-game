class_name SodaBottleController
extends RigidBody3D

@export_group("Slingshot")
@export var min_slingshot_power: float = 4.0
@export var max_slingshot_power: float = 16.0
@export var max_drag_distance: float = 220.0

@export_group("Rotation Control")
@export var thrust_angular_damping: float = 10.0
@export var idle_angular_damping: float = 4.0
@export var max_angular_speed: float = 5.5

@export_group("Thrust Forces")
@export var main_thrust_force: float = 48.0
@export var velocity_redirect_rate: float = 4.5
@export var max_thrust_speed: float = 18.0
@export var side_thrust_force: float = 12.0
@export var side_thrust_offset_y: float = 0.55

@export_group("Ground Detection")
@export var ground_normal_min_y: float = 0.35

@export_group("References")
@export var pressure_system: PressureSystem
@export var aim_line: Line2D
@export var main_jet_fx: MeshInstance3D
@export var left_jet_fx: MeshInstance3D
@export var right_jet_fx: MeshInstance3D

# State
var is_grounded: bool = false
var _ground_contact_grace: float = 0.0
const GROUND_GRACE_TIME: float = 0.12

# Input flags (set by MobileControls)
var main_thrust_held: bool = false
var left_side_thrust_held: bool = false
var right_side_thrust_held: bool = false

# Visual flags synced from _integrate_forces
var _main_fx_on: bool = false
var _left_fx_on: bool = false
var _right_fx_on: bool = false

# Camera intent read by CameraManager / CameraRig / CameraZone volumes
var aim_direction: Vector2 = Vector2.ZERO
var thrust_direction: Vector2 = Vector2.ZERO
var velocity: Vector3 = Vector3.ZERO
var is_aiming: bool = false
var is_grounded_var: bool = false  # kept for compatibility with existing scripts

# Slingshot drag state
var _is_aiming: bool = false
var _drag_touch_index: int = -1
var _drag_start_screen: Vector2 = Vector2()
var _drag_current_screen: Vector2 = Vector2()
var _pending_slingshot_impulse: Vector3 = Vector3()
var _has_pending_impulse: bool = false

var spawn_transform: Transform3D

func _ready() -> void:
	spawn_transform = global_transform
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	can_sleep = false

	if aim_line:
		aim_line.visible = false
		aim_line.width = 6.0
		aim_line.default_color = Color(1.0, 0.92, 0.35, 0.95)
		aim_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		aim_line.end_cap_mode = Line2D.LINE_CAP_ROUND

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt: float = state.step

	# 1. Contact-based ground detection regardless of bottle orientation
	var touching_ground := false
	for i in range(state.get_contact_count()):
		var normal: Vector3 = state.get_contact_local_normal(i)
		if normal.y >= ground_normal_min_y:
			touching_ground = true
			break

	if touching_ground:
		is_grounded = true
		_ground_contact_grace = GROUND_GRACE_TIME
	elif _ground_contact_grace > 0.0:
		_ground_contact_grace -= dt
		is_grounded = _ground_contact_grace > 0.0
	else:
		is_grounded = false

	# 2. Keep strictly on Z = 0 plane
	var xform: Transform3D = state.transform
	xform.origin.z = 0.0
	state.transform = xform
	state.linear_velocity.z = 0.0

	# 3. Apply slingshot impulse
	if _has_pending_impulse:
		state.linear_velocity = Vector3()
		state.apply_central_impulse(_pending_slingshot_impulse)
		_has_pending_impulse = false
		is_grounded = false
		_ground_contact_grace = 0.0

	# 4. Read live inputs
	var active_main: bool = main_thrust_held or Input.is_key_pressed(KEY_SPACE)
	var active_left: bool = left_side_thrust_held or Input.is_key_pressed(KEY_A)
	var active_right: bool = right_side_thrust_held or Input.is_key_pressed(KEY_D)

	var any_thrust_used := false
	_main_fx_on = false
	_left_fx_on = false
	_right_fx_on = false

	# Live basis from the physics solver (updates every step as bottle rotates)
	var world_up: Vector3 = state.transform.basis.y.normalized()
	var world_right: Vector3 = state.transform.basis.x.normalized()
	var cap_offset: Vector3 = world_up * side_thrust_offset_y

	# 5. Independent side thrust (real physical torque at cap offset)
	if active_left and pressure_system and pressure_system.consume(pressure_system.side_thrust_consumption_multiplier, dt):
		state.apply_force(world_right * side_thrust_force, cap_offset)
		_left_fx_on = true
		any_thrust_used = true

	if active_right and pressure_system and pressure_system.consume(pressure_system.side_thrust_consumption_multiplier, dt):
		state.apply_force(-world_right * side_thrust_force, cap_offset)
		_right_fx_on = true
		any_thrust_used = true

	# 6. Real-time main thrust opposite to live cap direction
	var active_thrust_dir: Vector3 = Vector3.ZERO
	if active_main and pressure_system and pressure_system.consume(1.0, dt):
		var thrust_dir: Vector3 = -world_up
		thrust_dir.z = 0.0
		thrust_dir = thrust_dir.normalized()
		active_thrust_dir = thrust_dir

		var vel: Vector3 = state.linear_velocity
		var along_speed: float = vel.dot(thrust_dir)
		var along_vel: Vector3 = thrust_dir * along_speed
		var off_axis_vel: Vector3 = vel - along_vel

		var redirect_factor: float = exp(-velocity_redirect_rate * dt)
		var new_off_axis: Vector3 = off_axis_vel * redirect_factor

		var accel: float = main_thrust_force / maxf(mass, 0.1)
		var new_along_speed: float = minf(along_speed + accel * dt, max_thrust_speed)

		state.linear_velocity = (thrust_dir * new_along_speed) + new_off_axis
		state.linear_velocity.z = 0.0

		_main_fx_on = true
		any_thrust_used = true

	# 7. Damp leftover spin when side thrust isn't held, and clamp max spin
	var any_side_thrust := _left_fx_on or _right_fx_on
	if not any_side_thrust:
		var damping_rate := thrust_angular_damping if _main_fx_on else idle_angular_damping
		state.angular_velocity *= exp(-damping_rate * dt)

	if state.angular_velocity.length() > max_angular_speed:
		state.angular_velocity = state.angular_velocity.normalized() * max_angular_speed

	if not any_thrust_used and pressure_system:
		pressure_system.refill(dt)

	# --- Sync CameraIntent ---
	aim_direction = get_aim_look_direction()
	thrust_direction = Vector2(active_thrust_dir.x, active_thrust_dir.y)
	velocity = state.linear_velocity
	is_aiming = _is_aiming
	is_grounded_var = is_grounded

func _physics_process(_delta: float) -> void:
	# Keep aim intent ultra-responsive every tick even when physics sleeps/freezes
	is_aiming = _is_aiming
	aim_direction = get_aim_look_direction()

	if main_jet_fx:
		main_jet_fx.visible = _main_fx_on
		if _main_fx_on:
			var pulse: float = 0.9 + sin(Time.get_ticks_msec() * 0.04) * 0.18
			main_jet_fx.scale = Vector3(pulse, pulse, pulse)
	if left_jet_fx:
		left_jet_fx.visible = _left_fx_on
	if right_jet_fx:
		right_jet_fx.visible = _right_fx_on

	_update_aim_line()

func handle_slingshot_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if not _is_aiming and is_grounded:
				_is_aiming = true
				_drag_touch_index = event.index
				_drag_start_screen = event.position
				_drag_current_screen = event.position
		elif event.index == _drag_touch_index and _is_aiming:
			_release_slingshot()
	elif event is InputEventScreenDrag and _is_aiming and event.index == _drag_touch_index:
		_drag_current_screen = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not _is_aiming and is_grounded:
				_is_aiming = true
				_drag_touch_index = -99
				_drag_start_screen = event.position
				_drag_current_screen = event.position
		elif _drag_touch_index == -99 and _is_aiming:
			_release_slingshot()
	elif event is InputEventMouseMotion and _is_aiming and _drag_touch_index == -99:
		_drag_current_screen = event.position

func _release_slingshot() -> void:
	_is_aiming = false
	_drag_touch_index = -1

	if aim_line:
		aim_line.visible = false

	if not is_grounded:
		return

	var drag_vec: Vector2 = _drag_start_screen - _drag_current_screen
	var drag_len: float = drag_vec.length()
	if drag_len < 12.0:
		return

	var power_ratio: float = clampf(drag_len / max_drag_distance, 0.0, 1.0)
	var launch_power: float = lerpf(min_slingshot_power, max_slingshot_power, power_ratio)

	var launch_dir := Vector3(drag_vec.x, -drag_vec.y, 0.0).normalized()
	_pending_slingshot_impulse = launch_dir * launch_power
	_has_pending_impulse = true

func _update_aim_line() -> void:
	if not aim_line:
		return
	if not _is_aiming or not is_grounded:
		aim_line.visible = false
		return

	var cam := get_viewport().get_camera_3d()
	if not cam:
		return

	var bottle_screen: Vector2 = cam.unproject_position(global_position)
	var drag_vec: Vector2 = _drag_start_screen - _drag_current_screen
	var clamped_len: float = clampf(drag_vec.length(), 0.0, max_drag_distance)
	if clamped_len < 8.0:
		aim_line.visible = false
		return

	var aim_dir: Vector2 = drag_vec.normalized()
	aim_line.clear_points()
	aim_line.add_point(bottle_screen)
	aim_line.add_point(bottle_screen + aim_dir * clamped_len)
	aim_line.visible = true

func reset_to(target_transform: Transform3D) -> void:
	_is_aiming = false
	_drag_touch_index = -1
	_has_pending_impulse = false
	main_thrust_held = false
	left_side_thrust_held = false
	right_side_thrust_held = false
	_main_fx_on = false
	_left_fx_on = false
	_right_fx_on = false
	linear_velocity = Vector3()
	angular_velocity = Vector3()
	global_transform = target_transform
	aim_direction = Vector2.ZERO
	thrust_direction = Vector2.ZERO
	velocity = Vector3.ZERO
	is_aiming = false
	if aim_line:
		aim_line.visible = false
	if pressure_system:
		pressure_system.reset()

func get_aim_look_direction() -> Vector2:
	if not _is_aiming:
		return Vector2.ZERO
	var drag_vec: Vector2 = _drag_start_screen - _drag_current_screen
	var drag_len: float = drag_vec.length()
	if drag_len < 8.0:
		return Vector2.ZERO
	var ratio: float = clampf(drag_len / max_drag_distance, 0.0, 1.0)
	return Vector2(drag_vec.x, -drag_vec.y).normalized() * ratio

func get_thrust_direction() -> Vector2:
	return thrust_direction

func is_aiming_func() -> bool:
	return _is_aiming
