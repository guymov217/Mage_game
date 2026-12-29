extends "res://tests/thread_kit.gd"
const ID := "iron_soot"
const ORDER := "metal+shadow"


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


func test_follows_the_original_iron_and_wind_cannot_remove_it() -> void:
	for remove: String in ["light","shed","magnet"]:
		var m := await duel()
		await lane(m,5.4,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica","manica"])
		await Kit.steps(self,4)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("shroud")),"filings bind iron"):
				var current: Dictionary = c.shrouds
				var q: Dictionary = current[f.get_instance_id()]
				var old: Vector3 = q.at
				f.teleport(foot_of(f)+Vector3.BACK*1.26,true)
				await Kit.steps(self,5)
				t.check(q.at.distance_to(old)>0.65 and q.at.distance_to(q.p.global_position)<0.21,"carried by the live plate")
				const Dust := preload("res://scripts/duel/pairs/cloud_circuit.gd")
				t.check(Dust._inside(c,[c],[],q.at),"dust on the moving plate conducts")
				c.felt("air",q.at,1.0,1.0,old)
				t.check(c.hides_trace(m.wizard(0),m.wizard(1)),"air cannot strip magnetic soot")
				if remove=="shed":
					f.set_armor_pieces([])
				else:
					c.felt("light" if remove=="light" else "metal",q.at,0.27,1.0,old)
				await Kit.steps(self,3)
				t.check(notes.has("clean") and not current.has(f.get_instance_id()),"the original attachment is gone")
		await Kit.close(self,m)


func test_no_armour_no_personal_blind_even_when_the_slug_lodges() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("pressure")),"real metal impact")
		await Kit.steps(self,8)
		t.check(not notes.has("shroud") and not notes.has("soot_blind"),"a new slug is not worn iron")
	await Kit.close(self,m)
