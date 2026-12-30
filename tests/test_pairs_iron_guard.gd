extends "res://tests/clutter_kit.gd"
const ID := "iron_guard"
const ORDER := "animation+metal"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await _moving(ID,ORDER)



const Suit := preload("res://scripts/duel/pairs/iron_guard.gd")


func _dish(court: Courtyard,a: Vector3,d: Vector3) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.18,0.21,0.21)
	# Iron Guard can lift iron at either side. Do not place the second
	# rigid plate in the flight path or at the proposed wall centre.
	var spot := (a+d*0.39-d.cross(UP)*0.82).slide(UP)+UP*0.105
	var b := Breakable.make(court,"ac_low_wall","iron",spot,0.0,box,Vector3.ZERO,[],{},false,0.31)
	b.has_chunk_model = false
	return b


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	await super(m,gap,z)
	for i in 2:
		var a := m.wizard(i).f.torso.global_position
		var d := (m.wizard(1-i).f.torso.global_position-a).slide(UP).normalized()
		_dish(m.court,a,d)
		if i==1 and d.dot(Vector3.LEFT)<0.94:
			_dish(m.court,a,Vector3.LEFT)
	await Kit.steps(self,3)


func room(key: String) -> CreatureDirector:
	var d := await super(key)
	var a := d.wizard.f.torso.global_position
	var axis: Vector3 = (d.active[0].pos()-a).slide(UP).normalized()
	_dish(d.yard,a,axis)
	await Kit.steps(self,3)
	return d


func coat_in_room(d: CreatureDirector,a: Creature,symbols: Array,first_tick := false) -> Node:
	if symbols!=BOOK[ID]:
		return await super(d,a,symbols,first_tick)
	# Use the exact live grid receipt already required by the crowded-hand proof.
	var offer := Suit.stock(d.yard,d.wizard.f.torso.global_position)
	if not t.check(not offer.is_empty(),"visible iron before the cloak"):
		return null
	var c := await super(d,a,symbols,true)
	if is_instance_valid(c):
		t.check(c.told.get("suit")==offer.id and c.told.has("lifted"),"the paid sleeve took its original plate, got "+str(c.told.keys()))
	return c


func _guard_pass(case_: String) -> void:
	var opts := {"wands":[0,2 if case_=="wand" else 0],"foe":"still"}
	# Raise is a lab/story ending. Keep the same paid stroke and the full roster.
	var m := await lab_match(BOOK[ID],opts) if case_=="full" else await duel(opts)
	await lane(m,5.94,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	f.set_armor_pieces([] if case_ in ["wood","wand"] else ["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var stock := Suit.stock(m.court,me.torso.global_position)
	if case_=="full":
		for i: int in Tuning.i("duel.max_summons"):
			var dummy := Node.new()
			dummy.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(dummy)
	elif case_=="empty":
		for b: Breakable in Breakable.all.duplicate():
			if is_instance_valid(b) and b.kind=="iron" and m.court.is_ancestor_of(b) and not b.masonry:
				b.away()
		await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var shoves := []
	if case_ in ["wood","wand"]:
		t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"grip tested on a robe")
		Knockback.current.pushed.connect(func(who: Fighter,info: Dictionary):
			if who==f:
				shoves.append(info))
	var form := "raise" if case_=="full" else "bolt"
	var aim := foot_of(f)-Vector3(1.6,0,0.8) if form=="raise" else f.torso.global_position
	var c := await cast_pair(m,BOOK[ID],form,aim,0.23,1)
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if case_ in ["empty","full"]:
			await Kit.steps(self,HZ)
			t.check(notes.has("no_prop") and not notes.has("suit") and hits.is_empty(),"no substitute attack")
			if case_=="full":
				t.check(notes.has("full") and _slots(m,0)==Tuning.i("duel.max_summons") and is_instance_valid(stock.body),"no eviction or wasted armour")
		elif case_=="wood":
			await Kit.steps(self,HZ)
			t.check(notes.has("suit") and hits.size()==1 and not notes.has("magnet"),"wood never receives a magnetic grip")
			var arc: Array = notes.get("redirect",[])
			if t.check(arc.size()==3 and hits.size()==1 and notes.get("shoulder")==hits[0].part.get_instance_id(),"one shoulder check on the struck limb"):
				var actual := 0
				for info: Dictionary in shoves:
					if info.at.is_equal_approx(arc[2]) and info.dir.slide(UP).normalized().dot(arc[1])>0.99 and float(info.dv)>0.0:
						actual += 1
				t.check(actual==1 and arc[0].dot(arc[1])>0.5 and arc[0].dot(arc[1])<0.95,"one measured angled recoil without an extra impact")
		elif t.check(await until(HZ*2,func():return notes.has("magnet")),"real worn iron attracts the returning fist"):
			var id := f.get_instance_id()
			if t.check(is_instance_valid(c) and c.gloves.has(id),"one brief tug"):
				var q: Dictionary = c.gloves[id]
				t.check(notes.suit==stock.id and _slots(m,0)==0,"the actual gauntlet passed with no summon slot")
				if case_=="spark":
					c.spark(q.rear+UP*0.07,0.41)
					t.check(notes.has("discharged") and c.gloves.is_empty(),"lightning opens the fist")
				elif case_=="replace":
					var original: Dictionary = q.fitting
					f.set_armor_pieces([])
					f.set_armor_pieces(["lorica","manica","greaves"])
					var next: Dictionary = c._fitting(f)
					t.check(next.get("part")==q.part and not is_same(original,next.get("fitting")),"the same body part has a new, independent plate")
					await Kit.steps(self,3)
					t.check(c.gloves.is_empty(),"a replacement cannot inherit the old pull")
				elif case_=="strip":
					f.set_armor_pieces([])
					await Kit.steps(self,3)
					t.check(c.gloves.is_empty(),"tug follows the actual armour")
				else:
					var wand := m.wizard(1).held_wand()
					await Kit.steps(self,4)
					t.check(q.left<float(c.cfg.pull_mps) and wand.holder==f and q.fitting==wand and not notes.has("shoulder"),"only the actual iron grip moves without a forced drop")
				await Kit.steps(self,HZ)
				t.eq(hits.size(),1,"no phantom second sweep")
	await Kit.close(self,m)


func test_iron_grip_and_no_armour() -> void:
	await _guard_pass("wand")


func test_wood_does_not_pull() -> void:
	await _guard_pass("wood")


func test_lightning_neutralises_the_grip() -> void:
	await _guard_pass("spark")


func test_live_plates_only() -> void:
	await _guard_pass("strip")


func test_no_spare_slot_for_raise() -> void:
	await _guard_pass("full")


func test_no_substitute_for_iron() -> void:
	await _guard_pass("empty")


func test_the_same_armour_model_is_not_the_original_fitting() -> void:
	await _guard_pass("replace")
