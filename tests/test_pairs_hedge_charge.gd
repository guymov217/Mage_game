extends "res://tests/clutter_kit.gd"
const ID := "hedge_charge"
const ORDER := "animation+nature"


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
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await _moving(ID,ORDER)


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
		t.eq(offer.call(),"rune","ground crossing")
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


func test_real_wood_charges_scratches_catches_and_reroots_into_burnable_cover() -> void:
	var m := await duel()
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var receipts := []
	var victim := f.get_instance_id()
	var witness := func(h: HitEvent,target: Fighter,limb: VoxelPart,res: Dictionary) -> void:
		if target.get_instance_id()!=victim or h.get_meta(&"pair","")!=ORDER:
			return
		var clean: bool = res.has("dmg") and not res.get("blocked",false) and not res.get("deflected",false) and not res.get("stopped",false)
		clean = clean and not res.get("clot",false) and not res.get("stone",false) and not res.get("cocoon",false)
		receipts.append({"h":h,"part":limb.get_instance_id(),"step":Engine.get_physics_frames(),"clean":clean})
	m.court.hits.landed.connect(witness)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return hits.size()>=2 and notes.has("hedge") and notes.has("snag")),"charge then scratch and a short hold"):
			t.check(not c.living and hits[0].h.kind=="blunt" and hits[1].h.kind=="cut","ordinary timber grows real thorns")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001 and c.grip.has(f.get_instance_id()),"one budget and one actual hook")
			if t.check(receipts.size()==2,"two real landed receipts"):
				var timber: Dictionary = receipts[0]
				var thorn: Dictionary = receipts[1]
				t.check(timber.clean and thorn.clean and timber.step<thorn.step and timber.h!=thorn.h,"two accepted blows in separate physics steps")
				t.check(timber.h==hits[0].h and thorn.h==hits[1].h and timber.part==thorn.part,"the thorn follows the struck limb")
				t.check(timber.h.caster_id==c.source.slot and thorn.h.caster_id==c.source.slot,"both contacts belong to the paying wizard")
				t.check(timber.h.momentum()>0.0 and thorn.h.momentum()>0.0,"both physical contacts carry impulse")
			var gate: Breakable = c.gate
			var point := gate.global_position+UP*0.51
			var axis: Vector3 = c.flat_aim()
			await Kit.steps(self,HZ/2)
			t.check(c.grip.is_empty() and gate.kind=="wood" and not c.sees(point-axis,point+axis),"release before solid cover goes away")
			pairs_of(m).touch("fire","bolt",point)
			await Kit.steps(self,4)
			t.check(notes.has("burned") and (not is_instance_valid(gate) or gate.broken),"fire opens the lane")
			t.eq(receipts.size(),2,"neither the grip nor burning the hedge repeats the paid blows")
	m.court.hits.landed.disconnect(witness)
	await Kit.close(self,m)


func test_real_plant_takes_priority_over_nearer_wood_and_only_one_source_is_spent() -> void:
	var m := await duel()
	await lane(m,6.6,5.0)
	var f := m.wizard(0).f
	var nearer := _bench(m,foot_of(f)+Vector3.FORWARD*0.94)
	var shrub := _bench(m,foot_of(f)+Vector3.RIGHT*1.17+Vector3.BACK*1.47)
	shrub.set_meta(&"ord_live_hedge",true)
	var id := shrub.get_instance_id()
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		t.check(c.living and c.told.timber==id and c.prop.id==id,"the living plant won the queue")
		t.check(not nearer.broken and (not is_instance_valid(shrub) or shrub.broken),"one physical source consumed")
		t.check(is_instance_valid(c.gate) and c.gate.has_meta(&"awake_wall"),"an instant living wall cannot be taken twice")
	await Kit.close(self,m)


func test_no_real_timber_no_charge_and_no_free_cover() -> void:
	var m := await duel()
	await lane(m,6.89,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("no_prop") and c.thrown.is_empty() and c.prop.is_empty() and not is_instance_valid(c.gate),"nothing to wake")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"a completely bare lane cannot deal a hit")
	await Kit.close(self,m)


func test_stepping_across_the_line_does_not_bend_a_real_charge() -> void:
	var m := await duel()
	await lane(m,7.93,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.wake.is_empty(),"windup locked"):
		var d: Vector3 = c.wake.dir
		var notes: Dictionary = c.told
		f.teleport(foot_of(f)+Vector3.FORWARD*2.68,true)
		if t.check(await until(HZ,func():return notes.has("charges")),"actual launched plant"):
			var p: SolidPieces.Piece = c.thrown.front()
			t.check(p.vel.normalized().dot(d)>0.999 and p.g==0.0,"straight throw after the sidestep")
			pairs_of(m).touch("necromancy","bolt",p.pos)
			await Kit.steps(self,HZ)
			t.check(notes.has("seized") and not p.in_flight() and not notes.has("snag") and hits.is_empty(),"grave contact cancels the original charge")
	await Kit.close(self,m)


