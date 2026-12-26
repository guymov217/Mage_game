extends "res://tests/pair_duel_kit.gd"
## Offline sandbox only. -- --probe offhand_book play [mine] or omit play for capture.
## The sample loadout is temporary. No automatic page learning or save writes.
const Glance := preload("res://scripts/ordan/book/combat_glance.gd")
const LESSON := [
	{"name":"Steam Cloud","a":"M","b":"wave","school_a":"fire","school_b":"water","form":"bolt"},
	{"name":"Magma Rock","a":"square","b":"M","school_a":"earth","school_b":"fire","form":"wall"},
	{"name":"Ice Star","a":"triangle","b":"wave","school_a":"ice","school_b":"water","form":"beam"}
]
var m: DuelMatch
var panel: Glance
var replay := true
var recording := false
var reel_frame := 0
var failed := false
var moving := false
var chase := false
var turns := 0
var travel := 0.0
var previous := Vector3.ZERO
var rival_shots := 0
var guarded_shots := 0
var paid := 0


func _ready() -> void:
	t = self
	replay = not OS.get_cmdline_user_args().has("play")
	_run.call_deferred()


func check(ok:bool, why:String) -> bool:
	print("GLANCE ", "ok " if ok else "BAD ", why)
	failed = failed or not ok
	return ok


func frames(n: int) -> void:
	await Kit.steps(self,n)


func _in_hand(idx: int) -> bool:
	return panel.page == idx and panel.volume.is_visible_in_tree() and not panel.visible and panel.get_child_count() == 0


func _process(_dt: float) -> void:
	reel_frame += 1


func _physics_process(_dt: float) -> void:
	if not recording or not is_instance_valid(m) or m.phase != "fight":
		return
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	var wave := sin((m.clock-1.0)*1.76)
	m.inputs[1].move_axis = Vector2(0.48*cos(m.clock*1.53),0)
	m.inputs[0].move_axis = Vector2(0.77*wave if moving else 0.0,0)
	if not m.inputs[1].drawing:
		aim_at(m,me.torso.global_position,1)
	if chase and not m.inputs[0].drawing:
		aim_at(m,foe.torso.global_position+UP*0.1)
	if panel.showing:
		travel += (me.torso.global_position-previous).slide(UP).length()
	previous = me.torso.global_position


