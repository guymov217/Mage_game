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


## Three boulders tap his hat off. The pea lifts him off the floor.
func test_the_pea_carries_the_push_and_the_boulders_only_tap() -> void:
	var m := await duel()
	await lane(m,8.0,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var hat: WizardHat = m.wizard(1).hat
	var floor_y := f.torso.global_position.y
	var x := f.torso.global_position.x
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.balls.size()==3,"one real shot and three boulders"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(p.radius<0.1 and c.balls.all(func(b):return b.r>=0.5),"the small one is the real one")
		var saw := {"up":0.0}
		if t.check(await until(HZ,func():return notes.has("tapped") or notes.has("pressure")),"they arrive"):
			t.check(notes.has("tapped") and not notes.has("pressure") and hits.is_empty(),"a boulder first, and it is no blow")
			t.check(hat==null or hat.flown,"it takes his hat")
			t.check(await until(HZ,func():return notes.has("lifted_off")),"then the pea")
			for i in HZ:
				saw.up = maxf(saw.up,f.torso.global_position.y-floor_y)
				await Kit.steps(self,1)
			t.eq(hits.size(),1,"one blow in all")
			t.check(float(notes.lifted_off)>4.0 and saw.up>0.15,"off the floor at %.1f m/s, %.2f m up" % [float(notes.lifted_off),saw.up])
			t.check(f.torso.global_position.x-x>1.5,"and carried %.1f m" % (f.torso.global_position.x-x))
	await Kit.close(self,m)


func test_light_shows_the_pictures_and_size_takes_the_weight() -> void:
	for school: String in ["light","size"]:
		var m := await duel()
		await lane(m,9.0,5.0)
		var f := m.wizard(1).f
		var x := f.torso.global_position.x
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"it flies"):
			var notes: Dictionary = c.told
			await Kit.steps(self,6)
			pairs_of(m).touch(school,"bolt",c.thrown[0].pos)
			if school=="light":
				t.check(c.exposed and c.balls.is_empty() and c.thrown[0].in_flight(),"only the pea is left")
				t.check(await until(HZ,func():return notes.has("lifted_off")),"and it is as heavy as before")
			else:
				t.check(notes.has("weight_gone"),"its true weight is gone")
				t.check(await until(HZ,func():return notes.has("pressure")),"it lands")
				await Kit.steps(self,HZ/2)
				t.check(not notes.has("lifted_off") and f.torso.global_position.x-x<1.2,"like the pea it looks")
		await Kit.close(self,m)


func test_the_ward_holds_the_pea_and_is_driven_back() -> void:
	var m := await duel()
	await lane(m,7.0,5.0)
	var w := m.wizard(1)
	var x := w.f.torso.global_position.x
	var c := await _at_a_ward(m)
	if c != null:
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ward")),"his Ward stops it"):
			await Kit.steps(self,HZ/2)
			t.check(not notes.has("lifted_off") and notes.has("ward_pushed"),"he stays on his feet and is pushed")
			t.check(w.f.torso.global_position.x-x>0.25,"%.2f m back" % (w.f.torso.global_position.x-x))
	await Kit.close(self,m)


func _at_a_ward(m: DuelMatch) -> Node:
	m.inputs[1].press(1 - m.inputs[1].wand_hand())
	await Kit.steps(self,30)
	return await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)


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
