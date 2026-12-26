class_name PressureSystem
extends Node

signal pressure_changed(current: float, maximum: float)

@export_group("Pressure Settings")
@export var starting_pressure: float = 100.0
@export var max_pressure: float = 100.0
@export var pressure_consumption_rate: float = 28.0
@export var side_thrust_consumption_multiplier: float = 0.5
@export var pressure_refill_rate: float = 22.0
@export var min_pressure_to_activate: float = 8.0

var current_pressure: float = 100.0
var _is_exhausted: bool = false

func _ready() -> void:
	current_pressure = clampf(starting_pressure, 0.0, max_pressure)
	pressure_changed.emit(current_pressure, max_pressure)

func can_thrust() -> bool:
	if _is_exhausted:
		return current_pressure >= min_pressure_to_activate
	return current_pressure > 0.0

func consume(amount_multiplier: float, delta: float) -> bool:
	if not can_thrust():
		_is_exhausted = true
		return false

	_is_exhausted = false
	current_pressure = maxf(0.0, current_pressure - pressure_consumption_rate * amount_multiplier * delta)
	if current_pressure <= 0.0:
		_is_exhausted = true
	pressure_changed.emit(current_pressure, max_pressure)
	return true

func refill(delta: float) -> void:
	if current_pressure < max_pressure:
		current_pressure = minf(max_pressure, current_pressure + pressure_refill_rate * delta)
		if current_pressure >= min_pressure_to_activate:
			_is_exhausted = false
		pressure_changed.emit(current_pressure, max_pressure)

func reset() -> void:
	current_pressure = clampf(starting_pressure, 0.0, max_pressure)
	_is_exhausted = false
	pressure_changed.emit(current_pressure, max_pressure)
