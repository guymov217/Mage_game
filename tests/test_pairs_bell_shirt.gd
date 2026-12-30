extends "res://tests/root_floor_kit.gd"
const ID := "bell_shirt"
const ORDER := "alchemy+sound"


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



func _gem(case_: String) -> void:
	var m := await duel()
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("fitted")),"the paid bead fitted a garment") and t.check(c.bells.size()==1,"one bell"):
			var q: Dictionary = c.bells.front()
			var p: VoxelPart = q.a.p
			var cap := float(c.budget)
			t.check(hits.size()==1 and hits.front().part==p and p.has_meta(&"ord_sapphire"),"a physical impact on the real piece")
			match case_:
				"sound","blunt":
					if case_=="sound":
						c.felt("sound",p.global_position,0.29,1.0,c.ev.tip)
						c.felt("sound",p.global_position,0.29,1.0,c.ev.tip)
					else:
						c.struck_gem(p,18.7)
					if t.check(await until(HZ,func():return hits.size()==2),"one real subsequent stab"):
						var stab: HitEvent = hits.back().h
						t.check(stab.kind=="stab" and hits.back().part==p and stab.momentum()+hits.front().h.momentum()<=cap+0.001,"one shard on the original part within the budget")
						await Kit.steps(self,7)
						t.check(hits.size()==2 and not p.has_meta(&"ord_sapphire"),"cannot feed back into a third injury")
				"hush":
					p.linear_velocity = Vector3.RIGHT*2.18
					q.next = -1.0
					c._ring(q)
					t.check(notes.has("chime") and q.revealed,"the equipped piece rings while moving")
					c.gust(p.global_position,0.46)
					t.check(notes.has("hushed") and not q.revealed and q.quiet>c.age,"air thins the bell without mounting another injury")
					c.unmake(p.global_position,0.28)
				"strip":
					f.set_armor_pieces([])
					await Kit.steps(self,4)
					t.check(not notes.has("shard") and hits.size()==1,"a removed piece never bites its replacement")
				"undo":
					c.unmake(p.global_position,0.26)
					t.check(notes.has("restored") and hits.size()==1,"unweave it without a cut")
				_:
					c.retire()
			t.check(not p.has_meta(&"ord_sapphire") and not p.has_meta(&"ord_tincture_piece"),"no stale hook")
	await Kit.close(self,m)


func test_one_contacted_shard_for_two_sounds() -> void:
	await _gem("sound")


func test_a_blow_can_also_shatter_the_bell() -> void:
	await _gem("blunt")


func test_moving_chime_and_its_air_counter() -> void:
	await _gem("hush")


func test_shedding_the_original_piece_is_safe() -> void:
	await _gem("strip")


func test_reversal_is_safe() -> void:
	await _gem("undo")


func test_retirement_returns_the_garment() -> void:
	await _gem("end")


func test_a_replacement_in_the_hit_queue_cannot_receive_the_first_pieces_bell() -> void:
	var m := await duel()
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var observed := []
		var observe := func(target: Fighter) -> void:
			if target==f and c.pending.size()==1:
				var q: Dictionary = c.pending.values().front()
				observed.append(q.p)
				f.set_armor_pieces([])
				f.set_armor_pieces(["lorica","manica","greaves"])
		c.body_affected.connect(observe,CONNECT_ONE_SHOT)
		t.check(await until(HZ,func():return not hits.is_empty()),"real bead struck the wearer")
		await Kit.steps(self,HZ/3)
		t.check(observed.size()==1 and hits.size()==1 and hits.front().part==observed.front(),"same original event and limb")
		t.check(not notes.has("fitted") and not notes.has("shard"),"no bell or shard on the newly equipped set")
	await Kit.close(self,m)


func test_a_running_wizard_rings_his_own_bell() -> void:
	await _bell_race("run")


func test_stopping_on_the_warning_stops_the_fling() -> void:
	await _bell_race("stop")


func test_air_resets_the_swing_before_contact() -> void:
	await _bell_race("gust")


func test_a_real_wall_plays_only_one_last_note() -> void:
	await _bell_race("wall")


func test_a_running_wizard_can_bank_at_short_range() -> void:
	await _bell_race("wall",2.11)


