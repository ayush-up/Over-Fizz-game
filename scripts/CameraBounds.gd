class_name CameraBounds
extends Area3D

## World-space XY clamping volume for the camera.
## Uses its child CollisionShape3D (BoxShape3D) if present; otherwise falls back to bounds_rect.
## Clamps camera center while optionally accounting for the orthographic viewport half-extents.

@export var bounds_rect: Rect2 = Rect2(-10.0, -4.0, 62.0, 22.0)
@export var respect_viewport_size: bool = true
@export var bounds_priority: int = 0

func _ready() -> void:
	add_to_group("CameraBounds")
	monitoring = false
	monitorable = false

func get_world_rect() -> Rect2:
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var box := child.shape as BoxShape3D
			var center := (child as CollisionShape3D).global_position
			var half := Vector2(box.size.x * 0.5, box.size.y * 0.5)
			return Rect2(Vector2(center.x - half.x, center.y - half.y), Vector2(box.size.x, box.size.y))
	return bounds_rect

func clamp_position(pos: Vector3, ortho_size: float, aspect: float) -> Vector3:
	var r := get_world_rect()
	var half_h := ortho_size * 0.5 if respect_viewport_size else 0.0
	var half_w := half_h * aspect if respect_viewport_size else 0.0

	var min_x := r.position.x + half_w
	var max_x := r.end.x - half_w
	var min_y := r.position.y + half_h
	var max_y := r.end.y - half_h

	var out := pos
	if min_x <= max_x:
		out.x = clampf(out.x, min_x, max_x)
	else:
		out.x = r.get_center().x

	if min_y <= max_y:
		out.y = clampf(out.y, min_y, max_y)
	else:
		out.y = r.get_center().y

	return out
