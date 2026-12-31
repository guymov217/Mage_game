extends "res://tests/root_floor_kit.gd"
const ID := "amber_print"
const ORDER := "time+light"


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
	await moving_aperture(ID,ORDER)


func _print_case(task: String) -> void:
	const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("revealed") and not hits.is_empty()),"the same real rival is visible"):
			t.check(Reveal.marked(f) and c.clockwork.speed(f)<1.0 and not f.has_meta(&"stale_viewer"),"reveal and slow, no extra blind or visual delay")
			var statue: Node3D = c.faces[0]
			var old: Vector3 = statue.at
			t.check(statue.parts.size()>2 and statue.id==f.get_instance_id(),"actual rig silhouette")
			t.check(not notes.has("statue_set"),"never solid while he stands in it")
			f.teleport(foot_of(f)+Vector3.BACK*1.6,true)
			t.check(await until(HZ,func():return notes.has("statue_set")),"solid once he has left the place")
			var from := old-Vector3.RIGHT*1.5
			var q := PhysicsRayQueryParameters3D.create(from,old+Vector3.RIGHT*0.5,VoxelPart.LAYER_WORLD)
			t.check(not m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"it stops a shot")
			match task:
				"move":
					await Kit.steps(self,5)
					t.check(statue.at==old and f.torso.global_position.distance_to(old)>0.7 and not statue.gone,"his figure stays where he was struck")
					t.check(await until(6*HZ,func():return notes.has("statue_ended")),"and goes out in its time")
				"shadow":
					c.felt("shadow",old,0.34,1.0,c.ev.tip)
					t.check(notes.has("dimmed") and not statue.gone,"its light goes out and it stands")
					c.felt("earth",old,0.3,22.0*float(c.cfg.dark_J)*0.6,from)
					t.check(notes.has("statue_burst"),"then a light blow breaks it")
				"chaos":
					c.felt("chaos",old,0.32,1.0,c.ev.tip)
					await Kit.steps(self,2)
					t.check(notes.has("statue_burst"),"chaos cracks it")
				"blow":
					c.felt("earth",old,0.3,22.0*float(c.cfg.break_J)*0.3,from)
					t.check(not notes.has("statue_burst"),"a light blow does not")
					c.felt("earth",old,0.3,22.0*float(c.cfg.break_J)*0.6,from)
					t.check(notes.has("statue_burst"),"a great one does")
				"body":
					var whole := _voxels(f)
					f.teleport(foot_of(f)*Vector3(1,0,0)+Vector3(1.3,0.0,old.z),true)
					await Kit.steps(self,2)
					for i in 30:
						if notes.has("rammed"):
							break
						for p: VoxelPart in f.parts:
							if not p.severed and not p.missing:
								p.linear_velocity = (old-f.torso.global_position).slide(UP).normalized()*5.0
						await Kit.steps(self,1)
					t.check(notes.has("rammed") and notes.has("statue_burst"),"a man thrown on it goes through it")
					await Kit.steps(self,3)
					t.check(_voxels(f)<whole,"and is hurt where he met it")
				"retire":
					c.retire()
					t.check(statue.gone and not Reveal.marked(f),"retired")
				"other":
					Reveal.mark(m.court,f)
					c.retire()
					t.check(Reveal.marked(f),"another live reveal still owns its mark")
					Reveal.clear(m.court,f)
	await Kit.close(self,m)


func test_his_figure_stays_and_he_goes_on() -> void:
	await _print_case("move")


func test_shadow_puts_its_light_out() -> void:
	await _print_case("shadow")


func test_chaos_cracks_it() -> void:
	await _print_case("chaos")


func test_only_a_great_blow_breaks_it() -> void:
	await _print_case("blow")


func test_a_man_thrown_through_it() -> void:
	await _print_case("body")


func test_share_reveal_ownership() -> void:
	await _print_case("other")


func test_retire_removes_it() -> void:
	await _print_case("retire")
