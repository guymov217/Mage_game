extends "res://tests/measure_kit.gd"
const ID := "pinweight"
const ORDER := "metal+size"
const Steel := preload("res://scripts/duel/pairs/pinweight_art.gd")


func test_all_wizard_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"eight steel endings")
	t.check(Pairs.table().get("size+metal",{}).get("script","") != Pairs.table()[ORDER].script,"the opposite order is separate")
	var profiles := []
	for form: String in Pairs.forms_of(BOOK[ID]):
		var shape := Steel.spool(form,0.146,Steel.HOT)
		var points := shape.map(func(cell: Array): return cell[0])
		t.check(not points.is_empty() and points not in profiles,form+" has its own steel profile")
		profiles.append(points)
	await forms_on_a_man([ID])


func test_all_creature_forms() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_rival_ward_and_bot() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await measure_bot(ORDER)


func _record(m: DuelMatch, f: Fighter) -> Array:
	var impacts := []
	m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, p: VoxelPart, res: Dictionary):
		if target == f and h.get_meta(&"pair","") == ORDER:
			impacts.append([p,res.get("injured_part",0),h.caster_id]))
	return impacts


func test_one_paid_spool_rides_and_releases_without_a_second_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.7,5.0)
	var f := m.wizard(1).f
	var before := Knockback.body_mass(f)
	var impacts := _record(m,f)
	var solid := m.court.solid
	var blows := solid.blows.size()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.eq(c.thrown.size(),1,"one physical launch"):
		var p: SolidPieces.Piece = c.thrown[0]
		var size := p.size_m
		var mass := p.mass_kg
		var marks: Dictionary = c.told
		t.check(p.state == SolidPieces.FLY and not p.cubes.is_empty() and p.mass_kg > 0.0,"actual steel in flight")
		t.check(not pairs_of(m).launch(c.ev),"same payment cannot launch twice")
		if t.check(await until(HZ,func(): return p.state==SolidPieces.LODGED),"confirmed attachment %s" % [marks.keys()]):
			var limb := p.part
			var pose := solid.world_xform(p)
			var local := p.local
			t.eq(impacts,[[limb,limb.get_instance_id(),0]],"the one wounded limb")
			t.check(marks.has("pinned") and limb.get_meta(&"measure_bulk",1.0)==0.5 and Knockback.body_mass(f)<before,"half-size victim")
			t.check(not RuneTrap.claim_control(f,0.2),"no overlapping control")
			await Kit.steps(self,12)
			var moved := solid.world_xform(p)
			var drawing := []
			c.paint(drawing)
			t.check(drawing.size() >= 28,"four visible measuring jaws on the live victim")
			t.check(p.part==limb and p.state==SolidPieces.LODGED and moved.is_equal_approx(limb.global_transform*local) and moved.origin.distance_to(pose.origin)>0.001,"same tip carried in the moving limb frame")
			t.check(p.size_m==size and p.mass_kg==mass and p.basis.is_equal_approx(p.basis.orthonormalized()),"iron never follows the scale")
			t.check(await until(2*HZ,func(): return marks.has("released")),"bounded escape")
			t.check(not f.has_meta(&"measure_owner") and is_equal_approx(before,Knockback.body_mass(f)) and p.part==null,"body restored and slug loose")
			t.check(not RuneTrap.claim_control(f,0.2),"immunity survives release")
			await Kit.steps(self,ceili((Tuning.f("defense.cc_immunity_s")+1.5)*HZ))
			t.check(RuneTrap.claim_control(f,0.1),"control becomes available again")
			t.check(p.hits==1 and impacts.size()==1 and solid.blows.size()==blows,"no second hit on release or landing")
	await Kit.close(self,m)