func test_burst_cover_uses_leaf_time_and_releases_the_real_world_shape() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst") and t.check(is_instance_valid(c.gate),"a paid burst left its own hedge"):
		var b: Breakable = c.gate
		var axis: Vector3 = c.flat_aim()
		var centre := b.global_position+UP*0.48
		var end := ceili(HZ*float(c.cfg.leaf_s))
		await Kit.steps(self,HZ/2)
		t.check(is_instance_valid(b) and not b.broken and not c.sees(centre-axis,centre+axis),"zero cast duration cannot erase fresh cover")
		var wall_id := b.get_instance_id()
		t.check(await until(end,func():
			var wall := instance_from_id(wall_id) as Breakable
			return not is_instance_valid(wall) or wall.broken or wall.collision_layer==0),"the finite lifetime releases the actual shape")
	await Kit.close(self,m)


# SolidPieces runs at 5, HitQueue drains at 10. body_affected only
# follows acceptance, so intercept the real queued collision in between.
class TimberRefusal extends Node:
	var target: Fighter
	var queue: HitQueue
	var serial: int
	var tracked := []
	func _physics_process(_dt: float) -> void:
		if not tracked.is_empty() or not is_instance_valid(target) or not is_instance_valid(queue):
			return
		for row: Dictionary in queue._q:
			if row.f==target and row.get("cast",-1)==serial and row.ev.get_meta(&"pair","")=="animation+nature":
				tracked.append(row.ev)
				target.untouchable = true
				return


func test_a_rejected_blow_cannot_pay_a_scratch_or_snare() -> void:
	var m := await duel()
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	var found := []
	m.court.hits.landed.connect(func(h: HitEvent,target: Fighter,_p: VoxelPart,res: Dictionary):
		if target==f and h.get_meta(&"pair","")==ORDER:
			found.append({"h":h,"result":res}))
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var previous := f.untouchable
		var probe := TimberRefusal.new()
		probe.process_physics_priority = 9
		probe.target = f
		probe.serial = c.cast_id
		probe.queue = m.court.hits
		var tracked := probe.tracked
		m.court.add_child(probe)
		var arrived := await until(2*HZ,func():return not found.is_empty())
		var rejecting := f.untouchable and not previous
		probe.queue_free()
		f.untouchable = previous
		await Kit.steps(self,HZ/3)
		t.check(arrived and tracked.size()==1 and found.size()==1 and found[0].h==tracked[0] and rejecting and (found[0].result.get("blocked",false) or (f.has_meta(&"open_match") and found[0].result.is_empty())),"only the rejected physical charge was queued")
		t.check(not notes.has("snag") and not notes.has("scratch"),"no follow-up with a failed receipt")
	await Kit.close(self,m)


func test_bolt_stem_follows_contact_and_only_a_crossing_cut_prunes_it() -> void:
	var m := await duel()
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		await Kit.close(self,m)
		return
	var film := OS.get_environment("ORDAN_BRANCH_CAM")=="1"
	var cam: Camera3D
	if film:
		cam = Camera3D.new()
		m.court.add_child(cam)
		cam.global_position = f.torso.global_position+Vector3(1.01,0.37,2.48)
		cam.look_at(f.torso.global_position+Vector3(-0.64,-0.23,0.0))
		cam.fov = 46.0
		cam.make_current()
	var notes: Dictionary = c.told
	var id := f.get_instance_id()
	if t.check(await until(HZ*2,func():return hits.size()>=2 and notes.has("hedge") and notes.has("snag")),"real charge, hedge and hook"):
		var q: Dictionary = c.grip.get(id,{})
		if t.check(q.has("root") and q.has("link"),"visible stem at the paid contact"):
			var gate: Breakable = c.gate
			var hp: float = c.budget
			var end: Vector3 = c._stem_end(q)
			t.check(q.p.fighter==f and end.distance_to(hits[1].h.point)<0.20,"the thorn marks the actual limb")
			var out := []
			c.detail(out)
			t.check(not out.is_empty(),"visible stem")
			print("BRANCH_LATCH ",Engine.get_physics_frames()," ",q.p.name," ",end)
			await Kit.steps(self,12)
			end = c._stem_end(q)
			var point: Vector3 = q.root.lerp(end,0.45)
			var ground_pin: Vector3 = q.root
			var side := (end-ground_pin).cross(Vector3.RIGHT).normalized()
			c.blade(point+side*0.45,point+side*0.84,0.06)
			t.check(c.grip.has(id) and not notes.has("pruned"),"a blade that missed leaves the grip intact")
			# Inject only a cut contact into the shared environmental router.
			# There is no third hit, simulated weapon or caster damage.
			pairs_of(m).touch("blades","cut",point+side*0.12,0.0,point-side*0.12)
			t.check(not c.grip.has(id) and notes.has("pruned"),"an intersecting edge cuts the living stem")
			if notes.has("pruned"):
				t.check(point.distance_to(notes.pruned)<0.014,"only the actual crossing")
				print("BRANCH_RELEASE ",Engine.get_physics_frames()," ",notes.pruned)
			var buds: int = c.loose_buds.size()
			pairs_of(m).touch("blades","cut",point)
			t.check(c.loose_buds.size()==buds and buds<=1,"no duplicate debris")
			await Kit.steps(self,HZ/2)
			t.check(is_instance_valid(gate) and not gate.broken and c.gate==gate and c.planted,"the same live cover survives")
			t.check(hits.size()==2 and c.budget==hp and c.loose_buds.is_empty(),"no bonus hit or lingering debris")
	if film:
		await Kit.steps(self,30)
		cam.queue_free()
	await Kit.close(self,m)