func _bell_race(case_: String,wall_distance := 2.78) -> void:
	var m := await duel()
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if not windy_paid(c,ID,"bolt"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = c.told
	var fitted := await until(HZ,func():return notes.has("fitted"))
	if not t.check(fitted and is_instance_valid(c) and c.bells.size()==1 and hits.size()==1 and is_zero_approx(f.armor_weight()),"one real contact on a robed wizard"):
		print("NO_BELL ",notes.keys()," at ",f.torso.global_position)
		await Kit.close(self,m)
		return
	var q: Dictionary = c.bells.front()
	var p: VoxelPart = q.a.p
	t.check(is_instance_valid(q.a.cloth) and q.a.cell.is_empty() and p==hits[0].part and q.a.cloth==ClothLayer.surface(p,false),"the robe carrying the paid bell")
	var id: int = c.get_instance_id()
	var events := []
	c.home.said.connect(func(actor: Node,what: String):
		if actor.get_instance_id()==id and what in ["winding","peal","bank_wall","brake","hushed"]:
			events.append([what,Engine.get_physics_frames(),f.down_timer]))
	await Kit.steps(self,70)
	t.check(not notes.has("winding") and not notes.has("peal"),"the initial impact cannot charge itself")
	var heading := Vector3.RIGHT
	var start := Knockback.com(f)
	var wall_at := start+heading*wall_distance
	if case_=="wall":
		flue_cover(m.court,Vector3(wall_at.x,1.35,wall_at.z),Vector3(0.24,2.70,3.6))
	ci.move_axis = Vector2(heading.dot(ci.cam.flat_right()),heading.dot(ci.cam.flat_forward()))
	var warned := await until(HZ*2,func():return notes.has("winding"))
	if not t.check(warned and not notes.has("peal") and is_instance_valid(c),"the warning precedes the launch"):
		print("NO_WARNING ",notes.keys()," at ",f.torso.global_position," intent ",m.wizard(1).move_world," vel ",Knockback.com_velocity(f)," body ",p.part_name)
		await Kit.close(self,m)
		return
	if case_ in ["stop","gust"]:
		if case_=="gust":
			c.gust(p.global_position,0.47)
			await Kit.steps(self,58)
		ci.move_axis = Vector2.ZERO
		await Kit.steps(self,HZ)
		t.check(notes.has("brake" if case_=="stop" else "hushed") and not notes.has("peal") and not notes.has("bank_wall"),"braking or blowing out the bell leaves the wizard in control")
	else:
		var launched := await until(HZ,func():return notes.has("peal"))
		ci.move_axis = Vector2.ZERO
		var at := Knockback.com(f)
		if t.check(launched,"one forward launch"):
			t.check(notes.peal.part==str(p.part_name) and notes.peal.way.dot(heading)>0.8 and notes.peal.at.distance_to(p.to_global(q.a.cloth.lay.pos[q.a.seed]))<0.13,"kick follows the actual cloth patch and the runner's direction")
			var peak := 0.0
			var back := 0.0
			var high := 0.0
			for k in HZ:
				await Kit.steps(self,1)
				var d := Knockback.com(f)-at
				peak = maxf(peak,d.x)
				high = maxf(high,d.y)
				back = maxf(back,peak-d.x)
			print("BELL_RUN ",case_," start ",start," at ",at," peak ",Vector3(peak,high,back)," events ",events," part ",p.part_name)
			t.check(events.filter(func(e):return e[0]=="peal").size()==1,"one kick per wearer")
			if case_=="wall":
				var banks := events.filter(func(e):return e[0]=="bank_wall")
				if t.check(banks.size()==1 and notes.has("bank_wall"),"one bank"):
					t.check(absf(notes.bank_wall.at.x-(wall_at.x-0.12))<0.06 and notes.bank_wall.normal.x < -0.8 and back>0.10,"bank on the actual wall")
					t.check(banks[0][2]<events[1][2],"no new fall timer")
					if wall_distance<2.5:
						t.check(back>0.25,"the body clears the wall even with little room to launch")
			else:
				t.check(peak>1.4 and high>0.19 and not notes.has("bank_wall"),"open lane and a real airborne arc")
			t.check(await until(3*HZ,func():return f.state=="stand") and f.alive,"the wearer recovers")
	t.eq(hits.size(),1,"no new wound from the launch or the wall")
	await Kit.close(self,m)
