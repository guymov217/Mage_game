extends "res://tests/dark_floor_kit.gd"
const ID := "leapfrog"
const ORDER := "beasts+water"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("bite") and notes.bite.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	await aperture_bot(ORDER)


func test_a_wet_landing_doubles_one_hop_and_spreads_the_pool() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.74,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("doubled")),"the beam primes a real wet landing"):
			t.check(notes.has("spring") and pairs_of(m).soaked(notes.spring),"the spring is supported by water")
			t.check(is_equal_approx(notes.doubled,Tuning.f("combo.leapfrog.hop_m")*2.0),"double stride")
			t.check(pairs_of(m).water_floor.pools.size()>=2,"landing spread the original pool")
			t.check(await until(HZ,func():return notes.has("shove")),"the longer stride reaches the rival")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_apex_freeze_drops_straight_onto_a_real_sheet() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.47,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"a frog at the wand"):
		var notes: Dictionary = c.told
		var pet: Node3D = c.pets[0]
		var apex := func() -> bool:
			return is_instance_valid(pet) and not pet.hop.is_empty() and c.age-float(pet.hop.t)>float(pet.hop.span)*0.46
		if t.check(await until(HZ,apex),"catch a real airborne frog"):
			var a := pet.global_position
			t.check(a.y>0.67,"the frog has actually left the floor")
			pairs_of(m).touch("ice","cold",a+UP*0.28)
			t.check(pet.frozen and pet.hop.is_empty(),"no forward spring in ice")
			if t.check(await until(HZ,func():return notes.has("freezing")),"landed as ice"):
				t.check((a-(notes.freezing as Vector3)).slide(UP).length()<0.04 and c.pets.is_empty(),"drops vertically and releases slot")
				t.check(c.ice!=null and not c.ice.cells.is_empty() and not notes.has("pressure"),"ice on the missed landing, no remote bite")
	await Kit.close(self,m)


func test_a_three_frog_fan_never_reserves_a_third_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.47,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		var peak := 0
		for i: int in HZ*2:
			var n := 0
			for v: Node in m.court.get_children():
				if v.get_meta(&"raised_by",-1)==m.wizard(0).f.get_instance_id():
					n += 1
			peak = maxi(peak,n)
			await Kit.steps(self,1)
		t.check(peak==2 and peak<=Tuning.i("duel.max_summons") and notes.get("launched",0)==3,"the queued fan waits its turn")
		t.check(hits.size()==1 and hits[0].h.wet>0.0 and notes.get("shove",0.0)>0.0,"one wet paid shove on this body")
		t.check(notes.has("puddle") and pairs_of(m).soaked(notes.puddle),"new persistent splash")
	await Kit.close(self,m)


func test_guard_waits_outside_its_radius_and_ignores_fire_until_banished() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.83,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f))
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"a seated guard"):
		var pet: Node3D = c.pets[0]
		var a := pet.global_position
		var health: float = pet.hp
		pairs_of(m).touch("fire","burn",a+UP*0.26)
		await Kit.steps(self,ceili((Tuning.f("combo.beasts.bite_time")+0.12)*HZ))
		t.check(is_instance_valid(pet) and pet.global_position.distance_to(a)<0.02 and pet.hp==health and c.told.has("doused"),"a soaked guard waits longer than a running Bolt")
		if is_instance_valid(pet):
			f.teleport(a+Vector3.RIGHT*4.96,true)
			t.check(await until(HZ/2,func():return c.told.has("hop")),"guard springs on approach")
			pairs_of(m).touch("psychic","bolt",pet.global_position+UP*0.28)
			t.check(c.told.has("scared") and c.pets.is_empty() and not pet.has_meta(&"raised_by"),"repelled before impact")
	await Kit.close(self,m)
