extends Node
## A real paid shot must reach the examiner or student's actual Ward with
## the same school that the two pens drew. No injected collision or price.
const Kit := preload("res://tests/duel_c_kit.gd")
const Hall := preload("res://scripts/ordan/maps/great_hall.gd")
const Advice := preload("res://scripts/duel/rector_view.gd")
const Rector := preload("res://scripts/duel/bot/rector.gd")
var t


func _exam() -> DuelMatch:
	var m := DuelMatch.start(self,{"mode":"bot","foe":"bot","arena":"library","headless":true,
		"rector":true,"between_s":0.04,"seed":82,"room_looks":[null,Hall.rector_look()]})
	m.bot.set_physics_process(false)
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	t.check(await Kit.fight(self,m),"both bowed")
	await Kit.steps(self,30)
	return m


func _cast(m: DuelMatch, slot: int, school: String) -> bool:
	var ci: CasterInput = m.inputs[slot]
	var recipe := {"symbols":[Grammar.school(school).symbol],"ending":"bolt","size":0.23,"speed":1.2,
		"noise":0.0,"feint":false,"comma_s":0.55,"echo":false}
	var hand := BotHand.new(12)
	if not hand.start(ci,recipe,get_viewport().get_visible_rect().size,0.0):
		return false
	for i in 400:
		await Kit.steps(self,1)
		if hand.advance(ci)!="":
			break
	return ci.charged() and ci.caster.last_event.spec.subject==school


func _mark(m: DuelMatch, slot: int, answer: String) -> String:
	var ci: CasterInput = m.inputs[slot]
	var guard := (m.bot as Rector).counters
	BotAim.turn(ci,m.wizard(1-slot).f.torso.global_position,Vector2.ZERO,680,1.0)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,6)
	ci.caster.pool.mana = 42.0
	if not guard.begin(slot):
		return ""
	var path := StrokeSynth.new(97).draw({"symbol":Grammar.school(answer).symbol,"ending":"burst",
		"size":0.24,"speed":1.2,"noise":0.0,"events":true,"screen":get_viewport().get_visible_rect().size})
	var start := ci.now()
	var i := 1
	while i<path.size():
		await Kit.steps(self,1)
		while i<path.size() and path.times[i]<=ci.now()-start:
			guard.draw(slot,path.points[i]-path.points[i-1])
			i += 1
	return guard.end(slot)


func _exchange(m: DuelMatch, slot: int, school: String, answer: String, correct: bool) -> void:
	var guard := (m.bot as Rector).counters
	var cs: Caster = m.casters[slot]
	var defender: Caster = m.casters[1-slot]
	var fx := []
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(func(_ev: CastEvent,effects: Array): fx.append_array(effects))
	if not t.check(await _cast(m,slot,school),"recognised "+school):
		return
	if not t.check(await _mark(m,1-slot,answer)==answer,"read "+answer):
		return
	var before := defender.pool.mana
	var target := defender.wizard.f.torso.global_position
	if not t.check(cs.fire({"point":target}),"real click"):
		return
	var ev := cs.last_event
	var paid := ev.mana_before-ev.mana_after
	if not t.check(not ev.auto_fired and paid>0.0 and fx.size()==1,"one paid release"):
		return
	var body: SolidPieces.Piece
	for i in 150:
		await Kit.steps(self,1)
		if is_instance_valid(fx[0]) and fx[0].piece!=null:
			body = fx[0].piece
		if body!=null and (body.ward_hit or guard.reflected>0):
			break
	if not t.check(body!=null and body.school==school,"physical "+school):
		return
	t.eq(guard.reflected,1 if correct else 0,school+" against "+answer)
	if correct:
		t.check(body.caster==defender.wizard.f and body.vel.dot((cs.wizard.f.torso.global_position-target))>0.0,
			"original body on the way back")
		t.check(is_equal_approx(defender.pool.mana-before,paid*Tuning.f("defense.deflect_mana_refund")) and
			not guard.ledger.has(body.cast),"own receipt settled once")
	else:
		t.check(body.ward_hit and body.caster==cs.wizard.f and defender.pool.mana<=before,"ordinary block")


func test_rectors_lightning_returns_on_earth() -> void:
	var m := await _exam()
	await _exchange(m,1,"lightning","earth",true)
	await Kit.close(self,m)


func test_pupils_metal_returns_on_lightning() -> void:
	var m := await _exam()
	await _exchange(m,0,"metal","lightning",true)
	await Kit.close(self,m)


func test_lightning_does_not_take_the_fire_counter() -> void:
	var m := await _exam()
	await _exchange(m,1,"lightning","water",false)
	await Kit.close(self,m)


func _round(m: DuelMatch, loser: int) -> bool:
	var next := m.round_i+1
	m.court.rules._out(m.wizard(loser),"hands")
	if not await Kit.wait_round(self,m,next):
		return false
	m.bot.set_physics_process(false)
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	return await Kit.fight(self,m)


func test_visibly_wrong_ink_and_a_summon_never_say_ready() -> void:
	var m := await _exam()
	if not t.check(await _round(m,1),"second bow"):
		await Kit.close(self,m)
		return
	var view := Advice.attach(m) as Advice
	await Kit.steps(self,24)
	t.check(await _cast(m,1,"lightning"),"Rector holds a Lightning orb")
	t.eq(await _mark(m,0,"water"),"water","real wrong mark")
	view._process(0.1)
	var hint := view._hint()
	t.check(hint.get("source")=="lightning" and hint.get("school")=="earth" and hint.get("urgent",false)
		and view._symbol==Grammar.school("earth").symbol and not view._active,"visible orb corrects a mismatched Ward")
	if not t.check(await _round(m,0),"third bow"):
		await Kit.close(self,m)
		return
	view = Advice.attach(m) as Advice
	await Kit.steps(self,24)
	t.check(await _cast(m,1,"beasts"),"charge Beasts")
	view._process(0.1)
	hint = view._hint()
	t.check(view._saw=="beasts" and hint.line==Advice.lesson(3,false) and hint.get("school")=="beasts",
		"the first two beasts bolts call creatures")
	await Kit.close(self,m)
