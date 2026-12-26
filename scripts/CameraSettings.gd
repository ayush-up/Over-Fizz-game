class_name CameraSettings
extends Resource

## Framing parameters consumed by CameraRig / CameraManager.
## Compatible with PhantomCamera3D properties (damping, dead zone, tween, ortho size).

@export var offset: Vector3 = Vector3(1.5, 1.4, 0.0)
@export var follow_distance: float = 18.0
@export var ortho_size: float = 11.5
@export var look_ahead: float = 3.2
@export var velocity_look_ahead: float = 2.6
@export var velocity_look_ahead_speed_scale: float = 0.22
@export var look_ahead_smoothing: float = 5.5
@export var damping: Vector3 = Vector3(0.18, 0.20, 0.1)
@export var dead_zone_width: Vector2 = Vector2(0.16, 0.16)
@export var dead_zone_height: Vector2 = Vector2(0.14, 0.14)
@export var tween_duration: float = 0.75
@export var tween_transition: PhantomCameraTween.TransitionType = PhantomCameraTween.TransitionType.CUBIC
@export var tween_ease: PhantomCameraTween.EaseType = PhantomCameraTween.EaseType.EASE_IN_OUT
@export var use_bounds: bool = false
@export var bounds_clamp: Rect2 = Rect2()

func duplicate_settings() -> CameraSettings:
	var output := CameraSettings.new()
	output.offset = offset
	output.follow_distance = follow_distance
	output.ortho_size = ortho_size
	output.look_ahead = look_ahead
	output.velocity_look_ahead = velocity_look_ahead
	output.velocity_look_ahead_speed_scale = velocity_look_ahead_speed_scale
	output.look_ahead_smoothing = look_ahead_smoothing
	output.damping = damping
	output.dead_zone_width = dead_zone_width
	output.dead_zone_height = dead_zone_height
	output.tween_duration = tween_duration
	output.tween_transition = tween_transition
	output.tween_ease = tween_ease
	output.use_bounds = use_bounds
	output.bounds_clamp = bounds_clamp
	return output

func interpolate(target: CameraSettings, delta: float) -> CameraSettings:
	var output := duplicate_settings()
	var t := clampf(1.0 - exp(-maxf(delta, 0.0)), 0.0, 1.0)
	output.offset = offset.lerp(target.offset, t)
	output.follow_distance = lerpf(follow_distance, target.follow_distance, t)
	output.ortho_size = lerpf(ortho_size, target.ortho_size, t)
	output.look_ahead = lerpf(look_ahead, target.look_ahead, t)
	output.velocity_look_ahead = lerpf(velocity_look_ahead, target.velocity_look_ahead, t)
	output.damping = damping.lerp(target.damping, t)
	output.dead_zone_width = dead_zone_width.lerp(target.dead_zone_width, t)
	output.dead_zone_height = dead_zone_height.lerp(target.dead_zone_height, t)
	output.tween_duration = target.tween_duration
	output.tween_transition = target.tween_transition
	output.tween_ease = target.tween_ease
	output.use_bounds = target.use_bounds
	output.bounds_clamp = target.bounds_clamp
	return output
