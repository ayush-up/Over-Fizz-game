class_name MobileControls
extends CanvasLayer

@export var bottle: Node
@export var pressure_system: Node
@export var level_manager: Node

@export_group("UI Nodes")
@export var touch_area: Control
@export var main_thrust_btn: Button
@export var left_thrust_btn: Button
@export var right_thrust_btn: Button
@export var reset_btn: Button
@export var pressure_bar: ProgressBar
@export var status_label: Label

func _ready() -> void:
	_style_ui()

	if touch_area:
		touch_area.gui_input.connect(_on_touch_area_input)

	if main_thrust_btn:
		main_thrust_btn.button_down.connect(func(): if bottle: bottle.main_thrust_held = true)
		main_thrust_btn.button_up.connect(func(): if bottle: bottle.main_thrust_held = false)
		main_thrust_btn.focus_mode = Control.FOCUS_NONE

	if left_thrust_btn:
		left_thrust_btn.button_down.connect(func(): if bottle: bottle.left_side_thrust_held = true)
		left_thrust_btn.button_up.connect(func(): if bottle: bottle.left_side_thrust_held = false)
		left_thrust_btn.focus_mode = Control.FOCUS_NONE

	if right_thrust_btn:
		right_thrust_btn.button_down.connect(func(): if bottle: bottle.right_side_thrust_held = true)
		right_thrust_btn.button_up.connect(func(): if bottle: bottle.right_side_thrust_held = false)
		right_thrust_btn.focus_mode = Control.FOCUS_NONE

	if reset_btn and level_manager and level_manager.has_method("respawn_bottle"):
		reset_btn.pressed.connect(level_manager.respawn_bottle)
		reset_btn.focus_mode = Control.FOCUS_NONE

	if pressure_system and pressure_system.has_signal("pressure_changed"):
		pressure_system.pressure_changed.connect(_on_pressure_changed)
		_on_pressure_changed(pressure_system.current_pressure, pressure_system.max_pressure)

func _style_ui() -> void:
	var make_btn_style := func(bg: Color, border: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(2)
		s.set_corner_radius_all(18)
		return s

	var side_normal: StyleBoxFlat = make_btn_style.call(Color(0.14, 0.24, 0.30, 0.72), Color(0.95, 0.85, 0.65, 0.65))
	var side_pressed: StyleBoxFlat = make_btn_style.call(Color(0.24, 0.45, 0.52, 0.92), Color(1.0, 0.92, 0.72, 1.0))
	for btn in [left_thrust_btn, right_thrust_btn]:
		if btn:
			btn.add_theme_stylebox_override("normal", side_normal)
			btn.add_theme_stylebox_override("hover", side_normal)
			btn.add_theme_stylebox_override("pressed", side_pressed)

	if main_thrust_btn:
		var t_normal: StyleBoxFlat = make_btn_style.call(Color(0.84, 0.32, 0.20, 0.82), Color(1.0, 0.88, 0.65, 0.85))
		var t_pressed: StyleBoxFlat = make_btn_style.call(Color(0.98, 0.48, 0.22, 0.95), Color(1.0, 0.96, 0.8, 1.0))
		main_thrust_btn.add_theme_stylebox_override("normal", t_normal)
		main_thrust_btn.add_theme_stylebox_override("hover", t_normal)
		main_thrust_btn.add_theme_stylebox_override("pressed", t_pressed)

	if reset_btn:
		var r_normal: StyleBoxFlat = make_btn_style.call(Color(0.18, 0.16, 0.20, 0.68), Color(0.95, 0.88, 0.75, 0.5))
		reset_btn.add_theme_stylebox_override("normal", r_normal)
		reset_btn.add_theme_stylebox_override("hover", r_normal)

	if pressure_bar:
		var bar_bg := StyleBoxFlat.new()
		bar_bg.bg_color = Color(0.12, 0.16, 0.20, 0.75)
		bar_bg.set_corner_radius_all(10)
		bar_bg.border_color = Color(0.95, 0.88, 0.72, 0.6)
		bar_bg.set_border_width_all(2)
		var bar_fill := StyleBoxFlat.new()
		bar_fill.bg_color = Color(0.98, 0.68, 0.22, 0.95)
		bar_fill.set_corner_radius_all(8)
		pressure_bar.add_theme_stylebox_override("background", bar_bg)
		pressure_bar.add_theme_stylebox_override("fill", bar_fill)

func _on_touch_area_input(event: InputEvent) -> void:
	if bottle and bottle.has_method("handle_slingshot_input"):
		bottle.handle_slingshot_input(event)

func _on_pressure_changed(current: float, maximum: float) -> void:
	if pressure_bar:
		pressure_bar.max_value = maximum
		pressure_bar.value = current

func set_status(text: String) -> void:
	if status_label:
		status_label.text = text
