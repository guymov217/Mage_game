extends "res://tests/parade_kit.gd"
const ID := "lens_parade"
const ORDER := "illusion+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])
	var m := await lab_match(BOOK[ID])
	await lane(m, 2.4, 5.0)
	var foe := m.wizard(1).f
	var hits := gravity_hits(m, foe, ORDER)
	var c := await cast_pair(m, BOOK[ID], "burst", foe.torso.global_position)
	if windy_paid(c, ID, "burst"):
		var axis: Vector3 = c.flat_aim()
		var origin: Vector3 = c.burst_origin
		var reach := float(c.cfg.burst_m)
		var notes: Dictionary = c.told
		t.check(c._in_fan(axis * 0.2) and not c._in_fan(-axis) and not c._in_fan(axis.cross(UP)), "the near fan stops at the sides and rear")
		await Kit.steps(self, HZ)
		if t.check(hits.size() == 1 and notes.get("pressure") == foe.get_instance_id(), "one paid fan strikes the opponent once"):
			var h: HitEvent = hits[0].h
			var offset := (h.point - origin).slide(UP)
			t.check(hits[0].part.fighter == foe and h.momentum() > 0.0 and offset.angle_to(axis) <= 1.07 and offset.length() <= reach, "contact stays on the receiver inside the real marker")
	await Kit.close(self, m)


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
	await parade_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_motion_while_the_rod_fires() -> void:
	await moving_lens(ID,ORDER)


func test_four_apparent_shots_pay_once_in_either_direction() -> void:
	for back in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.12,5.0)
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var aim := f.torso.global_position
		var hits := gravity_hits(m,f,ORDER)
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.masks.size()==3,"one real shot and three silent images"):
			var notes: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown[0]
			var before := []
			var after := []
			c.paint(before)
			pairs_of(m).touch("light","flash",p.pos)
			c.paint(after)
			t.check(c.exposed and before.size()>after.size()+45 and p.in_flight(),"Light lifts only the image layer")
			if t.check(await until(HZ,func():return notes.has("measured")),"the paid lens lands"):
				await Kit.steps(self,5)
				t.check(hits.size()==1 and notes.get("pressure")==f.get_instance_id(),"no phantom contacts")
				t.eq(Knockback.body_mass(f)>mass,not back,"one directed step changes mass")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(notes.has("restored") and not f.has_meta(&"measure_owner"),"Size restores the receiver")
		await Kit.close(self,m)


func test_projections_share_caster_and_light_dispels_them() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.31,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.projections.size()==3,"three images in the clear lane"):
		for image in c.projections:
			t.check(image._caster==m.wizard(0).f and not is_instance_valid(image._light),"same posed caster, no emitter")
		pairs_of(m).touch("light","flash",c.projections[0].global_position)
		t.check(c.projections.is_empty() and c.coat>0.0,"Light reveals the true active robe")
	await Kit.close(self,m)


func test_clipped_light_must_reach_a_copy_but_can_pass_through_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.1, 5.0)
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue") and t.check(c.projections.size() == 3, "three images guard a paid coat"):
		var floor_at: Vector3 = c.feet_point()
		var occupied := []
		for copy: Node3D in c.projections:
			var foot := Vector3(copy.global_position.x, floor_at.y, copy.global_position.z)
			t.check(c.sees(floor_at + UP * 0.72, foot + UP * 0.72), "each apparent caster is on the visible side of cover")
			for other: Vector3 in occupied:
				t.check(foot.distance_to(other) >= 0.92, "the apparent casters cannot stack")
			occupied.append(foot)
		var image: Node3D = c.projections[0]
		var centre := image.global_position
		var start := centre + UP * 3.4
		c.lit_segment(start, centre + UP * 2.7, 0.11, null)
		t.check(not c.exposed and c.projections.size() == 3, "a ray clipped above the copies misses")
		var across := Vector3.RIGHT * 4.5
		c.lit_segment(centre - across, centre + across, 0.11, null)
		t.check(c.exposed and c.projections.is_empty() and c.coat > 0.0 and c.struck.is_empty(), "the middle of the ray reveals the summoner without spending the coat")
	await Kit.close(self, m)
