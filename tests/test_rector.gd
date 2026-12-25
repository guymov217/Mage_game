extends Node
## The real PvP fight, pen, recognizer and Ward. The clock and collision
## helpers are the ones the ordinary duel suites use.
const Kit := preload("res://tests/duel_c_kit.gd")
const Rector := preload("res://scripts/duel/bot/rector.gd")
const Plan := Rector.Plan
const Reader := Rector.Reader
var t


func test_counter_reach_by_tier() -> void:
	var cfg: Dictionary = Plan.data().ai.counter
	var expected := {"trials":[true,false,false],"easy":[true,false,false],
		"normal":[true,true,false],"hard":[true,true,false]}
	for key: String in expected:
		var row := Plan.profile(key)
		t.check(row.min_draw_s>=0.5 and row.counter_draw_s>=0.5 and row.reaction_s>=0.25,"human floors")
		var ready := float(cfg.glyph_s)*float(cfg.tell_frac)+float(row.reaction_s)+float(row.counter_draw_s)
		for i in 3:
			var arrival := float(cfg.glyph_s)+float(cfg.lane_m)/float(cfg.bolt_speed_mps[i])-float(cfg.margin_s)
			t.eq(ready<=arrival,expected[key][i],key+" reach band "+str(i))
			t.check(ready<=arrival+0.7,key+" can read a held orb")


func test_read_only_visible_path_after_delay() -> void:
	var eye := Reader.new(0.45,Plan.schools(2),0.60)
	var full := GlyphShapes.build("M")
	var start := full.slice(0,ceili(0.28*full.size()))
	t.eq(eye.read_path(start),"","one rising stroke cannot disclose Fire")
	t.eq(eye.read_path(full),"fire","visible Fire")
	t.eq(eye.read_path(GlyphShapes.build("wave")),"water","visible Water")
	var pending := {"t":1.3,"foe":{"drawing":false,"colors":[Color.BLUE],"orb":{"school":"water"}}}
	t.check(eye.observe(1.3,pending).is_empty(),"no immediate answer")
	t.check(eye.observe(1.73,{"t":1.73,"foe":{}}).is_empty(),"still reacting")
	var saw := eye.observe(1.76,{"t":1.76,"foe":{}})
	t.check(not saw.is_empty() and saw.foe.colors.is_empty() and saw.foe.orb=={"visible":true},"only the orb's presence survives")


func test_seeded_three_round_curriculum() -> void:
	var me := {"pos":Vector3.ZERO,"mana":100.0,"down":false}
	var foe := {"pos":Vector3.RIGHT*8.0,"orb":{},"drawing":false}
	for level: String in ["trials","easy","normal","hard"]:
		for round_i in range(1,4):
			var a := Plan.new(Plan.profile(level),51,round_i,level)
			var b := Plan.new(Plan.profile(level),51,round_i,level)
			var feats := {}
			var calls := 0
			var longest := 0
			for i in 12:
				var recipe := a.attack(me,foe,[])
				t.eq(recipe,b.attack(me,foe,[]),"same seeded choice")
				t.check(recipe.minimum>=0.5,"readable tell")
				if round_i==1:
					t.check(recipe.symbols.size()==1 and recipe.symbols[0] in Plan.FIRST,"first subjects only")
				if recipe.kind=="summon":
					calls += 1
					t.check(recipe.symbols==["horns"] and recipe.ending=="bolt","a live Beasts Bolt")
				longest = maxi(longest,recipe.symbols.size())
				feats[recipe.kind] = true
			t.eq(calls,2 if round_i==3 else 0,"capped summons")
			t.eq(longest,round_i,"chain length")
			t.eq(feats.has("feint"),round_i==3 and level in ["normal","hard"],"tier-specific bluff")
			if round_i==3:
				t.check(feats.has("held_orb") and feats.has("structure_break"),"final tactics")


func _room() -> DuelMatch:
	return DuelMatch.start(self,{"headless":true,"seed":82,"mode":"bot","foe":"bot",
		"rector":true,"rector_tier":"trials","probe":true})


func test_real_exam_stroke_and_rules() -> void:
	var m := _room()
	if not t.check(m.bot is Rector,"Rector plugged into DuelMatch"):
		await Kit.close(self,m)
		return
	var b := m.bot as Rector
	t.check(m.rounds_to_win()==2 and m.max_rounds()==3 and m.round_s()==90.0,"best of three")
	t.check(not b.input.human and b.caster.draw_then_aim and b.theme=="foundations","same controller")
	var releases := []
	var casts := []
	b.input.stroke_released.connect(func(s: Stroke,_at: Vector3): releases.append(s))
	b.caster.cast.connect(func(ev: CastEvent): casts.append(ev))
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	var hz := Engine.physics_ticks_per_second
	t.check(await Kit.wait_phase(self,m,"fight",4*hz) and m.bowed[1],"she bowed")
	for i in 9*hz:
		if not casts.is_empty() or m.phase=="over":
			break
		await get_tree().physics_frame
	if t.check(not casts.is_empty(),"real opening shot"):
		var ev: CastEvent = casts[0]
		t.check(releases.has(ev.stroke) and ev.stroke.duration()>=float(b.brain.rank.min_draw_s),"real pen and time")
		t.eq(ev.result.to_dict(),Recognizer.new().recognize(ev.stroke,b.caster.read_opts()).to_dict(),"same reading")
		t.check(ev.spec.subject=="fire" and ev.spec.form=="bolt","readable opening")
	await Kit.close(self,m)


func test_bare_symbol_deflects_a_real_flight() -> void:
	var m := _room()
	if not t.check(m.bot is Rector,"exam installed"):
		await Kit.close(self,m)
		return
	await Kit.fight(self,m)
	var b := m.bot as Rector
	b.set_physics_process(false)
	var guard := b.counters
	var ci: CasterInput = m.inputs[0]
	ci.frame_clock = true
	var button := 1-ci.wand_hand()
	ci.press(button)
	await Kit.steps(self,3)
	if not t.check(guard.begin(0),"bare counter under the pupil's Ward"):
		await Kit.close(self,m)
		return
	var mark := StrokeSynth.new(97).draw({"symbol":"wave","ending":"burst","size":0.24,
		"speed":1.2,"noise":0.0,"events":true,"screen":get_viewport().get_visible_rect().size})
	var i := 1
	var start := ci.now()
	while i<mark.size():
		await get_tree().physics_frame
		while i<mark.size() and mark.times[i]<=ci.now()-start:
			guard.draw(0,mark.points[i]-mark.points[i-1])
			i += 1
	t.eq(guard.end(0),"water","the bare glyph was recognized")
	t.check(ci.caster.events.is_empty() and ci.caster.charge==null,"no hidden Burst or charge")
	var def := ci.wizard.f
	var axis := ci.cam.flat_forward()
	var p := m.court.solid.spawn({"school":"fire","form":"bolt","caster":b.wizard.f,"energy":true,
		"cls":"plasma","pos":def.torso.global_position+axis*2.9,"vel":-axis*12.0,"g":0.0})
	for tick in ceili(0.49*Engine.physics_ticks_per_second):
		if guard.reflected>0:
			break
		await get_tree().physics_frame
	t.check(guard.reflected==1 and p.caster==def and p.vel.dot(axis)>0.0,"existing flight turns toward the crosshair")
	t.check(guard.charges[0].is_empty(),"the answer cannot reflect another bolt")
	ci.unpress(button)
	await Kit.close(self,m)
