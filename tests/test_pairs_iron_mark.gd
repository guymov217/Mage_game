extends "res://tests/thread_kit.gd"
const ID := "iron_mark"
const ORDER := "shadow+metal"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await thread_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func _nail(m: DuelMatch,f: Fighter,at: Vector3,d: Vector3,metal: bool) -> SolidPieces.Piece:
	return m.court.solid.spawn({"school":"metal" if metal else "earth","mat":"metal_needle" if metal else "stone_pebble",
		"form":"bolt","cast":732+f.slot,"size_m":0.091,"thick_m":0.057,"mass_kg":0.36,
		"g":0.0,"vel":d*11.2,"pos":at,"caster":f,"can_sever":false,"cubes":[VoxelShape.cube(Vector3.ZERO,0.08,Color.WHITE,0.37)]})


func test_even_own_iron_bends_but_stone_and_credit_do_not_change() -> void:
	var m := await duel()
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("magnetised")),"real plate marked"):
			var q: Dictionary = c.weights[f.get_instance_id()]
			var a: Vector3 = q.p.global_position-Vector3.RIGHT*1.86
			var iron := _nail(m,f,a,Vector3.BACK,true)
			var rock := _nail(m,f,a+UP*0.27,Vector3.BACK,false)
			var old := iron.vel
			var before := rock.vel
			await Kit.steps(self,11)
			t.check(notes.has("own_iron") and iron.vel.angle_to(old)>0.035,"the wearer's own iron curves")
			t.check(iron.caster==f and absf(iron.vel.length()-old.length())<0.12,"no credit theft or speed gain")
			t.check(rock.vel.angle_to(before)<0.012,"ordinary stone stays on its line")
			c.felt("lightning",q.p.global_position,0.51,1.0,a)
			t.check(c.weights.is_empty() and notes.has("scrambled"),"lightning destroys the hidden magnet")
	await Kit.close(self,m)


func test_a_bare_target_only_feels_the_wisp() -> void:
	var m := await duel()
	await lane(m,6.0,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("no_iron")),"no hidden mark without iron")
		await Kit.steps(self,8)
		t.check(hits.size()==1 and not notes.has("magnetised"),"one touch still lands")
	await Kit.close(self,m)
