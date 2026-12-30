extends "res://tests/root_floor_kit.gd"
const ID := "steel_disc"
const ORDER := "levitation+alchemy"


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


func _face(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(c.gates.size()==1,"guard face is present"):
		var q: Dictionary = c.gates.front()
		var a: Vector3 = q.at
		var d: Vector3 = q.n
		var art := []
		c.paint(art)
		t.check(art.size()>65 and c in m.court.solid.blade_walls,"visible coil on a real sweep")
		var solid := m.court.solid
		for school: String in ["light","air","sound","earth"]:
			var sender := m.wizard(0).f if mode=="owner" else f
			var p := solid.spawn({"school":school,"form":"bolt","caster":sender,"pos":a+d,"vel":-d*14.2,"mass_kg":0.16})
			if mode=="graze":
				p.pos += d.cross(UP).normalized()*2.4
			if school=="earth" and mode in ["gravity","alchemy"]:
				c.felt(mode,a,0.36,1.0,c.ev.tip)
			var cut: Dictionary = c.cross_piece(p,-d*2.0)
			if school!="earth" or mode!="bank":
				t.check(cut.is_empty(),"no catch on "+school+" / "+mode)
			elif t.check(not cut.is_empty(),"a stone crosses the coil"):
				var speed := p.vel.length()
				t.check(c.intercept(p,cut) and p.vel.dot(d)>0.0 and is_equal_approx(p.vel.length(),speed),"same stone departs in reverse at the same speed")
				t.check(p.caster==sender and p.state==SolidPieces.FLY and p.contacts==0 and c.gates.is_empty(),"no new hit or ownership change, coat spent")
				t.check(not c.intercept(p,cut),"never twice")
			p.state = SolidPieces.GONE
	await Kit.close(self,m)


func test_a_guard_banks_a_real_stone_but_not_light_air_or_sound() -> void:
	await _face("bank")


func test_bumper_edges_are_real() -> void:
	await _face("graze")


func test_gravity_drops_the_coil() -> void:
	await _face("gravity")


func test_alchemy_can_unmake_the_spring() -> void:
	await _face("alchemy")


func test_the_hand_does_not_hit_its_own_shot() -> void:
	await _face("owner")


func test_the_body_thump_has_a_capped_follow_through() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("body_bank")),"spring really kicks on accepted contact"):
			var v: Vector3 = notes.body_bank
			t.check(hits.size()==1 and v.length()>0.05 and v.length()<=Tuning.f("combo.max_push")+0.001,"one capped shove without a second hit")
	await Kit.close(self,m)


func test_the_same_real_fragment_can_bank_only_after_its_carrier_lets_go() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.17,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(c.gates.size()==1,"one paid guard"):
		var q: Dictionary = c.gates.front()
		var n: Vector3 = q.n
		var p := Breakable.Piece.new()
		p.collision_layer = Breakable.LAYER_RUBBLE
		p.collision_mask = VoxelPart.LAYER_WORLD
		p.mass = 0.27
		var col := CollisionShape3D.new()
		var stone := BoxShape3D.new()
		stone.size = Vector3.ONE*0.13
		col.shape = stone
		p.add_child(col)
		m.court.add_child(p)
		Debris.count(p)
		p.global_position = q.at+n*0.43
		p.linear_velocity = -n*9.4
		p.set_meta(&"hour_debris",c.cast_id+1)
		c._props(0.06)
		t.check(not c.told.has("prop_bank") and c.gates.size()==1 and p.linear_velocity.dot(n)<0.0,"tracked cargo keeps its incoming path")
		p.remove_meta(&"hour_debris")
		c._props(0.06)
		t.check(c.told.get("prop_bank",-1)==p.get_instance_id() and c.gates.is_empty(),"same newly loose fragment spent the guard")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
