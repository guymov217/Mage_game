extends "res://tests/root_floor_kit.gd"
const ID := "drive_down"
const ORDER := "gravity+arcane"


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


func test_warning_before_the_drop() -> void:
	await gravity_warning(ID,ORDER)


func _drop(case_: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var bounds := Rect2(foot.x-1.22,foot.z-1.22,2.44,2.44)
	var solid := FloorLayer.build(m.court,bounds,foot.y+0.05,false)
	var top := foot+UP*0.05
	var board: Breakable = null
	if case_!="bedrock":
		var layer := BoxShape3D.new()
		layer.size = Vector3(1.94,0.13,1.94)
		var plank := case_ in ["through","plain"]
		top += UP*(0.69 if plank else 0.16)
		board = Breakable.make(m.court,"","wood" if plank else "stone",top-UP*0.065,0.0,layer,Vector3.ZERO,[],{},false)
		board.family = "board" if plank else "tile"
		if case_=="through":
			board.set_meta(&"through",true)
	f.teleport(top,true)
	await Kit.steps(self,29)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(not c.marks.is_empty(),"a pending column"):
			var spot: Vector3 = c.marks[0].at
			var y0 := f.torso.global_position.y
			t.check(absf(spot.y-top.y)<0.095,"the warning reads the actual support")
			if case_=="space":
				c.felt("space",spot+UP*0.23,0.52,1.0,c.ev.tip)
				await Kit.steps(self,HZ)
				t.check(notes.has("dispersed") and hits.is_empty() and is_instance_valid(board),"dispersal before contact preserves the floor")
			elif t.check(await until(2*HZ,func():return notes.has("landed")),"the real drop lands"):
				await Kit.steps(self,2)
				if t.check(hits.size()==1,"one paid blow"):
					t.check(hits.front().h.velocity.y<0.0,"the force points into the support")
				if case_ in ["bedrock","plain"]:
					t.check(notes.has("bedrock") and not notes.has("caught"),"never invent a hole in permanent ground")
					if case_=="plain":
						t.check(is_instance_valid(board) and not board.broken,"unmarked wood is not a through layer")
				elif case_=="through":
					t.check(notes.has("through") and not notes.has("caught") and not is_instance_valid(board),"through-deck fails without a root")
					await Kit.steps(self,HZ/2)
					t.check(f.torso.global_position.y<y0-0.19,"actual motion into the lower room")
				else:
					t.check(notes.has("crater") and not is_instance_valid(board),"only the top layer opens")
					if t.check(notes.has("caught") and RuneTrap.has_status(f,"rooted"),"a shallow support catches the shins"):
						if case_=="replaced":
							var id := f.get_instance_id()
							var later := float(RuneTrap._status[id].rooted)+0.42
							RuneTrap._status[id].rooted = later
							await Kit.steps(self,3)
							t.check(not f.has_meta(&"ord_drive_down") and (not is_instance_valid(c) or c.holds.is_empty()),"crater relinquishes all correction on a replacement restraint")
							t.check(RuneTrap.has_status(f,"rooted") and RuneTrap._status[id].rooted==later,"the new restraint keeps its own deadline")
							await Kit.steps(self,HZ*2)
						elif case_=="rescue":
							c.felt("levitation",f.torso.global_position,0.44,1.0,c.ev.tip)
						else:
							await Kit.steps(self,HZ)
						t.check(not f.has_meta(&"ord_drive_down") and not RuneTrap.has_status(f,"rooted"),"the restraint releases cleanly")
				t.check(is_instance_valid(solid) and solid.collision_layer!=0,"the bedrock survives")
	await Kit.close(self,m)


func test_shallow_tile_holds_briefly() -> void:
	await _drop("tile")


func test_bare_bedrock_never_breaks() -> void:
	await _drop("bedrock")


func test_only_a_marked_bridge_breaks_through() -> void:
	await _drop("through")


func test_unmarked_wood_is_not_a_bridge() -> void:
	await _drop("plain")


func test_space_cancels_the_column() -> void:
	await _drop("space")


func test_levitation_frees_the_shins() -> void:
	await _drop("rescue")


func test_new_root_owns_its_deadline_without_stale_crater_correction() -> void:
	await _drop("replaced")
