extends "res://tests/dark_floor_kit.gd"
const ID := "phototropism"
const ORDER := "light+nature"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


const LiveStem := preload("res://scripts/duel/pairs/growth.gd")


func _seed(m: DuelMatch,point: Vector3) -> LiveStem:
	var root := LiveStem.new(Tuning.value("lab.rootline"),19,m.wizard(0).f)
	pairs_of(m).add_child(root)
	root.add(point)
	return root


func test_bare_stone_gives_a_short_single_sprout_and_fire_frees_it() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("sprout"),"instant sprout without growth"):
			var q: Dictionary = c.knots[f.get_instance_id()]
			t.check(q.p==notes.sprout and q.g.span<=float(c.cfg.seed_s)+0.001 and not notes.has("scratched"),"only a short sprout on this ankle")
			pairs_of(m).touch("fire","bolt",q.p.global_position)
			t.check(notes.has("burnt") and q.g.burning,"fire takes the live grip")
			await Kit.steps(self,HZ/5)
			t.check(hits.size()==1 and not RuneTrap.claim_control(f,0.1),"one optical impact and ordinary immunity")
	await Kit.close(self,m)


func test_a_living_root_reaches_a_limb_and_the_ledger_counts_one_hold_only() -> void:
	var m := await duel()
	await lane(m,5.91,5.0)
	var f := m.wizard(1).f
	# Both loose tips must see the struck limb, away from the column.
	var spot := f.torso.global_position-Vector3.UP*0.21
	var root := _seed(m,spot+Vector3.BACK*1.12)
	root.add(spot+Vector3.LEFT*1.28+Vector3.BACK*0.48)
	t.check(root.pos.size()==2 and root.state[0]==LiveStem.GREEN and root.state[1]==LiveStem.GREEN,"two living tips")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		print("TWO_TIPS bent=",notes.get("bent",0)," stems=",root.pos," marks=",notes.keys())
		if t.check(notes.get("bent",0)==2 and notes.has("lash"),"both plant points bent to a single light"):
			var q: Dictionary = c.knots[f.get_instance_id()]
			t.check(q.g.span>float(c.cfg.seed_s) and c.knots.size()==1 and q.p==notes.scratched and not notes.has("sprout"),"one strong grip on the actual scratched limb")
			t.check(await until(HZ/3,func():return hits.size()==2),"one white pit and one living scratch")
			var pos: Vector3 = root.pos[q.q.i]
			root.cut(pos-UP*0.2,pos+UP*0.2,0.17)
			t.check(await until(HZ/3,func():return notes.has("freed")),"cutting the real root severs its grip")
	await Kit.close(self,m)


func test_cut_or_distant_roots_cannot_supply_a_strong_grip() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	var spot := f.torso.global_position+Vector3.BACK*1.28
	var root := _seed(m,spot)
	root.cut(spot-UP*0.24,spot+UP*0.24,0.22)
	root.add(spot+Vector3.BACK*Tuning.f("combo.phototropism.range_m"))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("sprout") and not c.told.has("bent") and not c.told.has("scratched"),"missing green matter leaves only the fallback")
	await Kit.close(self,m)


func test_holding_a_ray_never_buys_another_scratch_or_longer_immunity() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.9,5.0)
	var f := m.wizard(1).f
	_seed(m,f.torso.global_position+Vector3.BACK*1.12)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("lash")),"the real beam reached the root"):
			var deadline: float = RuneTrap._cc_until[f.get_instance_id()]
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==2 and c.tested.size()==1 and RuneTrap._cc_until[f.get_instance_id()]==deadline,"the held ray moves its point without stacking damage or renewing control")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_a_real_flower_supplies_a_strong_lash_until_its_stalk_is_cut() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var flowers := await cast_pair(m,BOOK.sunstrip,"bolt",f.torso.global_position+Vector3.BACK*2.61)
	if windy_paid(flowers,"sunstrip","bolt") and t.check(await until(HZ,func():return flowers.told.has("bloom")),"living strip at one side"):
		t.check(not flowers.told.has("thorn") and not flowers.told.has("flash"),"the first spell missed the enemy")
		t.check(await until(HZ,func():return not m.court.caster.in_grace()),"available second cast")
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.knots.has(f.get_instance_id()),"the growing branch reached the target"):
			var q: Dictionary = c.knots[f.get_instance_id()].q
			var notes: Dictionary = c.told
			if t.check(q.get("host")==flowers and q.get("list")=="lanes" and c._green(q),"the exact flower supports the tie"):
				t.check(not notes.has("sprout") and notes.has("lash"),"a real stem provides the lash")
				t.check(await until(HZ/6,func():return hits.size()==2),"white entry and one scratch")
				pairs_of(m).touch("blades","cut",q.cell.at+UP*0.27)
				t.check(flowers.told.has("cut") and not c._green(q),"the actual linked stalk was cut")
				t.check(await until(HZ/5,func():return notes.has("freed")),"a cut source cannot hold the limb")
	await Kit.close(self,m)
