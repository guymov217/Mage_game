extends "res://tests/root_floor_kit.gd"
const ID := "timber_fall"
const ORDER := "gravity+nature"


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
	await terrain_offer(ORDER,"rune")


func test_warning_roof_step_and_lift() -> void:
	await gravity_warning(ID,ORDER)



func _line(case_: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"the warning has one axis"):
		var notes: Dictionary = c.told
		var mark: Dictionary = c.marks.front()
		if case_=="across":
			f.teleport(mark.at+mark.axis.cross(UP)*1.56,true)
		elif case_=="along":
			f.teleport(mark.at+mark.axis*1.47,true)
		if t.check(await until(HZ,func():return notes.has("timber")),"wood came down on open support"):
			var spans: Array = c.stand.blocks.duplicate()
			t.check(c.glacier_cover() and not spans.is_empty(),"one active wall ticket")
			for q: Dictionary in spans:
				t.check(q.b.kind=="wood" and q.b.collision_layer!=0 and q.b.pid==q.pid,"real wood with its own material identity")
			if case_=="across":
				await Kit.steps(self,3)
				t.check(hits.is_empty() and not notes.has("pinned"),"step out across the lane")
			elif case_=="along":
				await Kit.steps(self,3)
				t.check(hits.size()==1 and not notes.has("pinned"),"the outer length still hits but cannot pin")
			elif case_=="ticket":
				c.stand.slot.finish_now()
				await Kit.steps(self,3)
				t.check(not f.has_meta(&"ord_fallen_log") and not RuneTrap.has_status(f,"rooted"),"ticket eviction frees the leg")
				for q: Dictionary in spans:
					t.check(not is_instance_valid(q.b) or q.b.broken or q.b.collision_layer==0,"eviction takes the actual barrier away")
			elif t.check(notes.has("pinned") and c.pins.has(f.get_instance_id()) and RuneTrap.has_status(f,"rooted"),"only the centre grips the leg"):
				var hold: Dictionary = c.pins[f.get_instance_id()]
				var at: Vector3 = hold.log.at+UP*0.25
				match case_:
					"cut":
						c.blade(at-UP*0.13,at+UP*0.13,0.08)
					"fire":
						c.flame(at,0.19)
					"lift":
						c.felt("levitation",hold.p.global_position,0.35,1.0,c.ev.tip)
				t.check(notes.has("freed") and c.pins.is_empty() and not RuneTrap.has_status(f,"rooted"),"release only the root belonging to this log")
				t.eq(hold.log in c.stand.blocks,case_=="lift","lifting frees the shin while fire and blades remove wood")
				await Kit.steps(self,3)
				t.eq(hits.size(),1,"one downward hit despite adjacent segments")
	await Kit.close(self,m)


func test_long_axis_is_still_dangerous() -> void:
	await _line("along")


func test_short_axis_is_a_real_escape() -> void:
	await _line("across")


func test_cut_the_attached_segment() -> void:
	await _line("cut")


func test_fire_frees_the_held_leg() -> void:
	await _line("fire")


func test_lift_the_leg_leave_the_cover() -> void:
	await _line("lift")


func test_wall_eviction_releases_all_parts() -> void:
	await _line("ticket")


func test_a_removed_leg_cannot_stay_pinned_to_distant_cover() -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.pins.has(id)),"real centre strike pins a nearby leg"):
		var hold: Dictionary = c.pins[id]
		var trunk: Breakable = hold.log.b
		var out: Vector3 = hold.log.at+hold.log.axis.cross(UP)*2.3
		f.teleport(out,true)
		await Kit.steps(self,4)
		t.check(not c.pins.has(id) and not RuneTrap.has_status(f,"rooted") and not f.has_meta(&"ord_fallen_log"),"moving out of reach releases the original leg immediately")
		t.check(is_instance_valid(trunk) and not trunk.broken and hold.log in c.stand.blocks,"the real barrier stays in place")
	await Kit.close(self,m)


func test_falling_boughs_resolve_live_surface_and_empty_ground() -> void:
	for stance: String in ["upright","fallen","clear"]:
		var m := await duel()
		await lane(m,6.52,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
		if not windy_paid(c,ID,"bolt") or not t.check(c.marks.size()==1,"paid warning"):
			await Kit.close(self,m)
			continue
		var q: Dictionary = c.marks.front()
		var notes: Dictionary = c.told
		var post: Vector3 = q.at
		var axis: Vector3 = q.axis
		var side := axis.cross(UP)
		var seen := {}
		var owner_id: int = c.get_instance_id()
		# Before the wound removes any cells, compare the actual queued
		# impact against the occupant's current, unarmoured pose.
		pairs_of(m).said.connect(func(actor: Node,event: String) -> void:
			if event!="pressure" or actor.get_instance_id()!=owner_id:
				return
			var sites: Dictionary = actor.get("_last_surface")
			var site: Array = sites.get(f.get_instance_id(),[])
			if site.size()!=3:
				return
			var limb: VoxelPart = site[0]
			var at: Vector3 = site[1]
			var voxel: float = limb.vf*limb.part_scale
			seen.part = limb
			seen.at = at
			seen.live = not limb.voxels_within(limb.to_local(at),voxel,1).is_empty()
			seen.down = f.state=="down"
			seen.ceiling = f.head.global_position.y+f.head.half_ext.y)
		if stance=="clear":
			f.teleport(post+side*(float(q.width)+1.02),true)
		else:
			f.teleport(post,true)
			if stance=="fallen":
				f.slip(2.0)
		t.check(await until(HZ,func():return notes.has("landed")),"fall arrived over open ground")
		await Kit.steps(self,3)
		if stance=="clear":
			t.check(hits.is_empty() and seen.is_empty() and not notes.has("pinned") and notes.has("timber"),"only real cover on empty ground")
		elif t.check(hits.size()==1 and seen.has("at"),"one downward contact "+stance):
			var h: HitEvent = hits[0].h
			var delta: Vector3 = h.point-post
			t.check(seen.live and seen.part==hits[0].part and seen.at.is_equal_approx(h.point) and h.velocity.normalized().dot(Vector3.DOWN)>0.99,"same live voxel received the impact")
			t.check(absf(delta.dot(axis))<=float(q.half)+0.001 and absf(delta.dot(side))<=float(q.width)+0.001 and delta.y>0.0,"inside the actual swept lane")
			if stance=="upright":
				t.check(seen.part==f.head and not seen.down and h.point.y>float(seen.ceiling)-0.12,"head is exposed before the chest")
			else:
				t.check(seen.down and delta.y<1.42,"sample the fallen body at its current height")
			print("TIMBER_SURFACE ",stance," ",h.part," ",h.point)
		await Kit.close(self,m)
