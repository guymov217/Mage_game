extends "res://tests/glass_rule_kit.gd"
const ID := "xray"
const ORDER := "light+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
	await moving_lens(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_lens(ID,ORDER)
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


func test_paid_beast_scan() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("outline",-1)==id and notes.get("pressure",-1)==id),"the real moving creature paid for the scan"):
			t.check(c.scans[id].view.count>0 and c.raised==0,"a posed skeleton and no invented limb")
	await shut(d)


func test_private_scan_tracks_cracks_and_life_closes_it() -> void:
	var m := await duel()
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("outline")),"needle opens a real view"):
			var view: MultiMeshInstance3D = c.scans[id].view
			t.check(view.layers==MagisterCam.caster_layer(0) and (view.layers&MagisterCam.view_mask(1))==0,"caster alone can see the sample")
			t.check(view.count>0 and c.raised==0,"live bones, no borrowed stock")
			var p: VoxelPart = f.by_name.shinR
			p.fracture = 1
			view._track()
			t.check(view.stage.get(p,0)>=1 and c.weak_hint(f).is_finite(),"a new real fracture becomes visible during the scan")
			pairs_of(m).touch("life","bolt",f.torso.global_position)
			t.check(not f.has_meta(&"ord_xray_marks") and not view.visible and c.scans.is_empty(),"life closes the private layer immediately")
	await Kit.close(self,m)


func test_imbue_tracks_the_owner_only() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,4.1,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.17)
	if windy_paid(c,ID,"imbue"):
		t.check(c.scans.has(me.get_instance_id()) and not f.has_meta(&"ord_xray_marks"),"a private self exam before any reply")
		c.retire()
		t.check(not me.has_meta(&"ord_xray_marks") and c.scans.is_empty(),"early retirement leaves no injury view")
	await Kit.close(self,m)


func _loose(f: Fighter,at: Vector3) -> VoxelPart:
	var p: VoxelPart = f.by_name.forearmL
	var keep := PackedInt32Array()
	for i: int in p.fx.size():
		if p.alive[i] and p.fy[i]<=3:
			keep.append(i)
	f.sever(p,{"removed":[],"severed":[]},keep,true)
	p.freeze = false
	p.global_position = at+UP*0.26
	p.linear_velocity = Vector3.ZERO
	return p


func test_only_their_severed_limb_rises_and_can_be_stilled() -> void:
	var m := await duel()
	await lane(m,6.8,5.0)
	var f := m.wizard(1).f
	var at := f.torso.global_position
	at.y -= f.torso_y*f.S
	var arm := _loose(f,at+Vector3.BACK*2.26)
	var other := _loose(m.wizard(0).f,at+Vector3.FORWARD*1.14)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("crawler")),"a paid needle wakes a severed forearm"):
			t.check(marks.crawler==arm and c.raised==1 and not other.has_meta(&"ossuary_spent"),"the nearer foreign limb remains free")
			if t.check(c.walkers.size()==1,"one physical crawler"):
				var claw: Node = c.walkers[0]
				t.check(claw.victim==f and claw.part==arm and claw.has_meta(&"raised_by"),"the real limb pursues its original owner")
				pairs_of(m).touch("life","bolt",arm.global_position)
				t.check(c.walkers.is_empty() and not claw.has_meta(&"raised_by"),"life ends the claim before the bite")
	await Kit.close(self,m)


func test_same_frame_repair_and_retiring_film_invalidate_the_bots_hint() -> void:
	var m := await duel()
	await lane(m,6.34,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("outline")==id),"a paid private scan"):
			var film: Node3D = c.scans[id].view
			var p: VoxelPart = f.by_name.shinR
			f._fracture(p,Vector3.ZERO,4.0,{},1)
			film._track()
			t.eq(c.weak_hint(f),p.global_position,"the new crack is sampled")
			f._unbreak(p)
			t.check(not c.weak_hint(f).is_finite(),"a repaired limb cannot be aimed at from the stale mesh")
			f._fracture(p,Vector3.ZERO,4.0,{},1)
			film._track()
			film.close()
			t.check(not c.weak_hint(f).is_finite(),"a retiring view grants no target even before the next physics step")
	await Kit.close(self,m)