func test_reversed_size_and_both_counters() -> void:
	for mode in ["reverse","size","lightning","flight","retire","removed","caster","cooldown","death","immune","ally"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.7,5.0)
		var f := m.wizard(1).f
		var before := Knockback.body_mass(f)
		var impacts := _record(m,f)
		var c := await small_cast(m,ID,f.torso.global_position) if mode=="reverse" else await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),mode+" in flight"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			if mode=="cooldown":
				t.check(RuneTrap.claim_control(f,2.0),"existing shared control")
				await Kit.steps(self,HZ)
				t.check(impacts.size()==1 and notes.has("resisted") and not f.has_meta(&"measure_owner") and p.part==null,"a wound cannot stack pins")
			elif mode in ["flight","immune","ally"]:
				if mode=="flight":
					var initial := p.vel
					pairs_of(m).touch("lightning","bolt",p.pos)
					t.check(notes.has("deflected") and not p.vel.is_equal_approx(initial),"arc turns live iron")
				elif mode=="immune":
					f.untouchable = true
				else:
					f.set_meta(&"duel_side",0)
					f.set_meta(&"duel_players",4)
				await Kit.steps(self,HZ)
				t.check(impacts.is_empty() and not f.has_meta(&"measure_owner") and p.part==null,mode+" leaves no paid wound or control")
			elif t.check(await until(HZ,func(): return p.state==SolidPieces.LODGED),mode+" has a real wound"):
				if mode=="reverse":
					t.check(c.reverse and notes.has("grew") and not notes.has("pinned") and Knockback.body_mass(f)>before,"reversed second glyph makes the load negligible")
					t.check(float(p.part.get_meta(&"measure_bulk"))>1.0 and f.slow_timer<=0.0,"growth without a pin")
					await Kit.steps(self,2*HZ)
				elif mode=="retire":
					c.retire()
				elif mode=="removed":
					m.court.solid._fall_out(p,true)
				elif mode=="caster":
					m.wizard(0).f.die("wounds")
				elif mode=="death":
					f.die("wounds")
				else:
					pairs_of(m).touch(mode,"bolt",p.pos)
				await Kit.steps(self,3)
				t.check(not f.has_meta(&"measure_owner") and p.part==null and impacts.size()==1,mode+" releases once")
				if mode!="death":
					t.check(is_equal_approx(before,Knockback.body_mass(f)),mode+" unwinds only this mass")
		await Kit.close(self,m)


func test_same_flick_held_as_ray_then_interrupted() -> void:
	for form in ["bolt","beam"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.5,5.0)
		var f := m.wizard(1).f
		var impacts := _record(m,f)
		var ci := m.court.caster
		var commitments := []
		ci.hold_committed.connect(func(): commitments.append(true))
		var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
		if windy_paid(c,ID,form):
			t.eq(commitments.size(),int(form=="beam"),form+" live hold ring")
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func(): return marks.has("pinned")),form+" pins"):
				await Kit.steps(self,24)
				t.eq(impacts.size(),1,"one receipt even during feed")
				t.eq(c.sent>1,form=="beam","only held Ray feeds a train")
				if form=="beam":
					t.check(c.held>0 and c.ev.held_fn.is_valid() and c.ev.held_fn.call(),"still held by the caster")
					ci.unpress(ci.wand_hand())
					await Kit.steps(self,5)
					t.check(not f.has_meta(&"measure_owner") and m.court.solid.lodged_on(f).is_empty(),"interruption releases the press")
		await Kit.close(self,m)


func test_creature_coat_and_stray() -> void:
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_pin_tracks_the_animated_creature_and_restores_its_pose() -> void:
	var d := await room("alchemy_toad")
	d.caster.draw_then_aim = true
	var a: Creature = d.active[0]
	var skin := a.visual.scale
	var c := await cast_at(d,a,BOOK[ID])
	if t.check(_story_receipt(c,ID,"bolt"),"paid Pinweight Bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func(): return notes.has("pinned")),"pin attached"):
			await Kit.steps(self,5)
			t.check(a.has_meta(&"measure_owner") and a.visual.scale.x < skin.x,"pin survives animated poses, scale "+str(a.visual.scale))
			a.memory.summoner = d.caster.wizard.f.slot
			await Kit.steps(self,3)
			t.check(notes.has("released") and not a.has_meta(&"measure_owner") and not a.visual.has_meta(&"measure_pose_scale") and a.visual.scale.is_equal_approx(skin),"ally recovers its pose and load")
			a.memory.erase("summoner")
	await shut(d)
