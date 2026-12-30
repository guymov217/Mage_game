extends "res://tests/dark_floor_kit.gd"
const ID := "heavy_head"
const ORDER := "psychic+gravity"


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
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.facing = -PI*0.5
		t.eq(offer.call(),"","avoid spending on an averted face")
		foe.facing = PI*0.5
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func test_paid_brow_weight_changes_one_mass_and_not_raw_mouse_pitch() -> void:
	var m := await duel()
	await lane(m,6.11,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var before := f.head.mass
	var cam: MagisterCam = m.inputs[1].cam
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bowed")),"weight follows the actual injury"):
			t.check(hits.size()==1 and hits[0].part==f.head and notes.bowed==f.head,"one load on the correct brow")
			t.check(is_equal_approx(f.head.mass,before*Tuning.f("combo.heavy_head.mult")),"real mass")
			var pitch := cam.pitch
			await Kit.steps(self,HZ/6)
			t.check(is_equal_approx(cam.pitch,pitch),"no raw input drift")
			var down := cam.look_dir()
			t.check(is_equal_approx(down.y,sin(pitch)) if c.quiet else down.y<sin(pitch)-0.006,"bounded drag with a reduced motion exception")
			cam.pitch += 0.21
			t.check(cam.look_dir().y>down.y+0.1,"a player can raise their gaze against the load")
			c.felt("levitation",f.head.global_position,0.51,1.0,f.head.global_position)
			t.check(is_equal_approx(f.head.mass,before) and not f.has_meta(&"ord_heavy_brow") and is_equal_approx(cam.look_dir().y,sin(cam.pitch)),"lifting restores mass and keeps the player's own new aim")
	await Kit.close(self,m)


func test_averted_eyes_and_a_clear_mind_cannot_be_weighed() -> void:
	for crown: bool in [false,true]:
		var m := await lab_match(BOOK["clear_mind"],{"pairs_both_seats":true,"foe":"still"})
		await lane(m,6.3,5.0)
		var f := m.wizard(0).f
		var opponent := m.wizard(1).f
		var towards := (opponent.torso.global_position-f.torso.global_position).slide(UP)
		aim_at(m,f.torso.global_position+(towards if crown else -towards))
		if crown:
			var block := {}
			await _counter_crown(m,block)
			t.check(block.ok,"the defending wizard paid for a Clear Mind hook")
		var before := f.head.mass
		var hits := gravity_hits(m,f,ORDER)
		await _rival_weight(m)
		var c := await _release_weight(m)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and (not crown or f.has_meta(&"ord_clear_mind")) and not notes.has("pressure") and not notes.has("bowed") and is_equal_approx(f.head.mass,before),"aversion or clear mind stops brow contact")
		await Kit.close(self,m)


func test_sprint_after_the_warning_trips_once_and_drops_the_weight() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var before := f.head.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bowed")),"a real paid warning"):
			await Kit.steps(self,HZ/7)
			t.check(f.state=="stand" and not notes.has("tripped"),"stay upright at walking pace")
			f.control(1.0/HZ,{"sprint":true,"mz":1.0})
			t.check(await until(HZ/6,func():return notes.has("tripped")),"forward sprint takes the risk")
			t.check(f.state=="down" and f.down_timer<=0.40 and is_equal_approx(f.head.mass,before) and not f.has_meta(&"ord_heavy_brow"),"one short fall releases the load immediately")
	await Kit.close(self,m)


func test_removing_the_cast_preserves_a_later_independent_load() -> void:
	var m := await duel()
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var before := f.head.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bowed")),"brow paid"):
			f.head.mass += 0.23
			c.retire()
			t.check(not f.has_meta(&"ord_heavy_brow") and is_equal_approx(f.head.mass,before+0.23),"only this spell's kilograms were removed")
	await Kit.close(self,m)


# SchoolPicker gives the student the pair's endings. The opponent
# keeps the ordinary duel forms, including Bolt. Both draw exactly once.
func _rival_weight(m: DuelMatch) -> void:
	var pen: Caster = m.casters[1]
	var hand: CasterInput = m.inputs[1]
	pen.symbols = BOOK[ID].duplicate()
	pen.pool.mana = Tuning.f("mana.max")
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	var before := pen.events.size()
	var path := pair_stroke(m,BOOK[ID],"bolt",0.23,0,1)
	await get_tree().physics_frame
	await draw_wall_grid([hand],[path])
	t.check(_grid_receipt(hand,path,BOOK[ID],12,before,"bolt") and hand.charged(),"one paid live Heavy Head held by the rival")