func _key(down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_F
	e.keycode=KEY_F
	e.pressed=down
	Input.parse_input_event(e)
	await frames(6)


func _wheel() -> void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_WHEEL_DOWN
		e.pressed=down
		Input.parse_input_event(e)
		await frames(4)
	turns+=1


func _run() -> void:
	var setup := {"headless":false,"arena":"bell_market","clear_lane":true,"round_s":180.0,
			"final_test_at_s":155.0,"probe":true,"max_rounds":1,"rounds_to_win":1,"seed":17,"book":wide(),"foe":"still" if replay else "bot","bot_tier":2}
	if replay:
		get_viewport().disable_3d=true
		m=await duel(setup)
	else:
		setup.merge({"mode":"bot","players":2,"party":false,"school_lab":false},true)
		m=Kit.start(self,setup)
		m.match_ended.connect(func(_winner:int,_score:Array):get_tree().quit())
		await Kit.fight(self,m)
	if not is_instance_valid(m):
		get_tree().quit(1)
		return
	var layer:=CanvasLayer.new()
	layer.layer=65
	m.court.add_child(layer)
	panel=Glance.new()
	layer.add_child(panel)
	var deck := LESSON.duplicate(true)
	for card: Dictionary in deck:
		card.name = SpellNames.render(Grammar.name_parts(card.school_a,card.school_b,card.form,false))
		print("SAMPLE ",card.name)
	panel.bind(m, [] if OS.get_cmdline_user_args().has("mine") else deck)
	if not replay:
		if OS.get_cmdline_user_args().has("verify"):
			await _verify()
		return
	for i in 2:
		m.wizard(i).f.teleport(Vector3((i-0.5)*8.0,0,0.6*i),true)
	await frames(62)
	get_viewport().disable_3d=false
	m.casters[1].cast.connect(func(ev:CastEvent):
		rival_shots+=1
		if m.court.caster.ward_held() and not panel.volume.visible and not panel.visible:
			guarded_shots+=1
		print("RIVAL ",reel_frame," ",ev.spec.subject," ",ev.spec.form))
	m.casters[0].cast.connect(func(ev:CastEvent):
		if ev.mana_before>ev.mana_after:
			paid+=1
		print("PLAYER ",reel_frame," ",ev.spec.subject," ",ev.spec.payload," ",ev.spec.form))
	previous=m.wizard(0).f.torso.global_position
	recording=true
	chase=true
	moving=true
	await frames(18)
	print("CHAPTER ",reel_frame," Glance while moving")
	await _key(true)
	check(panel.showing and _in_hand(0),"only the book in the hand")
	await frames(162)
	await _key(false)
	check(panel.pinned and not panel.showing and _in_hand(0),"chosen page stays open")
	await frames(60)
	await _use(0)
	await frames(65)
	print("CHAPTER ",reel_frame," Change spell under fire")
	_enemy()
	await _key(true)
	await _wheel()
	check(panel.showing and _in_hand(1),"wheel while moving")
	await frames(108)
	var ci:=m.court.caster
	var free:=L if ci.wand_hand()==R else R
	ci.press(free)
	check(not panel.volume.visible and not panel.visible,"immediate hand-off to Ward")
	await frames(6)
	check(ci.ward_held() and panel.pinned and not panel.showing,"Ward takes priority over the open page")
	await _key(false)
	await frames(112)
	ci.unpress(free)
	await frames(52)
	check(not ci.ward_held() and panel.pinned and _in_hand(1),"same page returns to the hand")
	await _use(1)
	await frames(90)
	print("CHAPTER ",reel_frame," Draw straight from the page")
	await _key(true)
	await _wheel()
	await frames(168)
	check(panel.showing and _in_hand(2),"the Ray page is in the hand")
	await _use(2)
	await _key(false)
	await frames(135)
	print("END ",reel_frame," distance ",travel," casts ",paid," incoming ",rival_shots)
	check(travel>0.6 and paid==3 and turns==2 and guarded_shots>0,"moving caster, Ward raised as rival fires and three spells")
	recording=false
	await Kit.close(self,m)
	get_tree().quit(1 if failed else 0)


func _verify() -> void:
	await frames(18)
	var ci := m.court.caster
	check(m.phase=="fight" and ci.human and ci.is_processing_input(),"interactive duel")
	await key_ev(KEY_W,true)
	await _key(true)
	await frames(25)
	check(panel.showing and _in_hand(0) and ci.keys.w,"live forward input and book")
	await _wheel()
	await _key(false)
	await key_ev(KEY_W,false)
	check(panel.pinned and _in_hand(1),"page kept in hand from live controls")
	await key_ev(KEY_ESCAPE,true)
	await key_ev(KEY_ESCAPE,false)
	check(not panel.pinned and not panel.volume.visible and not panel.visible and not get_tree().paused,"cancel leaves combat live")
	await Kit.close(self,m)
	get_tree().quit(1 if failed else 0)


func _enemy() -> void:
	await rival_casts(m,["wave","M"])


func _use(idx:int) -> void:
	var r: Dictionary=LESSON[idx]
	var ci:=m.court.caster
	var prior := paid
	var title := String(panel.cards[idx].name)
	var st:=pair_stroke(m,[r.a,r.b],r.form,0.19)
	print("DRAW ",reel_frame," ",title)
	await draw(m.court,st,ci.wand_hand())
	check(ci.charged() and panel.pinned and not panel.showing and _in_hand(idx),"ink ready "+title)
	if not ci.charged():
		return
	chase=false
	var foe:=m.wizard(1).f
	await frames(14)
	var at:=foe.torso.global_position + UP*0.16
	if r.form=="wall":
		at=m.wizard(0).f.torso.global_position.lerp(at,0.47).slide(UP)
	aim_at(m,at)
	ci.press(ci.wand_hand())
	await frames(5)
	chase=true
	if r.form=="beam":
		await frames(105)
	ci.unpress(ci.wand_hand())
	await frames(5)
	check(not panel.pinned and not panel.volume.visible and not panel.visible and paid>prior,"cast stowed the book "+title)


func draw(c: Courtyard, st: Stroke, h := R) -> void:
	var ci := c.caster
	var chosen := panel.page
	ci.press(h)
	check(ci.drawing and panel.pinned and _in_hand(chosen),"drawing from the open book")
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while fr / 120.0 < end_t or i < st.size():
		fr += 1
		while i < st.size() and st.times[i] <= fr / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(h)
	await get_tree().physics_frame
