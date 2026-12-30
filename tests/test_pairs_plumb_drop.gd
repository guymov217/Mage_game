extends "res://tests/root_floor_kit.gd"
const ID := "plumb_drop"
const ORDER := "gravity+alchemy"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_warn_then_step_or_roof() -> void:
	await gravity_warning(ID,ORDER)



func _settle(mode: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(not c.marks.is_empty(),"the disc precedes the bead"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks.front()
		var id := f.get_instance_id()
		if mode=="clear":
			c.unmake(q.at+UP*0.09,0.48)
			await Kit.steps(self,HZ)
			t.check(notes.has("undone") and not notes.has("soft_lead") and hits.is_empty(),"reversal removes the pending drop")
		elif mode=="foot":
			f.teleport(q.at+Vector3.RIGHT*2.22,true)
			if t.check(await until(HZ*2,func():return notes.has("soft_lead")),"soft patch appeared on schedule"):
				await Kit.steps(self,HZ/4)
				f.teleport(q.at,true)
				if t.check(await until(HZ,func():return notes.has("dent")),"the returning foot sinks"):
					t.check(hits.is_empty() and not q.prints.is_empty() and not notes.has("leaden"),"a dent, never a substitute blow")
		elif t.check(await until(HZ*2,func():return notes.has("leaden")),"a spent bead on an exposed part"):
			var slot: Dictionary = c.lead.worn[id]
			var p: VoxelPart = slot.p
			var at: Vector3 = c.lead.centre(slot)
			var mass := p.mass
			t.check(slot.cell.is_empty() and hits.size()==1 and is_equal_approx(f.plumb_response(true),1.0),"bare tissue keeps its jump")
			if mode=="reverse":
				c.unmake(at,0.36)
			else:
				c.felt("levitation",at,0.46,1.0,c.ev.tip)
			t.check(notes.has("shed_lead") and p.mass<mass and not f.has_meta(&"ord_plumb_seat"),"real weight removed at the correct contact")
	await Kit.close(self,m)


func test_bare_target_keeps_jump_and_can_lift_the_bead() -> void:
	await _settle("lift")


func test_alchemy_cleans_an_existing_load() -> void:
	await _settle("reverse")


func test_a_sidestep_allows_only_a_late_footprint() -> void:
	await _settle("foot")


func test_reversal_before_gravity_falls() -> void:
	await _settle("clear")


func _exposed_load(mode: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var source := m.wizard(0).f
	var uid := f.get_instance_id()
	t.check(_bare_loadout(f) and _bare_loadout(source),"ordinary robes at release")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.get("leaden",0)==uid) and is_instance_valid(c) and c.lead.worn.has(uid),"paid fall placed a bead"):
			var q: Dictionary = c.lead.worn[uid]
			var p: VoxelPart = q.p
			var kg: float = q.mass
			var loaded := p.mass
			var start: Vector3 = c.lead.centre(q)
			var expected := minf(float(c.cfg.cap_kg),(loaded-kg)*0.16)
			t.check(hits.size()==1 and hits[0].part==p and hits[0].h.caster_id==source.slot and hits[0].h.momentum()>0.0 and hits[0].h.velocity.normalized().dot(Vector3.DOWN)>0.99,"one vertical strike on this exact part")
			t.check(q.f==f and p.fighter==f and q.cell.is_empty() and not q.own and notes.get("lead_bead")==p and not notes.has("lead_plate") and c.lead.live(c,q),"the struck tissue carries the bead")
			t.check(kg>0.0 and is_equal_approx(kg,expected) and f.plumb_response(true)==1.0 and f.plumb_response()==1.0,"bounded ballast leaves jump and gravity multipliers unchanged")
			if mode=="expiry":
				var wait_frames := ceili(float(c.cfg.wear_s)*HZ)+6
				t.check(await until(wait_frames,func():return notes.get("shed_lead",0)==uid),"the temporary mass expires on its own")
			elif mode=="track":
				f.teleport(foot_of(f)+Vector3.RIGHT*1.14,true)
				await Kit.steps(self,3)
				var here: Vector3 = c.lead.centre(q)
				t.check(here.distance_to(start)>0.67 and here.is_equal_approx(p.to_global(q.at)),"bead moves with the original anatomical point")
				c.unmake(start,0.16)
				t.check(c.lead.live(c,q) and is_equal_approx(p.mass,loaded),"the old site cannot undo a moving load")
				c.unmake(here,0.35)
			else:
				pairs_of(m).alchemy_contact(start)
				t.check(notes.has("unmade") and c.lead.worn.is_empty(),"alchemy reversed the bead at contact")
				pairs_of(m).alchemy_contact(start)
			t.check(notes.get("shed_lead",0)==uid and not f.has_meta(&"ord_plumb_seat") and is_equal_approx(loaded-p.mass,kg),"release only the spell mass once")
			t.check(hits.size()==1 and _bare_loadout(f) and _bare_loadout(source),"no extra blow or protective layer")
	await Kit.close(self,m)


func test_reversal_refunds_only_the_bare_bead_once() -> void:
	await _exposed_load("reverse")


func test_exposed_bead_expires_and_releases_its_own_mass() -> void:
	await _exposed_load("expiry")


func test_moving_bare_bead_can_only_be_reversed_at_its_new_site() -> void:
	await _exposed_load("track")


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