func _release_weight(m: DuelMatch) -> Node:
	var hand: CasterInput = m.inputs[1]
	if not hand.charged():
		return null
	var ev: CastEvent = m.casters[1].last_event
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	hand.press(hand.wand_hand())
	hand.unpress(hand.wand_hand())
	await get_tree().physics_frame
	var actor: Node = pairs_of(m).last
	return actor if is_instance_valid(actor) and actor.ev==ev and actor.source==m.wizard(1).f and actor.home.room.spent(ev) else null


func _counter_crown(m: DuelMatch, receipt: Dictionary) -> void:
	var pen: Caster = m.casters[0]
	var hand: CasterInput = m.inputs[0]
	var defender := m.wizard(0).f
	pen.pool.mana = Tuning.f("mana.max")
	t.check(pen.symbols==BOOK["clear_mind"] and pen.form_allowed("imbue"),"the student's real book permits this Imbue")
	aim_at(m,m.wizard(1).f.torso.global_position)
	var path := pair_stroke(m,BOOK["clear_mind"],"imbue",0.23,0,0)
	receipt.release_tick = _wall_release_tick(path)
	var begin := pen.events.size()
	await get_tree().physics_frame
	await draw_wall_grid([hand],[path])
	var exact := _grid_receipt(hand,path,BOOK["clear_mind"],first_hand,begin,"imbue")
	t.check(exact,"one paid Clear Mind on the student's first live stroke")
	var guard: Node = defender.get_meta(&"ord_clear_mind") if defender.has_meta(&"ord_clear_mind") else null
	var paid := pen.events.slice(begin).filter(func(e: CastEvent): return e.mana_before>e.mana_after or e.blood_debt>0.0)
	receipt.ok = windy_paid(guard,"clear_mind","imbue") and exact and guard==pairs_of(m).last and paid.size()==1 and paid[0]==guard.ev and guard.ev.stroke==hand.last_stroke and guard.source==defender and guard.ev.caster==m.wizard(0) and guard.home.room.spent(guard.ev)
	receipt.done = true


func test_the_load_cannot_follow_a_different_camera_or_survive_a_clear_mind() -> void:
	var m := await lab_match(BOOK["clear_mind"],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,6.04,5.0)
	var f := m.wizard(0).f
	var before := f.head.mass
	var hits := gravity_hits(m,f,ORDER)
	await _rival_weight(m)
	if not t.check(m.inputs[1].charged(),"the rival holds the paid Bolt"):
		await Kit.close(self,m)
		return
	# Draw the defense before the brow is hit. Release its real hook
	# during the load, while the cameras still belong to their own seats.
	var receipt := {"done":false,"ok":false,"released":false}
	_counter_crown(m,receipt)
	await Kit.steps(self,maxi(6,int(receipt.release_tick)-68))
	var c := await _release_weight(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		receipt.notes = notes
		var weak: WeakRef = weakref(c)
		var free := Vector3.FORWARD
		pairs_of(m).said.connect(func(actor: Node, tag: String):
			if tag=="crown" and actor.source==f:
				var load_cast: Node = weak.get_ref()
				receipt.released = is_instance_valid(load_cast) and f.has_meta(&"ord_clear_mind") and f.get_meta(&"ord_clear_mind")==actor and load_cast.low_gaze(m.inputs[0].cam,f,free)==free)
		if t.check(await until(HZ,func():return notes.has("bowed")),"paid load on the student"):
			t.check(hits.size()==1 and hits[0].part==f.head and notes.bowed==f.head and f.head.mass>before and not f.has_meta(&"ord_clear_mind"),"the hit reached this brow first")
			t.check(is_instance_valid(c) and c.low_gaze(m.inputs[1].cam,f,free)==free,"the rival camera cannot borrow the student effect")
	t.check(await until(2*HZ,func():return receipt.done) and receipt.ok and receipt.released,"one paid Clear Mind ends the cue on arrival")
	await Kit.steps(self,3)
	t.check(not f.has_meta(&"ord_heavy_brow") and is_equal_approx(f.head.mass,before) and not receipt.get("notes",{}).has("tripped"),"mass and trip risk released together")
	await Kit.close(self,m)
