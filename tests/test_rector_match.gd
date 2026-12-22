extends Node
## Exercise the real round barrier, the offline-only gate, a reflected
## flight, the third teacher and teardown into a normal library match.
const Kit := preload("res://tests/duel_c_kit.gd")
const Hall := preload("res://scripts/ordan/maps/great_hall.gd")
const Rector := preload("res://scripts/duel/bot/rector.gd")
const Hints := preload("res://scripts/duel/rector_view.gd")
const Flock := preload("res://scripts/duel/rector_summons.gd")
var t


func _options() -> Dictionary:
	return {"mode":"bot","foe":"bot","arena":"library","headless":true,
		"rector":true,"rector_tier":"hard","seed":82,"between_s":0.04,
		"room_looks":[null,Hall.rector_look()],"full_replay":true}


func test_only_the_solo_exam_can_open_the_hall() -> void:
	t.check(DuelMatch._exam(_options()),"the exact course request")
	for field: String in ["party","teams","cup","ranked","coop","open_arena","school_lab",
			"training","replica","dedicated","doubles","evaluate_maps","playback","ghost"]:
		var opts := _options()
		opts[field] = true
		t.check(not DuelMatch._exam(opts),"excluded "+field)
	for extra: Dictionary in [{"mode":"net"},{"foe":"dummy"},{"arena":"courtyard"},{"players":4},
			{"local_slot":1},{"rector":false}]:
		var opts := _options()
		opts.merge(extra,true)
		t.check(not DuelMatch._exam(opts),"excluded "+str(extra))
	var request := _options()
	request.merge({"round_s":4.0,"rounds_to_win":1,"max_rounds":1,"rector_tier":"unknown"},true)
	var m := DuelMatch.start(self,request)
	t.check(m.rector and m.court is Hall and m.bot is Rector,"actual hall and bot")
	t.check(m.foe_name()=="Academy Rector" and m.opts.rector_tier=="trials","title and tier fallback")
	t.check(m.rounds_to_win()==2 and m.max_rounds()==3 and m.round_s()==90.0,"PvP exam terms")
	t.check(m.replay==null and m.archive==null and not m.opts.full_replay and request.full_replay,"no exam replay")
	t.check(m.court.solid.has_meta(&"exam_counter") and not m.court.has_node("OpenCreatures"),"only Ward lesson installed")
	t.check(m.court.spawns[0].position.distance_to(m.court.spawns[1].position)>=11.99,"full twelve metre lane")
	var screen := Hints.attach(m) as Hints
	if t.check(screen!=null,"exam-specific HUD"):
		t.check(screen._hint().line==Hints.lesson(1,m.court.caster.swap_buttons),"correct Ward button")
	m.forfeit(0)
	t.check(m.decided and m.winner==1 and m.phase=="match_over" and not m.show_review(Callable()),"exit is a loss")
	await Kit.close(self,m)


func _next(m: DuelMatch, losing: int) -> bool:
	var old := m.round_i
	var previous: WeakRef = weakref(m.court)
	m.court.rules._out(m.wizard(losing),"hands")
	if not await Kit.wait_round(self,m,old+1,420):
		return false
	t.check(previous.get_ref()==null and m.court is Hall and m.bot is Rector,"distinct rebuilt bodies and hall")
	t.check(m.court.solid.has_meta(&"exam_counter") and m.replay==null,"per-round inputs and no ghost")
	return true


func _plain_lesson(screen: Hints, reason: String) -> void:
	screen._process(0.1)
	var lesson := Hints.lesson(2,screen.duel.court.caster.swap_buttons)
	t.check(screen._hint()=={"line":lesson} and screen.visible and screen._line.text==lesson,reason)
	t.check(screen._heading.text==Loc.t("Academy Rector") and screen._shape.is_empty()
		and screen._symbol=="",reason+" has no recommended glyph")


