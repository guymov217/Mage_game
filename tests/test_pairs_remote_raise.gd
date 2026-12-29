extends "res://tests/mouth_kit.gd"
const ID := "remote_raise"
const ORDER := "space+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_move_before_the_chime() -> void:
	await mouth_warning(ID,ORDER)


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
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func _distant_arm(m: DuelMatch,spot: Vector3) -> VoxelPart:
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.forearmL
	var keep := PackedInt32Array()
	for i: int in p.fx.size():
		if p.alive[i] and p.fy[i]<=3:
			keep.append(i)
	f.sever(p,{"removed":[],"severed":[]},keep,true)
	p.freeze = true
	p.global_position = spot+UP*0.26
	return p


func test_a_bare_exit_has_a_directional_arrival_but_no_guard() -> void:
	var m := await duel()
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one exit"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not hits.is_empty()),"the clear exit shoves from the side"):
			var h: HitEvent = hits[0].h
			t.check(notes.has("bare") and not notes.has("stepped") and q.gate.passes==1,"the empty gate cannot invent a skeleton")
			t.check(h.velocity.normalized().dot(q.dir)>0.92,"impact comes from the mouth")
	await Kit.close(self,m)


func test_opposite_end_of_the_lane_supplies_a_single_physical_guard() -> void:
	var m := await duel()
	await lane(m,8.47,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var spot := me.torso.global_position+Vector3.BACK*1.86-UP*me.torso_y*me.S
	var arm := _distant_arm(m,spot)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.guards.size()==1,"the remote arm supplies a guard"):
		var body: CharacterBody3D = c.guards[0]
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		var entry := body.global_position
		t.check(body.has_meta(&"raised_by") and arm.has_meta(&"ord_remote_bone") and entry.distance_to(q.exit)>4.2,"one real slot and a distant source")
		if t.check(await until(HZ,func():return notes.has("stepped")),"travels after the chime"):
			t.check(c.guards[0]==body and body.global_position.distance_to(entry)>4.1 and q.gate.passes==1,"the same physical body crosses once")
			t.check(arm.has_meta(&"ossuary_spent") and not arm.has_meta(&"ord_remote_bone"),"stock spent exactly on crossing")
			pairs_of(m).touch("life","bolt",body.global_position+UP*0.27)
			t.check(not body.has_meta(&"raised_by") and c.guards.is_empty(),"Life frees the slot after arrival")
	await Kit.close(self,m)


func test_close_the_exit_or_burn_the_entry_before_the_pass() -> void:
	for spell: String in ["arcane","fire"]:
		var m := await duel()
		await lane(m,8.1,5.0)
		var me := m.wizard(0).f
		var f := m.wizard(1).f
		var arm := _distant_arm(m,me.torso.global_position+Vector3.BACK*1.79-UP*me.torso_y*me.S)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.guards.size()==1,"a source was found"):
			var q: Dictionary = c.marks[0]
			var notes: Dictionary = c.told
			pairs_of(m).touch(spell,"bolt",q.exit if spell=="arcane" else arm.global_position)
			t.check(c.guards.is_empty() and not arm.has_meta(&"ord_remote_bone"),"early cancellation frees the source and the slot")
			await Kit.steps(self,HZ)
			t.check(not notes.has("stepped") and not arm.has_meta(&"ossuary_spent"),"no hidden second attempt")
			if spell=="arcane":
				t.check(q.gate.passes==0 and not notes.has("paid_off"),"closed before arrival")
		await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("arrival")),"a living creature receives the mouth shove"):
			t.check(notes.arrival.fighter==a and notes.pressure==id,"pressure follows the same creature")
	await shut(d)


# Record the wall's own first contact while the struck voxel still exists.
func cast_pair(m: DuelMatch, symbols: Array, ending: String, at: Vector3, size := 0.23, wait := 6) -> Node:
	var actor := await super(m,symbols,ending,at,size,wait)
	if ending=="wall" and is_instance_valid(actor):
		var foe := m.wizard(1).f
		actor.body_affected.connect(func(body: Fighter):
			if body!=foe:
				return
			var receipt: Array = actor._last_surface.get(body.get_instance_id(),[])
			if t.check(receipt.size()>=2,"portal wall owns a physical surface"):
				var part: VoxelPart = receipt[0]
				var spot: Vector3 = receipt[1]
				t.check(part.fighter==foe and not part.voxels_within(part.to_local(spot),0.002,1).is_empty(),"the fingers touch a living voxel on the struck limb"))
	return actor
