extends "res://tests/shade_kit.gd"
const ID := "fog_troupe"
const ORDER := "illusion+shadow"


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
	await shade_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await moving_lens(ID,ORDER)


func test_only_the_swept_wisp_pays_and_a_gust_exposes_the_three_walkers() -> void:
	var m := await duel()
	await lane(m,6.34,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.thrown.size()==1 and c.masks.size()==3 and notes.get("lenses")==4,"one physical flight and three projections")
		if t.check(await until(HZ,func():return notes.has("copies")),"one true smoke bank blooms"):
			var centre: Vector3 = c.fog.at
			var image: Node3D = c.projections[0]
			var start := image.global_position
			await Kit.steps(self,11)
			t.check(hits.size()==1 and notes.copies==3 and c.obscures(centre+Vector3.LEFT,centre+Vector3.RIGHT),"a paid strike and one real sightline")
			t.check(image.global_position.distance_to(start)>0.02,"the silhouettes are in motion")
			for copy: Node3D in c.projections:
				t.check(copy._caster==m.wizard(0).f and copy.scale==Vector3.ONE and not is_instance_valid(copy._light),"owner at actual scale, no emitter")
				t.check(copy.find_children("*","CollisionObject3D",true,false).is_empty(),"no collision on a false body")
			pairs_of(m).touch("air","bolt",centre)
			t.check(notes.has("scattered") and c.fog.is_empty() and c.projections.is_empty() and not c.obscures(centre+Vector3.LEFT,centre+Vector3.RIGHT),"wind removes the silhouettes and the sight barrier")
	await Kit.close(self,m)


func test_light_reveals_the_true_coat_without_spending_an_attack() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.42,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.projections.size()==3,"three silent counterfeits"):
		pairs_of(m).touch("light","flash",c.fog.at)
		t.check(c.projections.is_empty() and c.fog.is_empty() and c.coat>0.0 and c.struck.is_empty(),"Light lifts deception only")
	await Kit.close(self,m)


func test_all_three_walkers_copy_the_worn_kit_and_remain_inside_real_smoke() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var owner := m.wizard(0)
	var target := m.wizard(1)
	var worn: GeometryInstance3D = owner.hat.mi
	var original := worn.cast_shadow
	var c := await cast_pair(m,BOOK[ID],"bolt",target.f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("copies",0)==3),"a paid puff and three moving shapes"):
			var centre: Vector3 = c.fog.at
			var r := float(c.fog.r)
			t.check(preload("res://scripts/duel/pairs/cloud_circuit.gd")._inside(c,[c],[],centre),"conducts inside the physical fog")
			t.check(preload("res://scripts/duel/pairs/dark_plot.gd")._screened(c,centre,centre+UP*0.15),"the puff screens passing light")
			for i in 2:
				t.eq(c.projections.size(),3,"three separate walkers")
				for image: Node3D in c.projections:
					assert_silent_appearance(image,owner,target)
					t.check(image.global_position.distance_to(centre)<r,"the same smoke surrounds the walker")
				t.eq(worn.cast_shadow,original,"no borrowed shadow in the caster-first order")
				await Kit.steps(self,3)
			pairs_of(m).touch("air","bolt",centre)
			t.check(c.projections.is_empty() and not c.obscures(centre,centre+UP*0.15),"all silhouettes and the real cover disperse together")
	await Kit.close(self,m)