func test_round_two_hints_require_a_sighting() -> void:
	var m := DuelMatch.start(self,_options())
	if not t.check(await Kit.fight(self,m),"start the exam"):
		await Kit.close(self,m)
		return
	if not t.check(await _next(m,1),"reach the second bow"):
		await Kit.close(self,m)
		return
	var screen := Hints.attach(m) as Hints
	var bot := m.bot as Rector
	# Take the Rector's pen for this demonstration. The clock, camera,
	# trace, reader and HUD all belong to the actual second round.
	bot.set_physics_process(false)
	screen.set_process(false)
	m.court.caster.swap_buttons = false
	_plain_lesson(screen,"before bowing")
	m.court.caster.swap_buttons = true
	if not t.check(await Kit.fight(self,m),"both bow"):
		await Kit.close(self,m)
		return
	_plain_lesson(screen,"swapped buttons before any stroke")
	var ci := bot.input
	ci.press(ci.wand_hand())
	if not t.check(ci.drawing and is_instance_valid(ci.trace),"Rector starts a real stroke"):
		await Kit.close(self,m)
		return
	var path := GlyphShapes.build("wave")
	for i in range(1,path.size()):
		ci.look((path[i]-path[i-1])*0.24*ci.stroke.screen_height())
	var interval := ceili(0.1*Engine.physics_ticks_per_second)
	ci.trace.hide()
	await Kit.steps(self,interval)
	_plain_lesson(screen,"hidden Water")
	ci.trace.show()
	await Kit.steps(self,interval)
	screen._process(0.1)
	var answer := str(Grammar.school("water").counter)
	var info := screen._hint()
	t.check(info.get("source")=="water" and info.get("school")==answer,"answer follows the visible wave")
	t.check(screen._symbol==Grammar.school(answer).symbol and not screen._shape.is_empty(),"actual counter curve")
	ci.cancel()
	ci.unpress(ci.wand_hand())
	await Kit.steps(self,interval)
	t.eq(screen._hint().get("school"),answer,"brief memory of a vanished stroke")
	await Kit.steps(self,Engine.physics_ticks_per_second)
	t.check(m.clock<5.2,"sighting expired during the opening lesson")
	_plain_lesson(screen,"after the last sighting expires")
	await Kit.close(self,m)


func _visible_counter(m: DuelMatch) -> void:
	var bot := m.bot as Rector
	# Make the decision certain, not faster. No injected prediction,
	# synthetic opponent event or recognizer answer reaches the Rector.
	bot.brain.rank.counter_chance = 1.0
	bot.brain.rank.noise = 0.0
	bot._first = false
	bot._next_attack = INF
	bot._next_walk = INF
	bot.input.move_axis = Vector2.ZERO
	var ci: CasterInput = m.inputs[0]
	ci.frame_clock = true
	var path := GlyphShapes.build("M")
	var n := 1
	ci.press(ci.wand_hand())
	for i in 100:
		await get_tree().physics_frame
		if not ci.drawing:
			break
		var end := mini(path.size(),ceili(path.size()*(i+1)*0.01))
		while n<end:
			ci.look((path[n]-path[n-1])*0.23*ci.stroke.screen_height())
			n += 1
	for i in 200:
		if not bot.counters.charges[1].is_empty():
			break
		await get_tree().physics_frame
	var commits := bot.history.filter(func(e: Dictionary) -> bool: return e.what=="counter")
	if t.check(commits.size()==1,"one visible glyph, one answer"):
		t.check(commits[0].t-commits[0].seen_at>=float(bot.brain.rank.reaction_s)-0.00001,"no premature read")
	t.eq(bot.counters.charges[1].get("school",""),"water","drawn Water on the Rector's actual Ward")
	if ci.drawing:
		ci.cancel("button")
	ci.unpress(ci.wand_hand())
	if bot.counters.charges[1].is_empty():
		return
	var aim := bot.cam.flat_forward()
	var body := m.wizard(1).f
	var shot := m.court.solid.spawn({"school":"fire","form":"bolt","caster":m.wizard(0).f,"energy":true,
		"cls":"plasma","pos":body.torso.global_position+aim*2.7,"vel":-aim*13.0,"g":0.0})
	for i in 48:
		await get_tree().physics_frame
		if bot.counters.reflected>0:
			break
	t.check(bot.counters.reflected==1 and shot.caster==body and shot.vel.dot(aim)>0.0,"reflection at contact")


