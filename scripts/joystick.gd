extends Control
## Virtual left joystick for touch + mouse. `value` is in [-1,1] x/y.
var value := Vector2.ZERO
var _touch_id := -1
var _center := Vector2.ZERO
var _knob := Vector2.ZERO

func _ready() -> void:
	custom_minimum_size = Vector2(170, 170)
	mouse_filter = MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _touch_id == -1:
			_touch_id = t.index
			_update(t.position)
		elif not t.pressed and t.index == _touch_id:
			_touch_id = -1
			value = Vector2.ZERO
			queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			_update(d.position)
	elif event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT:
			if m.pressed:
				_touch_id = 99
				_update(m.position)
			elif _touch_id == 99:
				_touch_id = -1
				value = Vector2.ZERO
				queue_redraw()
	elif event is InputEventMouseMotion and _touch_id == 99:
		_update((event as InputEventMouseMotion).position)

func _update(local_pos: Vector2) -> void:
	_center = size * 0.5
	var offset := local_pos - _center
	var max_r := size.x * 0.38
	if offset.length() > max_r:
		offset = offset.normalized() * max_r
	_knob = _center + offset
	value = offset / max_r
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, size.x * 0.42, Color(1, 1, 1, 0.12))
	draw_arc(c, size.x * 0.42, 0, TAU, 40, Color(1, 1, 1, 0.5), 2.0)
	var k := _knob if _touch_id != -1 else c
	draw_circle(k, size.x * 0.18, Color(1, 1, 1, 0.45))
