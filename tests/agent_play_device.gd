extends Node
## This script is an autoload ONLY in the disposable, offline QA project.
## Emulates a keyboard and pointer, not a wand, a character or any spell.
const SIZE := Vector2(1600,900)
const LIMIT := 360
const MAX_ACTIONS := 96
const BUTTONS := {"left":MOUSE_BUTTON_LEFT, "right":MOUSE_BUTTON_RIGHT, "middle":MOUSE_BUTTON_MIDDLE}
const KEYS := {"ENTER":KEY_ENTER,"ESC":KEY_ESCAPE,"SPACE":KEY_SPACE,"SHIFT":KEY_SHIFT,"TAB":KEY_TAB,
	"UP":KEY_UP,"DOWN":KEY_DOWN,"LEFT":KEY_LEFT,"RIGHT":KEY_RIGHT,"BACKSPACE":KEY_BACKSPACE,
	"HOME":KEY_HOME,"END":KEY_END,"PAGEUP":KEY_PAGEUP,"PAGEDOWN":KEY_PAGEDOWN}
var mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE:
	set(value):
		mouse_mode = value
		if mouse_mode == Input.MOUSE_MODE_CAPTURED:
			cursor = SIZE * 0.5
var cursor := SIZE * 0.5
var elapsed := 0.0
var keys := {}
var buttons := {}
var frames: Array = []
var _offset := 0
var _origin := Vector2.ZERO


static func _number(v: Variant, lo: int, hi: int) -> bool:
	return (v is float or v is int) and is_finite(v) and v >= lo and v <= hi and v == floorf(v)


static func _code(k: String) -> int:
	if KEYS.has(k):
		return int(KEYS[k])
	if k.length() == 1 and k in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
		return k.unicode_at(0)
	if k in ["F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12"]:
		return KEY_F1 + k.substr(1).to_int() - 1
	return KEY_NONE


# Validate the ENTIRE command before delivering its first event. Text and
# URLs are deliberately absent. No callable, node or resource names in data.
static func duration(action: Variant) -> int:
	if not action is Array or action.size() < 2 or not action[0] is String:
		return 0
	match action[0]:
		"wait":
			if action.size() == 2 and _number(action[1],1,LIMIT):
				return int(action[1])
		"delta","move":
			if action.size() != 4 or not _number(action[3],1,LIMIT):
				return 0
			var absolute: bool = action[0] == "move"
			if _number(action[1],0 if absolute else -3200,1599 if absolute else 3200) \
					and _number(action[2],0 if absolute else -1800,899 if absolute else 1800):
				return int(action[3])
		"mouse","key","tap","click":
			if not action[1] is String:
				return 0
			if action[0] in ["mouse","click"]:
				if not BUTTONS.has(action[1]):
					return 0
			elif _code(action[1]) == KEY_NONE:
				return 0
			if action[0] in ["tap","click"]:
				return 2 if action.size() == 2 else 0
			if action.size() == 3 and _number(action[2],0,1):
				return 1
		"wheel":
			if action.size() == 2 and action[1] is String and action[1] in ["up","down"]:
				return 2
	return 0


func schedule(items: Variant) -> bool:
	if not items is Array or items.is_empty() or items.size() > MAX_ACTIONS:
		return false
	var total := 0
	for request in items:
		var span := duration(request)
		if span < 1 or total + span > LIMIT:
			return false
		total += span
	var next := []
	for request: Array in items:
		var span := duration(request)
		for i in span:
			next.append([request, i, span])
	frames = next
	_offset = 0
	return true


func idle() -> bool:
	return _offset >= frames.size()


func is_mouse_button_pressed(which: int) -> bool:
	return buttons.has(which)


func is_physical_key_pressed(which: int) -> bool:
	return keys.has(which)


func get_joy_axis(_index: int, _axis: int) -> float:
	return 0.0


func _mask() -> int:
	var mask := 0
	for b in buttons:
		mask |= 1 << (int(b) - 1)
	return mask


func _key(code: int, down: bool) -> void:
	if keys.has(code) == down:
		return
	if down:
		keys[code] = true
	else:
		keys.erase(code)
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.shift_pressed = keys.has(KEY_SHIFT)
	if code == KEY_SPACE or (code >= KEY_0 and code <= KEY_9) or (code >= KEY_A and code <= KEY_Z):
		e.unicode = code + 32 if code >= KEY_A and not e.shift_pressed else code
	get_viewport().push_input(e, true)


func _button(code: int, down: bool) -> void:
	if buttons.has(code) == down:
		return
	if down:
		buttons[code] = true
	else:
		buttons.erase(code)
	var e := InputEventMouseButton.new()
	e.button_index = code
	e.position = cursor
	e.global_position = cursor
	e.pressed = down
	e.button_mask = _mask()
	e.shift_pressed = keys.has(KEY_SHIFT)
	get_viewport().push_input(e, true)


func _move(d: Vector2) -> void:
	if mouse_mode != Input.MOUSE_MODE_CAPTURED:
		cursor = (cursor + d).clamp(Vector2.ZERO, SIZE - Vector2.ONE)
	var e := InputEventMouseMotion.new()
	e.position = cursor
	e.global_position = cursor
	e.relative = d
	e.screen_relative = d
	e.velocity = d * 60.0
	e.screen_velocity = e.velocity
	e.button_mask = _mask()
	e.shift_pressed = keys.has(KEY_SHIFT)
	get_viewport().push_input(e, true)


func tick() -> void:
	elapsed += 1.0 / 60.0
	if idle():
		return
	var piece: Array = frames[_offset]
	_offset += 1
	var op: Array = piece[0]
	var i: int = piece[1]
	var n: int = piece[2]
	match op[0]:
		"key": _key(_code(op[1]), int(op[2]) == 1)
		"tap": _key(_code(op[1]), i == 0)
		"mouse": _button(BUTTONS[op[1]], int(op[2]) == 1)
		"click": _button(BUTTONS[op[1]], i == 0)
		"wheel": _button(MOUSE_BUTTON_WHEEL_UP if op[1] == "up" else MOUSE_BUTTON_WHEEL_DOWN, i == 0)
		"move":
			if i == 0:
				_origin = cursor
			_move((Vector2(op[1], op[2]) - _origin) / float(n))
		"delta":
			_move(Vector2(op[1], op[2]) / float(n))
	if idle():
		frames.clear()
		_offset = 0
