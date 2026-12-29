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


func _ray_after(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,proof: Dictionary,c: Node) -> void:
	if h.get_meta(&"pair","")!=ORDER:
		return
	var row: Dictionary = proof.rows.back()
	var delta := float(h.get_meta(&"edge_delta",-1.0))
	var before := float(h.get_meta(&"edge_before",-1.0))
	var rank := int(p.get_meta(&"life_cut_order",0))
	var stamp := int(h.get_meta(&"edge_order",-1))
	var cells := 0
	for group: Dictionary in res.get("removed",[]):
		if group.get("part")==p:
			cells += group.get("indices",[]).size()
	var tissue := preload("res://scripts/duel/pairs/edge_flow.gd").tissue(res,p)
	var stopped := bool(res.get("stopped",false))
	var amount := minf(float(row.flow),delta)
	print("CLOTH_EDGE plate=",proof.plate," part=",p.part_name," stopped=",stopped," cloth_only=",res.get("cloth_only",false)," chip=",res.get("chip",{})," cells=",cells," dmg=",res.get("dmg",0.0)," fresh=",delta," bleed=",row.flow," -> ",p.bleed," ranks=",stamp,"/",row.rank,"/",rank," latch=",c.told.get("latched")==p)
	t.check(row.hit==h and f==proof.foe and p.fighter==f and h.caster_id==c.source.slot and h.school=="blades" and h.kind=="cut" and h.get_meta(&"edge_stamp",0)==c.get_instance_id() and h.get_meta(&"razor",-1)==c.cast_id,"the original paid tooth hit this limb")
	t.check(before>=0.0 and delta>=0.0 and is_equal_approx(delta,maxf(0.0,float(row.flow)-before)),"fresh flow measured by the hit resolver")
	t.check(p.bleed==row.flow and p.artery==row.artery and f.blood==row.blood and _voxels(f)==row.voxels and res.get("dmg",0.0)==row.dmg,"the latch adds no damage, cell loss or bleeding")
	row.checked = true
	if proof.plate or not tissue or amount<=0.0:
		if proof.plate:
			t.check(stopped and int(f.armor_cells([p.part_name]).all)>0 and not tissue,"the real plate stopped this tooth")
		t.check(rank==row.rank and not p.has_meta(&"ord_cloth_beast") and c.brood.is_empty() and not c.told.has("latched"),"no attachment through armour or without fresh tissue")
		return
	proof.opened = true
	t.check(cells>0 and row.rank==stamp and rank>stamp and rank==int(row.serial)+1,"exactly one new opening on a shallow bleeding cut")
	var cut: Dictionary = p.get_meta(&"wind_cut",{})
	t.check(cut.get("rank")==rank and is_equal_approx(float(cut.get("flow",-1.0)),amount) and p.to_local(h.point).is_equal_approx(cut.lp),"recorded wound is local to the measured impact")
	if t.check(c.brood.size()==1 and c.told.get("latched")==p and c.told.get("pressure")==f.get_instance_id() and c.told.get("paid_off")==f,"one latch on the actual receiver"):
		var moth: Node3D = c.brood[0]
		var q: Dictionary = moth.seam
		t.check(moth.cast==c and moth.get_meta(&"raised_by",-1)==c.source.get_instance_id() and q.p==p and q.f==f and q.rank==rank and c._live(q) and not q.free,"living brood owns this opening")
		t.check(is_equal_approx(float(q.amount),amount) and is_equal_approx(float(q.pool.rows.cloth_beast.amount),amount),"only the measured share is claimed")
		proof.rank = rank
		proof.limb = p


func _ray_trial(plate: bool) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.46,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"] if plate else [])
	await Kit.steps(self,4)
	# An unarmoured forearm can still have a full sleeve. Aim on
	# exposed skin for the positive case, chest plate for the control.
	var point: VoxelPart = f.torso if plate else f.head
	t.check((int(f.armor_cells([point.part_name]).on)>0)==plate,"physical armour fixture")
	var ci := m.court.caster
	var pen: Caster = m.casters[0]
	var home := pairs_of(m)
	var proof := {"plate":plate,"rows":[],"foe":f,"opened":false,"first":pen.events.size()}
	# Register one observer before the actor. The paid reaction occurs
	# after its listener is registered and before the queued hit lands.
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,p: VoxelPart,res: Dictionary) -> void:
		if h.get_meta(&"pair","")==ORDER:
			proof.rows.append({"hit":h,"rank":p.get_meta(&"life_cut_order",0),"serial":who.get_meta(&"life_cut_serial",0),
				"flow":p.bleed,"artery":p.artery,"blood":who.blood,"voxels":_voxels(who),"dmg":res.get("dmg",0.0),"checked":false}))
	home.said.connect(func(actor: Node,event: String) -> void:
		if event=="paid_off" and actor.spec.form=="beam" and actor.source==m.wizard(0).f:
			m.court.hits.landed.connect(_ray_after.bind(proof,actor)))
	aim_at(m,point.global_position)
	await draw_until(m.court,pen,BOOK[ID],"beam",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"beam",0.23,first))
	if t.check(ci.charged(),"a real Ray was drawn"):
		await Kit.steps(self,6)
		aim_at(m,point.global_position)
		ci.press(ci.wand_hand())
		var ticks := 0
		while ticks<144 and not proof.opened and not (plate and not proof.rows.is_empty()):
			await Kit.steps(self,1)
			ticks += 1
			aim_at(m,point.global_position)
		var c: Node = home.last
		ci.unpress(ci.wand_hand())
		if windy_paid(c,ID,"beam"):
			t.check(pen.events.size()==int(proof.first)+1 and pen.events.back()==c.ev and c.source==m.wizard(0).f,"one original paid release")
			var count: int = proof.rows.size()
			var notes: Dictionary = c.told
			print("CLOTH_RAY plate=",plate," price=",c.ev.mana_before-c.ev.mana_after," ticks=",ticks," teeth=",count," notes=",notes.keys())
			t.check(count>0 and proof.rows.all(func(row):return row.checked),"each actual cut was observed on both sides of the latch")
			if not plate and t.check(proof.has("limb"),"a shallow cut on real skin attached the moth"):
				t.check(await until(HZ*2,func():return notes.has("nip")),"the attached animal nips after release")
				t.check(notes.get("nip")==proof.limb and proof.limb.get_meta(&"life_cut_order",0)==proof.rank,"nip keeps the original wound")
			await Kit.steps(self,HZ/2)
			t.check(proof.rows.size()==count,"no new queued cut after release")
	await Kit.close(self,m)


func test_ray_claims_only_its_fresh_skin_cut() -> void:
	await _ray_trial(false)


func test_ray_cannot_latch_through_a_real_plate() -> void:
	await _ray_trial(true)
