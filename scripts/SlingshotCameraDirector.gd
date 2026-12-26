class_name SlingshotCameraDirector
extends Node

## Deprecated legacy helper — CameraManager + CameraRig now handle slingshot
## look-ahead, velocity look-ahead, dead zones, bounds, and PhantomCamera3D zone transitions.
## Kept valid for Godot 4 so it produces no parse errors.

@export var phantom_camera: PhantomCamera3D
@export var bottle: SodaBottleController
@export var look_ahead_distance: float = 3.0
@export var shift_speed: float = 8.0
