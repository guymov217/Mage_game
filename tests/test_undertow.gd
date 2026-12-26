extends "res://tests/pair_wave_kit.gd"
## Undertow. The action is tied to real wet cells, not a timer on the body.
const BATCH := ["undertow"]


func test_every_undertow_form_reaches_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_every_undertow_form_reaches_a_creature() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_casts_undertow_too() -> void:
	await from_the_other_seat(BATCH)


func test_paid_jet_hauls_both_ankles_until_dry_and_cannot_repeat_control() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var start := f.torso.global_position
	var c := await cast_pair(m,BOOK.undertow,"bolt",start)
	if t.check(c != null,"a real paid Undertow"):
		t.check(c.ev.mana_after < c.ev.mana_before,"mana was spent")
		var told: Dictionary = c.told
		if t.check(await until(2*HZ,func(): return told.has("ankles")),"the hand closed"):
			t.eq(c.slides.size(),1,"one grip on both feet")
			t.eq(f.state,"down","the jet takes him off his feet")
			var wet: Array = c.lane.under(f)
			if t.check(not wet.is_empty(),"his own feet stand in the wet lane"):
				var p: Vector3 = c.lane.place(wet[0])
				t.check(c.wet_at(p) and pairs_of(m).soaked(p),"other spells see the same water")
			await Kit.steps(self,roundi(HZ*0.23))
			t.check(told.has("sliding") and f.torso.global_position.x < start.x-0.10,"his body slides toward the caster")
			c.flame(Vector3(f.torso.global_position.x,0.0,f.torso.global_position.z),2.1)
			t.check(told.has("dried") and c.slides.is_empty() and c.lane.under(f).is_empty(),"dry stone ends the hold")
			t.check(not RuneTrap.claim_control(f,0.2),"the knockdown and drag spent one shared control claim")
			t.check(float(c._given[f.get_instance_id()]) <= float(c.budget),"no extra back wounds while sliding")
	await Kit.close(self,m)


func test_ice_freezes_the_actual_lane_and_breaks_the_grip() -> void:
	var m := await plain()
	await lane(m,5.8)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.undertow,"bolt",f.torso.global_position)
	if t.check(c != null,"draw a clean jet"):
		var told: Dictionary = c.told
		if t.check(await until(2*HZ,func(): return told.has("ankles")),"contact"):
			var wet: Array = c.lane.under(f)
			if t.check(not wet.is_empty(),"standing on the jet"):
				var p: Vector3 = c.lane.place(wet[0])
				c.cold(p,1.2)
				t.check(not c.wet_at(p) and c.ice != null and c.ice.has(p),"the same cell became slippery ice")
				t.check(c.slides.is_empty() and told.get("freed") == "ice","the cold counter released him immediately")
	await Kit.close(self,m)


func test_arcane_unlocks_without_evaporating_the_lane() -> void:
	var m := await plain()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.undertow,"bolt",f.torso.global_position)
	if t.check(c != null,"paid cast"):
		var told: Dictionary = c.told
		if t.check(await until(HZ,func(): return told.has("ankles")),"ankles"):
			pairs_of(m).touch("arcane","blunt",f.torso.global_position)
			t.check(told.get("freed") == "arcane" and not c.lane.cells.is_empty(),"Arcane breaks the grip, not the water")
	await Kit.close(self,m)


func test_undertow_strikes_a_real_beast_with_no_second_budget() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK.undertow)
	if t.check(c != null,"a paid Undertow against the toad"):
		var told: Dictionary = c.told
		t.check(await until(3*HZ,func(): return told.has("paid_off")),"the same water reaches it")
		t.check(await until(2*HZ,func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells),"the ankle strike takes voxels")
	await shut(d)
