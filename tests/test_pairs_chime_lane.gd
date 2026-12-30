extends "res://tests/root_floor_kit.gd"
const ID := "chime_lane"
const ORDER := "sound+alchemy"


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



const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")


func _glass(case_: String) -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([] if case_=="bare" else ["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rang") and not hits.is_empty()),"paid pressure on real ground"):
			t.check(Reveal.marked(f) and notes.has("sapphire") and c.tiles.size()>=3,"short reveal and a row of real keys")
			if case_=="bare":
				t.check(c.plates.is_empty(),"no invented armour")
				var n := int(c.tiles.size())
				var a: Vector3 = c.tiles.front().at
				c.unmake(a+UP*0.08,0.24)
				t.check(c.tiles.size()>0 and c.tiles.size()<n,"reversal is local")
			elif t.check(c.plates.size()==1,"a real plate turned"):
				var q: Dictionary = c.plates.front()
				var ad: Dictionary = q.c.ad
				var count := int(ad.alive)
				var at: Vector3 = q.c.p.to_global(q.c.lp)
				match case_:
					"break":
						c.felt("sound",at,0.28,1.0,c.ev.tip)
						t.eq(count-int(ad.alive),q.cells.size(),"only the gem chips break")
					"soft":
						c.struck_gem(q.c.p,0.11)
						await Kit.steps(self,3)
						t.check(not c.plates.is_empty() and ad.alive==count,"small vibrations leave the layer")
						c.unmake(at,0.22)
					"shed":
						f.set_armor_pieces([])
						f.set_armor_pieces(["lorica"])
						await Kit.steps(self,3)
						t.check(not notes.has("shattered"),"no late break on a replacement")
					"blunt":
						c.struck_gem(q.c.p,14.0)
						await Kit.steps(self,3)
						t.check(notes.has("shattered") and ad.alive<count,"a hard impact can break the plate")
					_:
						c.unmake(at,0.34)
						t.check(ad.alive==count and not notes.has("shattered"),"no loss to a reversal")
				t.check(not ad.has("sapphire_cells") and not ad.has("forge_owner"),"lease closed")
			c.retire()
			t.check(hits.size()==1 and not Reveal.marked(f),"one injury and no lingering reveal")
	await Kit.close(self,m)


func test_ordinary_cloth_is_not_metal_and_reversal_is_local() -> void:
	await _glass("bare")


func test_sound_shatters_only_the_blue_cells() -> void:
	await _glass("break")


func test_no_break_when_shedding_the_old_plate() -> void:
	await _glass("shed")


func test_weak_contacts_are_safe() -> void:
	await _glass("soft")


func test_strong_contact_breaks_a_real_patch() -> void:
	await _glass("blunt")


func test_undo_the_transmutation_without_loss() -> void:
	await _glass("undo")


func test_only_the_actual_sapphire_cells_accept_a_local_knock() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return not c.plates.is_empty()),"one paid brittle plate"):
		var q: Dictionary = c.plates.front()
		var p: VoxelPart = q.c.p
		var count := int(q.c.ad.alive)
		var other := p.to_global(-q.c.lp)
		t.check(not c._touches(q,other,0.13),"the opposite face is not in the marked cells")
		c.struck_gem(p,14.0,other)
		await Kit.steps(self,3)
		t.check(not q.crack and count==int(q.c.ad.alive) and c.plates.has(q),"a remote contact cannot burst the patch")
		c.struck_gem(p,14.0,p.to_global(q.c.lp))
		await Kit.steps(self,3)
		t.check(c.told.has("shattered") and count-int(q.c.ad.alive)==q.cells.size(),"a blow at the marked spot releases those cells only")
	await Kit.close(self,m)


func test_keys_throw_one_runner_into_masonry() -> void:
	await _keys("wall")


func test_keys_quiet_mode_still_throws_into_an_open_lane() -> void:
	await _keys("open")


func test_keys_allow_a_careful_walk() -> void:
	await _keys("walk")


func test_keys_do_not_play_after_the_ground_is_undone() -> void:
	await _keys("undo")


func test_keys_stop_against_a_ward_facing_the_piano() -> void:
	await _keys("guard")


