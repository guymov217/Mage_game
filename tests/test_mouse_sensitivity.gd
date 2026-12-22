extends "res://tests/duel_a_kit.gd"
## Exercise real events in the local camera, a predicted guest pen, the
## adjudicating duel seat, and the Rector's independent counter input.
const Mouse := preload("res://scripts/ordan/mouse_sensitivity.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Counter := preload("res://scripts/duel/rector_counter.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func _motion(v: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.relative = v
	event.position = get_viewport().get_visible_rect().size*0.5
	return event


func _click_event(code: MouseButton, down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = code
	event.pressed = down
	event.position = get_viewport().get_visible_rect().size*0.5
	return event


func test_values_are_strict_independent_and_reversible() -> void:
	for raw in [null, true, "150", {}, [], -100, 49, 88, 125.2, 201, INF, NAN]:
		t.eq(Mouse.gains({"mouse_aim_pct":raw,"mouse_draw_pct":raw}),Vector2.ONE,"invalid data stays neutral")
	t.eq(Mouse.gains({"sensitivity":2.0}),Vector2.ONE,"legacy setting has no effect")
	t.eq(Mouse.gains({"mouse_aim_pct":75.0,"mouse_draw_pct":200}),Vector2(0.75,2),"saved integer and JSON float")
	t.eq(Mouse.gains({"mouse_aim_pct":125,"mouse_draw_pct":0}),Vector2(1.25,1),"bad draw setting keeps valid aim")
	var prefs := {}
	for i in Mouse.STEPS.size():
		var n := Mouse.step(prefs,Mouse.DRAW,1)
		t.check(n in Mouse.STEPS,"every menu step supported")
		prefs[Mouse.DRAW] = n
	t.eq(prefs[Mouse.DRAW],100,"cycle returns to normal")
	t.eq(Mouse.step({"mouse_aim_pct":50},Mouse.AIM,-1),200,"previous wraps")


func test_menu_focus_live_apply_and_reload() -> void:
	var saved: Variant = Save.get_value("settings",{})
	var place: Variant = Save.get_value("hub_place","")
	Save.set_value("settings",{"arrive":"court","camera_motion":"off","color_vision":"contrast","swap_buttons":true})
	var s := AcademySession.start(self,true)
	await frames(2)
	s.open_pause("settings",Mouse.AIM)
	var ci: CasterInput = s.scene.caster
	var v := Vector2(30,-40)
	t.check(s.ui.items.has([Mouse.AIM,"Aim sensitivity",100]),"aim row")
	t.check(s.ui.items.has([Mouse.DRAW,"Draw sensitivity",100]),"draw row")
	var left := InputEventKey.new()
	left.keycode = KEY_LEFT
	left.pressed = true
	var focused := get_viewport().gui_get_focus_owner() as Button
	if t.check(focused!=null and s.ui.focused_id()==Mouse.AIM,"focus on setting"):
		t.check(focused.text.contains("100%"),"visible current percentage")
		get_viewport().push_input(left,true)
		left.pressed = false
		get_viewport().push_input(left,true)
	t.eq(ci.mouse_delta(v,false),v*0.75,"left arrow reduces live camera movement")
	t.eq(ci.mouse_delta(v,true),v,"pen remains independent")
	for i in 2:
		s.ui.pause_action.emit(Mouse.DRAW)
	t.eq(s.ui.focused_id(),Mouse.DRAW,"focus retained after repeat activation")
	t.eq(ci.mouse_delta(v,true),v*1.5,"pen setting applies in place")
	t.eq(ci.mouse_delta(v,false),v*0.75,"camera movement unchanged")
	s.close_pause()
	s.queue_free()
	await frames(3)
	var again := AcademySession.start(self,true)
	await frames(2)
	var next: CasterInput = again.scene.caster
	t.eq(next.mouse_delta(v,true),v*1.5,"drawing restored on re-entry")
	t.eq(next.mouse_delta(v,false),v*0.75,"aim restored on re-entry")
	t.check(next.swap_buttons,"draw button preference preserved")
	var prefs: Dictionary = Save.get_value("settings",{})
	t.check(prefs.camera_motion=="off" and prefs.color_vision=="contrast","unrelated preferences preserved")
	again.queue_free()
	await frames(3)
	Save.set_value("settings",saved)
	Save.set_value("hub_place",place)
	Physique.forced = ""


func test_pointer_uses_the_printed_direction() -> void:
	var saved: Variant = Save.get_value("settings",{})
	var place: Variant = Save.get_value("hub_place","")
	Save.set_value("settings",{"mouse_draw_pct":125,"mouse_aim_pct":125})
	var s := AcademySession.start(self,true)
	await frames(2)
	s.open_pause("settings",Mouse.DRAW)
	for previous in [true,false]:
		await frames(3)
		var b := get_viewport().gui_get_focus_owner() as Button
		if not t.check(b!=null and s.ui.focused_id()==Mouse.DRAW,"active pen row"):
			break
		var font := b.get_theme_font("font")
		var px := b.get_theme_font_size("font_size")
		var idx := b.text.rfind("<" if previous else ">")
		var x := font.get_string_size(b.text.left(idx+1),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x-0.20*px
		for pressed in [true,false]:
			var click := _click_event(MOUSE_BUTTON_LEFT,pressed)
			click.position=b.global_position+Vector2(x,b.size.y*0.5)
			click.global_position=click.position
			get_viewport().push_input(click,true)
		var prefs: Dictionary = Save.get_value("settings",{})
		t.eq(prefs.get(Mouse.DRAW),100 if previous else 125,"pointer on printed chevron changes in that direction once")
		t.eq(prefs.get(Mouse.AIM),125,"aim is independent")
	s.close_pause()
	s.queue_free()
	await frames(3)
	Save.set_value("settings",saved)
	Save.set_value("hub_place",place)
	Physique.forced=""


func test_local_camera_draw_and_virtual_units() -> void:
	var c := court()
	await frames(45)
	var ci := c.caster
	ci.swap_buttons = false
	ci.set_mouse_preferences({"mouse_aim_pct":50,"mouse_draw_pct":175})
	var v := Vector2(72,-30)
	var yaw := ci.cam.yaw
	var pitch := ci.cam.pitch
	var k := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	get_viewport().push_input(_motion(v),true)
	t.check(absf(wrapf(ci.cam.yaw-yaw,-PI,PI)+v.x*k*0.5)<0.00001 and absf(ci.cam.pitch-pitch+v.y*k*0.5)<0.00001,"calibrated mouse turn")
	yaw = ci.cam.yaw
	get_viewport().push_input(_click_event(MOUSE_BUTTON_LEFT,true),true)
	get_viewport().push_input(_motion(v),true)
	if t.check(ci.drawing,"mouse begins a local stroke"):
		t.eq(ci.pen,ci.stroke.crosshair+v*1.75,"raw pointer transformed exactly once")
		t.eq(ci.cam.overlay.pen,ci.pen,"live cursor follows transformed path")
		t.eq(ci.cam.yaw,yaw,"drawing locks the aim")
		var from := ci.pen
		ci.look(v)
		t.eq(ci.pen,from+v,"virtual input does not inherit physical mouse gain")
		get_viewport().push_input(_motion(v*c.get_viewport().get_visible_rect().size.y*0.08),true)
		t.check(ci.cam.overlay.pen_fit<1.0 and ci.pen.x>ci.stroke.screen_size.x,"larger movements retain full coordinates")
		ci.cancel("button")
	get_viewport().push_input(_click_event(MOUSE_BUTTON_LEFT,false),true)
	done(c)
	await frames(2)


func test_guest_preview_and_host_agree_on_one_scale() -> void:
	var m := Kit.start(self,{"mode":"net","round_s":24.0,"final_test_at_s":18.0})
	var guest := Commands.new()
	var host := Commands.new()
	await Kit.fight(self,m)
	await Kit.steps(self,45)
	var client: CasterInput = m.inputs[0]
	var authority: CasterInput = m.inputs[1]
	client.swap_buttons = false
	client.set_mouse_preferences({"mouse_aim_pct":75,"mouse_draw_pct":150})
	authority.set_mouse_preferences({"mouse_aim_pct":200,"mouse_draw_pct":50})
	var v := Vector2(84,-31)
	var initial := client.cam.yaw
	guest.input(_motion(v),client)
	t.check(host.apply(m,guest.sample(m.round_i)),"aim packet accepted")
	t.check(absf(wrapf(client.cam.yaw-initial,-PI,PI)+v.x*0.75*deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))<0.0001,"guest aims locally")
	t.check(absf(wrapf(client.cam.yaw-authority.cam.yaw,-PI,PI))<0.0001,"host uses absolute aim")
	guest.input(_click_event(MOUSE_BUTTON_LEFT,true),client)
	t.check(host.apply(m,guest.sample(m.round_i)),"begin on host")
	await Kit.steps(self,4)
	guest.input(_motion(v),client)
	var packet: Dictionary = bytes_to_var(var_to_bytes(guest.sample(m.round_i)))
	t.check(host.apply(m,packet),"serialized, bounded pen packet")
	if t.check(authority.drawing,"actual server stroke"):
		var expected := authority.stroke.crosshair+v*1.5
		t.check(authority.pen.is_equal_approx(expected),"server never reapplies local scale")
		t.check(expected.is_equal_approx(client.cam.overlay.pen),"predicted pen matches host")
		t.check(guest._ink.points[-1].is_equal_approx(expected),"guest trace and cursor agree")
	guest.clear_input(client)
	host.apply(m,guest.sample(m.round_i))
	await Kit.close(self,m)


func test_guest_seat_loads_swapped_buttons_before_joining() -> void:
	var saved: Variant = Save.get_value("settings",{})
	Save.set_value("settings",{"swap_buttons":true,"mouse_draw_pct":150,"mouse_aim_pct":75})
	var m := Kit.start(self,{"mode":"net","round_s":24.0,"final_test_at_s":18.0})
	await Kit.fight(self,m)
	await Kit.steps(self,48)
	# The joining guest takes input on a replica that was created nonhuman.
	# Apply each packet only after checking the guest-side preview.
	var replica: CasterInput = m.inputs[1]
	var guest := Commands.new()
	var host := Commands.new()
	guest.wand = replica.wand_hand()
	t.check(not replica.human and replica.swap_buttons,"replica loads local button layout")
	t.eq(replica.mouse_delta(Vector2(40,-20),true),Vector2(60,-30),"replica loads local pen gain")
	t.eq(replica.mouse_delta(Vector2(40,-20),false),Vector2(30,-15),"replica loads local aim gain")
	guest.input(_click_event(MOUSE_BUTTON_LEFT,true),replica)
	t.check(guest._pen<0,"swapped left click has no pen preview")
	t.check(host.apply(m,guest.sample(m.round_i)),"accept left click on joining seat")
	await Kit.steps(self,4)
	t.check(replica.ward_held() and not replica.drawing,"swapped left click raises the guest's Ward")
	guest.input(_click_event(MOUSE_BUTTON_LEFT,false),replica)
	host.apply(m,guest.sample(m.round_i))
	await Kit.steps(self,4)
	guest.input(_click_event(MOUSE_BUTTON_RIGHT,true),replica)
	t.check(guest._pen==guest.wand and not replica.drawing,"right button previews before delivery")
	t.check(host.apply(m,guest.sample(m.round_i)),"accept right click on joining seat")
	t.check(replica.drawing and not replica.ward_held(),"swapped right click starts a real stroke")
	guest.clear_input(replica)
	host.apply(m,guest.sample(m.round_i))
	await Kit.close(self,m)
	Save.set_value("settings",saved)


func test_ward_counter_uses_drawing_gain() -> void:
	var m := Kit.start(self)
	await Kit.fight(self,m)
	await Kit.steps(self,38)
	var ci: CasterInput = m.inputs[0]
	ci.swap_buttons = false
	ci.set_mouse_preferences({"mouse_aim_pct":50,"mouse_draw_pct":200})
	var counter := Counter.new()
	m.court.add_child(counter)
	counter.setup(m.court,m.casters)
	ci.press(1-ci.wand_hand())
	# A real Ward becomes active on the following physics ticks.
	await Kit.steps(self,3)
	if t.check(counter.begin(0),"actual Ward accepts counter drawing"):
		var v := Vector2(21,-13)
		var start: Vector2 = counter.pens[0].point
		get_viewport().push_input(_motion(v),true)
		t.eq(counter.pens[0].point,start+v*2.0,"Ward pen uses calibrated gain")
		counter.draw(0,v)
		t.eq(counter.pens[0].point,start+v*3.0,"Rector bot pen remains in normalized game units")
		counter.end(0,true)
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)
