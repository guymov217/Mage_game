extends Node
## Offline transport checks only. The child viewport never forwards to the
## main game or the OS. Never start a lab as part of a normal test run.
const Device := preload("res://tests/agent_play_device.gd")
const Transport := preload("res://tests/agent_play.gd")
var t


class Receiver extends Node:
	var trace := []

	func _input(event: InputEvent) -> void:
		trace.append(event)


func test_rejects_partial_command_and_invalid_input() -> void:
	var d := Device.new()
	var transport_script: Script = Transport
	t.check(transport_script.can_instantiate(), "transport compiles outside a prepared lab")
	for bad in [
		["run","spell"], ["tap","xyz"], ["click","right",2], ["tap","F13"],
		["mouse","left",true], ["mouse","left",1.5], ["delta",3201,0,1],
		["move",0,900,1], ["wait",0], ["wait",361], ["wait",INF], ["wait",NAN],
		["key","",0], ["wheel","left"], {"path":"../any"}, [null], null,
	]:
		t.check(not d.schedule([["tap","A"],bad]) and d.idle(),"reject whole malformed batch")
	var many := []
	for i in 97:
		many.append(["wait",1])
	t.check(not d.schedule(many) and not d.schedule([["wait",360],["wait",1]]), "bound totals")
	t.check(not d.schedule([]) and not d.schedule(null), "no empty or null input")
	t.check(d.schedule([["wait",360]]) and d.frames.size() == 360, "six simulated seconds")
	d.free()


func test_real_input_events_and_holds_across_steps() -> void:
	var sub := SubViewport.new()
	sub.size = Vector2i(Device.SIZE)
	add_child(sub)
	var observer := Receiver.new()
	sub.add_child(observer)
	var d := Device.new()
	sub.add_child(d)
	t.check(d.schedule([["key","SHIFT",1],["tap","F12"],["key","SHIFT",0],
		["move",0,0,4],["mouse","left",1]]), "usable key chord and pointer")
	while not d.idle():
		d.tick()
	t.check(d.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and d.cursor == Vector2.ZERO,
		"pointer and hold persist while waiting for a picture")
	t.check(observer.trace.size() == 9, "nine input events delivered to a private viewport")
	if observer.trace.size() == 9:
		var f: InputEventKey = observer.trace[1]
		t.check(f.physical_keycode == KEY_F12 and f.keycode == KEY_F12 and f.shift_pressed and f.pressed,
			"physical and logical keys have the same modifier")
	t.check(not d.is_physical_key_pressed(KEY_SHIFT), "explicit release")
	observer.trace.clear()
	d.mouse_mode = Input.MOUSE_MODE_CAPTURED
	t.check(d.schedule([["delta",-140,40,4],["move",900,500,2],["mouse","left",0]]), "resume drawing")
	while not d.idle():
		d.tick()
	var total := Vector2.ZERO
	var held := 0
	for e in observer.trace:
		if e is InputEventMouseMotion:
			total += e.relative
			if e.button_mask == MOUSE_BUTTON_MASK_LEFT:
				held += 1
	t.check(held == 6 and total.is_equal_approx(Vector2(-40,90)), "relative path with no mirroring or acceleration")
	t.check(d.cursor == Device.SIZE * 0.5 and not d.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"captured cursor stays central and releases")
	t.check(is_equal_approx(d.elapsed,16.0/60.0), "thinking time never enters input timestamps")
	sub.free()
