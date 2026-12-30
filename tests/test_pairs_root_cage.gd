extends "res://tests/dark_floor_kit.gd"
const ID := "root_cage"
const ORDER := "arcane+nature"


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
		t.eq(offer.call(),"nova","close rush")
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


func _gap_clear(c: Node,centre: Vector3,d: Vector3) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.204
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.transform = Transform3D(Basis.IDENTITY,centre+d*Tuning.f("combo.arcane_nature.cage_m"))
	return c.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()


func test_gaps_pass_actual_beam_rays_but_the_body_needs_a_missing_bar() -> void:
	var m := await duel()
	# The south column is at (3.0, 3.5), radius 0.32. Leave room for
	# the full 1.26 m ring and its half-width after the actual shove.
	await lane(m,6.21,5.93)
	var f := m.wizard(1).f
	var initial := foot_of(f)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bars")),"one paid straight-bar cage"):
			await Kit.steps(self,HZ/3)
			print("ROOT_RING centre=",notes.centre," bars=",notes.bars," hits=",hits.size())
			t.check(notes.bars==Tuning.i("combo.arcane_nature.bars") and hits.size()==1,"each bar exists, no separate pinning wound")
			t.check(initial.distance_to(notes.centre)>0.012 and c.flat_gap(f,notes.centre)<0.73,"centred after the shove")
			var a: Vector3 = notes.centre+UP*1.1
			var s: Dictionary = c.stand.trees[0]
			var d := a.direction_to(s.at+UP*1.1)
			var through := SpellPhysics.beam_contact(a,a+c.flat_aim()*2.1,f)
			var into := SpellPhysics.beam_contact(a,a+d*2.1,f)
			t.check(through.is_empty() or through.at.distance_to(a)>1.69,"a ray passes through an actual gap")
			t.check(into.get("collider")==s.body and not _gap_clear(c,a,c.flat_aim()),"wood arrests a shot and the body is wider than a gap")
			pairs_of(m).touch("blades","cut",s.at+UP*0.94)
			await Kit.steps(self,4)
			t.check(notes.has("cut") and c.stand.trees.size()==notes.bars-1 and _gap_clear(c,a,d),"one bar missing is a body-sized passage")
			t.check(not c.stand.cover.done,"remaining bars share the same live wall slot")
	await Kit.close(self,m)


func test_blunt_impact_and_fire_physically_remove_different_bars() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bars")),"live stand"):
			await Kit.steps(self,HZ/3)
			var count: int = c.stand.trees.size()
			if t.check(count>6,"independent posts"):
				var first: Dictionary = c.stand.trees[0]
				var far: Dictionary = c.stand.trees[count/2]
				first.body.struck(first.at+UP*0.93,47.0,Vector3.RIGHT)
				await Kit.steps(self,4)
				t.check(c.stand.trees.size()==count-1 and is_instance_valid(far.body),"a real blunt blow opens one post")
				pairs_of(m).touch("fire","blunt",far.at+UP*0.71)
				await Kit.steps(self,4)
				t.check(notes.has("burnt") and not c.stand.trees.has(far) and not c.stand.trees.is_empty(),"fire burns a local opening")
	await Kit.close(self,m)


func test_space_intercepts_the_force_before_any_wood_exists() -> void:
	var m := await duel()
	await lane(m,7.22,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"real flying force"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("space","blunt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("swallowed") and not notes.has("bar") and hits.is_empty(),"no wood or injury from a swallowed bolt")
	await Kit.close(self,m)


func test_existing_immunity_allows_force_but_no_enclosure() -> void:
	var m := await duel()
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,2.93),"earlier claim")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("pressure") and hits.size()==1 and not notes.has("bar"),"impact alone when the target resists control")
	await Kit.close(self,m)


func test_a_turned_paid_bolt_cannot_keep_a_stale_root_callback() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a real root projectile"):
		var notes: Dictionary = c.told
		var piece: SolidPieces.Piece = c.thrown.front()
		var prior := piece.on_contact
		var reached := []
		# Change the owner at its real first contact. Leave collision
		# data and trajectory alone and run the original callback.
		piece.on_contact = func(p: SolidPieces.Piece,hit: Dictionary) -> void:
			if hit.get("first",false) and hit.get("fighter")==f:
				reached.append(p)
				p.caster = f
			prior.call(p,hit)
		await Kit.steps(self,HZ)
		t.check(not reached.is_empty() and reached[0]==piece,"the actual paid Bolt reached the rival")
		t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("bars"),"no wound or cage credited to a stale owner")
		# The observer captured reached, which holds this piece. Restore
		# the original callback before the room releases its objects.
		piece.on_contact = prior
		reached.clear()
	await Kit.close(self,m)
