extends "res://tests/dark_floor_kit.gd"
const ID := "cloth_beast"
const ORDER := "blades+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func _wind_gap(c: Node,me: Fighter,f: Fighter,close: bool,label: String) -> void:
	super(c,me,f,close,label)
	var at := me.torso.global_position
	var arm := preload("res://scripts/duel/pairs/searing_lips.gd").hand(f,at)
	if t.check(is_instance_valid(arm),"attacker has a live forearm"):
		var gap := at.distance_to(arm.global_position)
		t.check(c.sees(at,arm.global_position) and (gap<=float(c.cfg.reach_m))==close,"the exposed forearm is in sleeve reach only at close range")


func test_coat_sender_identity_and_bystander() -> void:
	# Measure after the two stances settle through the actual stroke.
	await _wind_cloth(ID,false,true)
	await _wind_cloth(ID,true,true)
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_only_the_actual_wound_refuses_a_stitch() -> void:
	const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("latched")),"moth grew from real skin loss"):
			var p: VoxelPart = notes.latched
			var rank: int = p.get_meta(&"life_cut_order")
			var actor: Node3D = c.brood[0]
			var spare: VoxelPart = f.head if p!=f.head else f.torso
			spare.open_wound(Vector3.ZERO,UP,false,0.29)
			spare.bleed = 0.29
			t.check(Stitch.close(spare),"a different injury can close")
			t.check(not Stitch.close(p) and p.bleed>0.0 and notes.denied==p,"the claimed cut refuses a stitch")
			t.check(await until(HZ*2,func():return notes.has("nip")),"a follow-up nip landed")
			t.check(notes.get("nip")==p and hits.size()==1 and p.get_meta(&"life_cut_order")==rank,"no second wound or free blade")
			if t.check(is_instance_valid(actor),"the moth still clings"):
				pairs_of(m).touch("water","bolt",actor.global_position)
				t.check(notes.get("unfolded")=="water" and not p.has_meta(&"ord_cloth_beast"),"water soaks it loose")
				t.check(Stitch.close(p) and p.bleed==0.0,"normal healing restored")
	await Kit.close(self,m)


func test_a_new_cut_on_the_same_part_ends_the_claim() -> void:
	const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,6.24,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("latched")),"an attached moth"):
			var p: VoxelPart = notes.latched
			var spot: Vector3 = c.brood[0].seam.a
			p.open_wound(spot,UP,false,0.22)
			t.check(Stitch.close(p),"the new wound supersedes the original lease")
			await Kit.steps(self,4)
			t.check(not p.has_meta(&"ord_cloth_beast") and not notes.has("nip"),"unpins before any nip")
	await Kit.close(self,m)


func test_pause_with_guard_to_tear_the_flap() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.18,5.0)
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("latched")),"the edge got through before Ward"):
			ci.press(1-ci.wand_hand())
			t.check(await until(2*HZ,func():return notes.has("torn")),"a planted guard frees the slit")
			t.check(not notes.latched.has_meta(&"ord_cloth_beast"),"nothing remains attached")
	await Kit.close(self,m)


func test_real_sections_and_psychic() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("hide")),"creature contact"):
			t.check(a.visual.cell_count()<cells and notes.hide.fighter==a,"same hide that lost cells")
			c.felt("psychic",c.brood[0].global_position,0.4,1.0,Vector3.INF)
			t.check(c.brood.is_empty() and not notes.hide.has_meta(&"ord_cloth_beast"),"story summon released")
	await shut(d)

func test_external_summon_eviction_frees_the_stitch_immediately() -> void:
	const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,6.14,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("latched")),"a paid wound has a real occupant"):
			var p: VoxelPart = notes.latched
			var moth: Node3D = c.brood[0]
			t.check(not Stitch.close(p),"the live mouth prevents the first stitch")
			moth.get_parent().remove_child(moth)
			t.check(c.brood.is_empty() and not moth.has_meta(&"raised_by") and not p.has_meta(&"ord_cloth_beast"),"the removed node releases both wound and summon slot")
			t.check(Stitch.close(p) and p.bleed==0.0,"healing works on the same frame")
			moth.free()
	await Kit.close(self,m)