func _keys(case_: String) -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var defender: CasterInput = m.inputs[1]
	t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary robe")
	var face_z := 5.62
	if case_=="wall":
		flue_cover(m.court,Vector3(1.995,1.23,face_z+0.115),Vector3(4.82,2.46,0.23))
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if not windy_paid(c,ID,"bolt"):
		await Kit.close(self,m)
		return
	c.quiet = case_=="open"
	var notes: Dictionary = c.told
	var events := []
	var id: int = c.get_instance_id()
	var axis: Vector3 = c.flat_aim()
	var across := axis.cross(UP)
	c.home.said.connect(func(who: Node,label: String):
		if who.get_instance_id()!=id or label not in ["key_launch","bank_wall"]:
			return
		var row := {"label":label,"timer":f.down_timer,"tick":Engine.get_physics_frames()}
		if label=="key_launch":
			var data: Dictionary = notes.key_launch
			var foot: Variant = f.feet[data.part.right(1)]
			row["ground"] = not foot.swing and data.at.distance_to(foot.anchor)<0.24 and absf((data.at-data.tile).dot(axis))<=0.35 and absf((data.at-data.tile).dot(across))<=0.44
		events.append(row))
	if case_=="guard":
		await Kit.steps(self,91)
		aim_at(m,f.torso.global_position-across*10.0,1)
		await Kit.steps(self,21)
		defender.press(1-defender.wand_hand())
		await Kit.steps(self,38)
		t.check(DuelWard.covers(f,across),"a real Ward faces the launch side")
	else:
		await Kit.steps(self,150)
	if not t.check(is_instance_valid(c) and c.tiles.size()>=3 and notes.has("rang") and hits.size()==1 and events.is_empty(),"initial front rings without setting off its own keyboard"):
		await Kit.close(self,m)
		return
	if case_=="undo":
		c.unmake(f.torso.global_position,24.0)
		t.check(c.tiles.is_empty(),"visible keyboard removed")
	var start := f.torso.global_position
	defender.move_axis = Vector2(0.0,0.21 if case_=="walk" else 1.0)
	if case_=="guard":
		defender.move_axis = Vector2(-axis.dot(defender.cam.flat_right()),-axis.dot(defender.cam.flat_forward()))
	var launch := start
	var rise := 0.0
	var side := 0.0
	var back := 0.0
	var started := false
	for tick in HZ*2:
		await Kit.steps(self,1)
		if not started and notes.has("key_launch"):
			launch = f.torso.global_position
			started = true
			defender.move_axis = Vector2.ZERO
		if started:
			var travel := f.torso.global_position-launch
			rise = maxf(rise,travel.y)
			side = maxf(side,travel.dot(across))
			if notes.has("bank_wall"):
				back = maxf(back,side-travel.dot(across))
	defender.move_axis = Vector2.ZERO
	t.check(hits.size()==1 and f.alive,"the keys cannot wound again")
	if case_=="guard":
		defender.unpress(1-defender.wand_hand())
		t.check(notes.has("key_guard") and notes.has("ward") and events.is_empty(),"the physical shield spends the spring")
	elif case_ in ["walk","undo"]:
		t.check(events.is_empty() and f.state=="stand" and start.distance_to(f.torso.global_position)>0.41,"safe passage on a real crossing")
	else:
		var expected := 2 if case_=="wall" else 1
		if t.check(events.size()==expected and events[0].label=="key_launch","exactly one playing foot and only the real wall can answer"):
			t.check(events[0].ground and notes.key_launch.way.dot(across)>0.70,"the actual planted boot launched along the visible arrows")
			t.check(rise>0.25 and side>0.3,"the grounded spring actually lifts and shifts the runner")
			if case_=="wall":
				t.check(events[1].label=="bank_wall" and absf(notes.bank_wall.at.z-face_z)<0.046 and notes.bank_wall.normal.z < -0.9,"solver face of the staged stone wall")
				t.check(events[1].timer<events[0].timer and back>0.13,"one bounce without restarting the fall")
			else:
				t.check(side>1.0 and not notes.has("bank_wall"),"the clear lane has no invented wall")
		t.check(await until(3*HZ,func():return f.state=="stand") and f.alive,"the runner gets up")
	print("KEYS_PROOF ",case_," ",events," peak ",Vector3(side,rise,back)," travel ",start.distance_to(f.torso.global_position)," hits ",hits.size())
	await Kit.close(self,m)
