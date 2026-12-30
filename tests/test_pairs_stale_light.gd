extends "res://tests/root_floor_kit.gd"
const ID := "stale_light"
const ORDER := "light+time"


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


func _lens(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.61,5.0)
	var f := m.wizard(1).f
	var caster := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("delayed") and not hits.is_empty()),"ordinary damage at the real release"):
			await Kit.steps(self,3)
			t.check(f.has_meta(&"stale_viewer") and not caster.has_meta(&"stale_viewer"),"only the struck observer")
			var old := caster.torso.global_position
			caster.teleport(foot_of(caster)+Vector3.BACK*0.85,true)
			var now := caster.torso.global_position
			var stale: Vector3 = c.old_point(f,caster)
			t.check(stale.distance_to(old)<0.32 and now.distance_to(stale)>0.47,"the observer reads the recorded position")
			t.eq(c.old_point(f,f),f.torso.global_position,"self remains current")
			t.eq(c.old_point(caster,caster),now,"unaffected view")
			if task=="clear":
				c.felt("chaos",f.torso.global_position,0.44,1.0,c.ev.tip)
				t.check(notes.has("cleared") and c.tape.is_empty() and not f.has_meta(&"stale_viewer"),"ownership released")
			elif task=="retire":
				c.retire()
				t.check(not f.has_meta(&"stale_viewer") and c.viewers.is_empty() and c.tape.is_empty(),"no dirty scene")
			elif task=="catch":
				await Kit.steps(self,HZ/3)
				t.check(c.old_point(f,caster).distance_to(now)<0.33,"new position enters history promptly")
			elif task=="shot":
				var p := m.court.solid.spawn({"caster":caster,"school":"earth","form":"bolt","mat":"stone_pebble","cast":8446,"pos":old+UP*0.31,"vel":Vector3.RIGHT*7.0,"g":0.0,"size_m":0.05,"mass_kg":0.5})
				c._record()
				await Kit.steps(self,5)
				t.check(c.old_shot(f,p).distance_to(p.pos)>0.06,"a moving shot is read late")
				t.eq(c.old_shot(caster,p),p.pos,"the shooter sees its actual position")
			await Kit.steps(self,2*HZ)
			t.check(not f.has_meta(&"stale_viewer") and hits.size()==1,"natural expiry without a second attack")
	await Kit.close(self,m)


func test_real_sight_buffer() -> void:
	await _lens("catch")


func test_observer_only_expires() -> void:
	await _lens("expire")


func test_projectile_reading() -> void:
	await _lens("shot")


func test_chaos_clears_sight() -> void:
	await _lens("clear")


func test_retirement_resets_sight() -> void:
	await _lens("retire")


func test_reverse_seat_owns_only_its_view() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.12,5.0)
	var me := m.wizard(0).f
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("delayed")),"rival needle"):
			await Kit.steps(self,3)
			t.check(me.has_meta(&"stale_viewer") and not me.torso.has_meta(&"stale_limb"),"the viewer's own rig is current")
			if not c.quiet:
				t.check(m.court.has_meta(&"stale_spell") and m.court.solid.has_meta(&"stale_solid"),"draw hooks for this court")
			c.retire()
			t.check(not m.court.has_meta(&"stale_spell") and not m.court.solid.has_meta(&"stale_solid"),"hooks retired")
	await Kit.close(self,m)


func test_stale_geometry_stays_out_of_an_actual_spectator_camera() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.12,5.0)
	var viewer := m.wizard(0).f
	var striker := m.wizard(1).f
	var cam: Camera3D = m.court.caster.cam
	cam.make_current()
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("delayed")),"paid local sight mark"):
			var p: VoxelPart = striker.torso
			var old := p.global_position
			c._record()
			striker.teleport(foot_of(striker)+Vector3.BACK*0.78,true)
			var current := p.global_transform
			if not c.quiet:
				var delayed: Transform3D = c.old_pose(p,current)
				t.check(c._viewer_current() and delayed.origin.distance_to(old)<0.27 and delayed.origin.distance_to(current.origin)>0.46,"the struck seat actually sees history")
			var outside := Camera3D.new()
			m.court.add_child(outside)
			outside.make_current()
			t.check(not c._viewer_current() and c.old_pose(p,current)==current,"spectators see the real rig")
			t.check(viewer.has_meta(&"stale_viewer") and p.global_transform==current,"camera selection did not end the cast or change physics")
			cam.make_current()
			outside.queue_free()
			if not c.quiet:
				t.check(c._viewer_current(),"the actual viewer regains their own remaining delay")
	await Kit.close(self,m)