func test_real_three_round_exam_and_summons() -> void:
	var m := DuelMatch.start(self,_options())
	var results := []
	m.match_ended.connect(func(w: int,s: Array): results.append([w,s]))
	if not t.check(await Kit.fight(self,m),"first bow"):
		await Kit.close(self,m)
		return
	if not t.check(await _next(m,1),"student wins first"):
		await Kit.close(self,m)
		return
	t.check(m.score==[1,0] and (m.bot as Rector).theme=="counters","counter round")
	t.check(not m.court.has_node("OpenCreatures"),"no early visitors")
	await Kit.fight(self,m)
	await _visible_counter(m)
	if not t.check(await _next(m,0),"Rector equalizes"):
		await Kit.close(self,m)
		return
	t.check(m.score==[1,1] and (m.bot as Rector).theme=="everything","deciding round")
	var flock := m.court.get_node_or_null("OpenCreatures") as Flock
	if not t.check(flock!=null and flock.active.is_empty(),"fresh third-round reserves"):
		await Kit.close(self,m)
		return
	var cs: Caster = m.casters[1]
	t.check("claws" in cs.symbols and "claws" in m.casters[0].symbols and "water" in cs.ctx.mastered,"shared unlocked grammar")
	m.bot.brain.rank.noise = 0.0
	await Kit.fight(self,m)
	for i in 7*Engine.physics_ticks_per_second:
		if not flock.active.is_empty():
			break
		await get_tree().physics_frame
	t.check(not cs.events.is_empty() and cs.events[0].stroke!=null and cs.events[0].spec.subject=="beasts","bot drew Beasts")
	if t.check(flock.active.size()==3,"one real Bolt summons three moths"):
		var actor: Creature = flock.active[0]
		t.check(actor.memory.summoner==1 and actor.memory.target_slot==0,"enemy strokes only")
		actor.telegraph = 0.35
		t.check(Hints.moth_warning(m.court),"urgent warning wins")
		var spells := m.court.get_node("DuelSpells") as DuelSpells
		t.check(actor in spells.foes_of(m.wizard(0)) and actor not in spells.foes_of(m.wizard(1)),"no auto-targeting allies")
	m.court.rules._out(m.wizard(1),"hands")
	t.check(await Kit.wait_phase(self,m,"match_over",180),"normal slow motion and finish")
	t.check(m.winner==0 and m.score==[2,1] and results==[[0,[2,1]]],"one decisive result")
	t.check(flock.active.is_empty(),"summons leave at the verdict")
	await Kit.close(self,m)


func test_return_to_library_has_no_exam_rule() -> void:
	var m := DuelMatch.start(self,_options())
	var old: WeakRef = weakref(m.bot)
	m._next_round()
	t.check(m._building and m.court==null,"between rounds")
	m.forfeit(0)
	await Kit.steps(self,4)
	t.check(m.decided and m.winner==1 and m.court==null,"exit closes a suspended rebuild")
	await Kit.close(self,m)
	var ordinary := DuelMatch.start(self,{"mode":"bot","foe":"bot","arena":"library","headless":true,"seed":82})
	t.check(old.get_ref()==null,"old controller freed")
	t.check(not ordinary.rector and not ordinary.court is Hall and not ordinary.bot is Rector,"ordinary library")
	t.check(not ordinary.court.solid.has_meta(&"exam_counter") and not ordinary.court.has_node("OpenCreatures"),"no migrated exam hooks")
	t.check(ordinary.replay!=null and ordinary.casters[1].symbols==Caster.mvp_symbols(),"ordinary replay and grammar")
	t.check(Hints.attach(ordinary)==null and ordinary.foe_name()!="Academy Rector","normal HUD")
	await Kit.close(self,ordinary)
