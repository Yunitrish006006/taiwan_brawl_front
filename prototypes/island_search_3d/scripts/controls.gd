extends Control
signal action_requested
var move_vector := Vector2.ZERO
var orbit_delta := 0.0
var pitch_delta := 0.0
var stick_id := -1
var look_id := -1
var stick_origin := Vector2.ZERO
var stick_position := Vector2.ZERO
var mouse_look := false
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func reset() -> void:
	orbit_delta = 0.0
	pitch_delta = 0.0
	stick_id = -1
	look_id = -1
	move_vector = Vector2.ZERO
	mouse_look = false
	queue_redraw()
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED: reset()
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < size.x * 0.32 and event.position.y > size.y * 0.40 and stick_id == -1:
				stick_id = event.index
				stick_origin = event.position
				stick_position = stick_origin
			elif event.position.x > size.x * 0.35 and event.position.y < size.y - 160 and look_id == -1:
				look_id = event.index
		else:
			if event.index == stick_id:
				stick_id = -1
				move_vector = Vector2.ZERO
			if event.index == look_id: look_id = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == stick_id:
			move_vector = ((event.position - stick_origin) / 65.0).limit_length()
			stick_position = stick_origin + move_vector * 65.0
			queue_redraw()
		elif event.index == look_id:
			orbit_delta -= event.relative.x * 0.006
			pitch_delta -= event.relative.y * 0.006
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		mouse_look = event.pressed
	elif event is InputEventMouseMotion and mouse_look:
		orbit_delta -= event.relative.x * 0.006
		pitch_delta -= event.relative.y * 0.006
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		action_requested.emit()
func _draw() -> void:
	draw_circle(size / 2, 3, Color.WHITE)
	var origin := stick_origin if stick_id >= 0 else Vector2(145, size.y - 135)
	var knob := stick_position if stick_id >= 0 else origin
	draw_circle(origin, 72, Color(0.08, 0.19, 0.22, 0.42))
	draw_arc(origin, 72, 0, TAU, 64, Color(0.83, 0.88, 0.73, 0.7), 2)
	draw_circle(knob, 30, Color(0.89, 0.78, 0.47, 0.9))
