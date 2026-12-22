extends Node
const Kit := preload("res://tests/duel_c_kit.gd")
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Counter := preload("res://scripts/duel/tower_guard.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
var t


func _invitation(wing: String) -> Dictionary:
	var door := HubSpot.new()
	door.set_meta("tower",wing)
	var panel := Tower.new()
	var stamp := {}
	stamp[Tower.WINGS[wing][0]]=true
	Save.set_value(Tower.RECORD,stamp)
	panel.setup(door,true)
	var options := panel.rival_options()
	panel.free()
	door.free()
	return options


func _button(button: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	get_viewport().push_input(ev,true)


func _visit(wing: String, visible := false) -> DuelMatch:
	var target: String = Tower.RIVALS[wing]
	t.check(Ink.learn(target),"already copied "+target)
	var offer := _invitation(wing)
	t.check(offer.rival_parry,"next invitation asks for a real deflection")
	offer.headless = not visible
	offer.round_s = 45.0
	offer.final_test_at_s = 34.0
	var m := Kit.start(self,offer)
	var ci: CasterInput = m.inputs[0]
	ci.human = false
	ci.frame_clock = true
	ci.cam.frame_clock = true
	t.check(await Kit.fight(self,m),"both bowed")
	await Kit.steps(self,28)
	if wing in ["mind","forces"]:
		ci.human = true
		ci.swap_buttons = wing=="mind"
		ci.capture_mouse = false
		ci.set_process_input(true)
		_button(MOUSE_BUTTON_LEFT if ci.swap_buttons else MOUSE_BUTTON_RIGHT,true)
	else:
		ci.press(1-ci.wand_hand())
	m.court.casting.pool.mana = 42.0
	await Kit.steps(self,4)
	return m


func _answer(m: DuelMatch, wrong := false) -> void:
	var guard := m.court.get_node("RivalLesson/TowerCounter") as Counter
	var ci: CasterInput = m.inputs[0]
	var teacher := m.court.get_node("RivalLesson")
	var school: String = teacher.subject
	var expected: String = guard.answer if not wrong else "water"
	var glyph: String = Grammar.school(expected).symbol
	var pen := StrokeSynth.new(97).draw({"symbol":glyph,"ending":"burst","size":0.24,
		"speed":1.2,"noise":0.0,"events":true,"screen":get_viewport().get_visible_rect().size})
	for i in 530:
		if guard.fire_at>0.0 and guard.fire_at - m.clock <= pen.duration():
			break
		await Kit.steps(self,1)
	var aimed := m.wizard(1).f.torso.global_position
	BotAim.turn(ci,aimed,Vector2.ZERO,680,1.0)
	var hand := MOUSE_BUTTON_RIGHT if ci.swap_buttons else MOUSE_BUTTON_LEFT
	if ci.human:
		_button(hand,true)
	var began: bool = not guard.pens[0].is_empty() if ci.human else guard.begin(0)
	if not t.check(guard.fire_at>0 and began,"charge seen and Ward ready against "+school):
		return
	var start := ci.now()
	var index := 1
	while index < pen.size():
		await Kit.steps(self,1)
		while index < pen.size() and pen.times[index] <= ci.now()-start:
			var delta := pen.points[index]-pen.points[index-1]
			if ci.human:
				var motion := InputEventMouseMotion.new()
				motion.relative = delta
				get_viewport().push_input(motion,true)
			else:
				guard.draw(0,delta)
			index += 1
	if ci.human:
		_button(hand,false)
	var answer: String = guard.charges[0].get("school","") if ci.human else guard.end(0)
	t.eq(answer,expected,"bare "+glyph+" before contact")
	t.check(not Ink.returned(school) and ci.caster.last_event==null and ci.caster.charge==null, "no instant return or regular charge")
	var mana := ci.caster.pool.mana
	var mark := guard.fire_at
	var shot: SolidPieces.Piece = null
	var obs := ""
	for i in 160:
		await Kit.steps(self,1)
		if is_instance_valid(guard.incoming) and guard.incoming.piece!=null:
			shot = guard.incoming.piece
			obs = str(shot.pos)+" "+str(shot.vel)+" "+str(shot.contacts)
		if guard.reflected>0 or (shot!=null and shot.ward_hit):
			break
	print("   tower ",school," -> ",answer," release ",mark," now ",m.clock," shot ",obs," refund ",ci.caster.pool.mana-mana)
	if wrong:
		t.check(shot!=null and shot.ward_hit and guard.reflected==0 and not Ink.returned(school),
			"wrong school leaves the ordinary Ward to absorb the shot")
		return
	if t.check(guard.reflected==1 and teacher.answered and is_instance_valid(shot),"paid contact "+school):
		t.check(shot.school==school and shot.caster==ci.wizard.f and shot.vel.dot(ci.cam.flat_forward())>0.0,"same body now owned by pupil")
		var ev: CastEvent = m.casters[1].last_event
		var refund := (ev.mana_before-ev.mana_after)*Tuning.f("defense.deflect_mana_refund")
		t.check(refund>0 and is_equal_approx(refund,guard.receipt)
			and is_equal_approx(ci.caster.pool.mana,mana+refund),"only half the price")
		t.check(guard.charges[0].is_empty() and guard.ledger.is_empty() and not guard.begin(0),"one answer only")
		Save.load_save()
		t.check(Ink.returned(school) and Ink.record().is_empty(),"return saved separately from tracing")


func test_every_wing_teaches_one_real_counter_under_ward() -> void:
	for wing: String in Tower.RIVALS:
		var m := await _visit(wing)
		await _answer(m)
		await Kit.close(self,m)


func test_a_wrong_mark_keeps_the_standard_shield_and_does_not_give_credit() -> void:
	var m := await _visit("elements",true)
	var guard := m.court.get_node("RivalLesson/TowerCounter") as Counter
	t.check(guard.guide!=null and guard.guide.shape.size()>=3,"visible guide")
	await _answer(m,true)
	await Kit.close(self,m)


func test_study_round_precedes_the_counter_invitation() -> void:
	var o := _invitation("mind")
	t.check(not o.rival_parry,"no returning yet")
	o.rival_parry = true
	var m := Kit.start(self,o)
	t.check(not m.court.solid.has_meta("exam_counter"),"a flag cannot bypass the real copy")
	await Kit.close(self,m)
