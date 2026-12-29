extends "res://tests/aperture_kit.gd"
const ID := "hopvine"
const ORDER := "size+life"


func _long(m: DuelMatch) -> Node:
	await lane(m, 7.5, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("coil")), "one grown coil " + str(marks)):
			return c
	return null


func _free(f: Fighter) -> void:
	for key in [&"ball_chain_owner", &"psychic_step", &"shackle_boot"]:
		t.check(not f.has_meta(key), "removed " + String(key))


func test_hop_is_an_impulse_and_dash_recovers() -> void:
	var m := await duel()
	var w := m.wizard(1)
	var f := w.f
	var dash := DuelDodge.of_fighter(f)
	var c := await _long(m)
	if c != null:
		var marks: Dictionary = c.told
		t.check(not dash.dodge(Vector3.RIGHT) and not w.jump(), "no dash or free jump")
		var first := f.torso.global_position
		var high := 0.0
		var along := 0.0
		for i in HZ/2:
			w.move_world = Vector3.BACK
			var drive := w.drive_input()
			t.check(Vector2(drive.mx, drive.mz).is_zero_approx() and w.move_world == Vector3.BACK, "ordinary walk suppressed, intent intact")
			await Kit.steps(self,1)
			var diff := f.torso.global_position - first
			high = maxf(high,diff.y)
			along = maxf(along,diff.z)
		w.move_world = Vector3.ZERO
		print("HOP rise=",high," travel=",along," marks=",marks.keys())
		t.check(marks.has("hopped") and high > 0.04 and along > 0.35, "the body rises and travels across the lane")
		t.check(await until(2*HZ,func(): return dash.can_dash()), "dash returns")
		_free(f)
		t.check(not marks.has("toppled"), "own push never trips the knot")
	await Kit.close(self,m)


func test_close_and_reversed_are_single_foot() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 7.5 if back else 1.84, 5.0)
		var f := m.wizard(1).f
		var c := await small_cast(m,ID,f.torso.global_position) if back else await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ,func(): return marks.has("trip")), "a single ankle " + str(back)):
				t.check(c.reverse == back and c.knots[f.get_instance_id()].limbs.size()==1 and not marks.has("coil"),"sprout")
				t.check(not f.has_meta(&"ball_chain_owner"), "no dash lock")
				await Kit.steps(self,HZ/2)
				_free(f)
		await Kit.close(self,m)


func test_break_or_retire() -> void:
	for how in ["burned","cut","retire","toppled"]:
		var m := await duel()
		var f := m.wizard(1).f
		var c := await _long(m)
		if c != null:
			await Kit.steps(self,8)
			var at: Vector3 = f.by_name.shinL.global_position
			var u := pairs_of(m)
			u.touch("earth","blunt",at,10000.0)
			u.touch("blades","blunt",at)
			u.touch("metal","cut",at+UP*3.0)
			t.check(c.knots.size()==1, "neither blunt nor distant contact cuts")
			var marks: Dictionary = c.told
			match how:
				"burned","cut":
					var shot := SpellPhysics.bolt({"cast":991, "school":"fire" if how=="burned" else "blades",
						"from":at+Vector3.BACK*1.6, "to":at, "caster":m.wizard(0).f, "draw":false,
						"speed":24.0, "J":9.0})
					var contacts := []
					m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
						if piece == shot and hit.get("fighter")==f:
							contacts.append(piece.kind))
					t.check(await until(HZ/3,func():return not contacts.is_empty()), "real counter hits the bound body")
					if how=="cut":
						t.check("cut" in contacts,"edge channel")
				"retire": c.retire()
				"toppled":
					Knockback.push_only(f,Knockback.body_mass(f)*0.42,Vector3.BACK,f.torso.global_position,"air")
					await Kit.steps(self,2)
					t.eq(f.state,"down","a later shove tips him")
			_free(f)
			t.check(how=="retire" or marks.has(how),how)
			if is_instance_valid(c):
				t.check(c.knots.is_empty(), "no geometry remains attached")
		await Kit.close(self,m)


func test_sustained_ray_and_immunity() -> void:
	for immune in [false,true]:
		var m := await duel()
		await lane(m,7.5,5.0)
		var f := m.wizard(1).f
		if immune:
			t.check(RuneTrap.claim_control(f,5.0),"prior control")
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
		if windy_paid(c,ID,"beam"):
			var marks: Dictionary = c.told
			await Kit.steps(self,HZ/2)
			t.check(is_instance_valid(c) and c.held >= 0.45 and not c.jet.is_empty(), "held through multiple reads")
			t.eq(hits.size(),1,"one contact")
			t.eq(marks.has("coil"),not immune,"one claim, respects immunity")
			if immune:
				_free(f)
			m.court.caster.unpress(m.court.caster.wand_hand())
			await Kit.steps(self,2*HZ)
			_free(f)
		await Kit.close(self,m)


func test_one_friendly_cut() -> void:
	var m := await duel()
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	f.set_meta(&"duel_side",0)
	f.set_meta(&"duel_players",4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		f.torso.bleed = 1.35
		f.by_name.shinL.bleed = 2.2
		t.check(await until(HZ,func():return marks.has("stitched")), "paid friendly stitch")
		t.check(f.torso.bleed==0.0 and f.by_name.shinL.bleed>0.0 and not marks.has("pressure"), "one nearest cut only")
		_free(f)
	await Kit.close(self,m)
