extends "res://tests/conductor_kit.gd"
const ID := "sinker"
const ORDER := "metal+gravity"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _pit(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("pin") and notes.has("well")),"a real slug opened the well"):
			var at: Vector3 = notes.well
			var q: Dictionary = c.changes.values().front()
			var loaded: float = c.load_ratio(f)
			t.check(hits.size()==1 and q.piece in m.court.solid.lodged_on(f) and q.piece.part==q.p,"one hit, one physical slug")
			t.check(q.p==hits[0].part and q.weight>0.0 and q.piece.owner_id==c.get_instance_id() and q.piece.cast==c.cast_id,"the weight follows precisely the injured limb of this cast")
			match mode:
				"ting":
					c.spark(q.at,0.39)
					t.check(notes.has("knocked_free") and c.changes.is_empty() and c.load_ratio(f)<loaded,"dislodging the actual weight weakens the well")
				"plate":
					f.set_armor_pieces(["lorica","manica","greaves"])
					t.check(c.load_ratio(f)>loaded,"worn metal adds to the same live mass")
					f.set_armor_pieces([])
					t.check(is_equal_approx(c.load_ratio(f),loaded),"stripped cells no longer count")
				"lift":
					c.felt("levitation",at,0.35,1.0,c.ev.tip)
					t.check(notes.has("lifted_well") and c.wells.is_empty(),"levitation removes the field")
				"loose":
					var a := at+Vector3.BACK*1.44
					var p := m.court.solid.spawn({"mat":"metal_needle","school":"metal","pos":a,"size_m":0.13,"vel":Vector3.ZERO})
					p.state = SolidPieces.REST
					if t.check(await until(HZ/3,func():return notes.get("scrap")==p.id),"spent iron collected"):
						await Kit.steps(self,6)
						t.check(p.state==SolidPieces.LOOSE and p.vel.dot(a.direction_to(at))>0.0 and hits.size()==1,"real motion without rearming the shot")
				"foreign":
					var p := m.court.solid.spawn({"mat":"metal_needle","school":"metal","pos":at+Vector3.BACK*1.08,"size_m":0.13,"vel":Vector3.ZERO})
					p.state = SolidPieces.REST
					p.set_meta(&"water_globe",c)
					c._probe()
					t.check(not c.dust.has(p.id),"an existing water globe keeps its material")
					p.remove_meta(&"water_globe")
				"handoff":
					var p := m.court.solid.spawn({"mat":"metal_needle","school":"metal","pos":at+Vector3.BACK*1.08,"size_m":0.13,"vel":Vector3.ZERO})
					p.state = SolidPieces.REST
					c._probe()
					if t.check(c.dust.has(p.id),"the open well found the actual piece"):
						p.set_meta(&"ord_woken_prop",m.wizard(1))
						c._scrap(c.dust[p.id],1.0/HZ)
						t.check(not c.dust.has(p.id) and p.vel.is_zero_approx() and p.state==SolidPieces.REST,"an intervening claim ends the pull before any movement")
						p.remove_meta(&"ord_woken_prop")
						p.set_meta(&"catcher_return",RuneTrap.clock()+0.5)
						c._probe()
						t.check(not c.dust.has(p.id),"a newly returned piece keeps its grace")
						p.remove_meta(&"catcher_return")
						c._probe()
						t.check(c.dust.has(p.id),"the same free piece is eligible again")
				"pull":
					if t.check(await until(HZ,func():return notes.has("drag")),"loaded body receives a real tug"):
						var action: Dictionary = c.draws[f.get_instance_id()]
						await Kit.steps(self,HZ/2)
						t.check(action.gave>0.0 and action.gave<=Tuning.f("combo.max_push")+0.001 and hits.size()==1,"one bounded pull")
	await Kit.close(self,m)


func test_a_pin_has_real_weight() -> void:
	await _pit("ting")


func test_worn_iron_is_counted_live() -> void:
	await _pit("plate")


func test_levitation_unbinds_the_well() -> void:
	await _pit("lift")


func test_recovery_of_spent_iron_never_rearms_it() -> void:
	await _pit("loose")


func test_a_foreign_owner_keeps_the_piece() -> void:
	await _pit("foreign")


func test_the_tug_keeps_the_global_cap() -> void:
	await _pit("pull")


func test_a_claim_after_detection_wins_before_the_scrap_moves() -> void:
	await _pit("handoff")
