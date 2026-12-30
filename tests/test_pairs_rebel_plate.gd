extends "res://tests/root_floor_kit.gd"
const ID := "rebel_plate"
const ORDER := "metal+animation"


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



func _turn(case_: String) -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var bare := case_ in ["tap","silence","spark"]
	f.set_armor_pieces([] if bare else ["lorica","manica","greaves"])
	var own := []
	if case_=="full":
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(seat)
			own.append(seat)
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="full":
			await Kit.steps(self,HZ)
			t.check(notes.has("full") and not notes.has("rebel") and not hits.is_empty(),"armour stays fitted and the actual slug still lands")
			t.check(not notes.has("tap") and hits.size()==1,"occupied slots cannot turn a covered plate into an extra bare-skin tap")
			for seat: Node in own:
				t.check(is_instance_valid(seat) and not seat.is_queued_for_deletion(),"no borrowed slot")
		elif bare:
			t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary wizard has no fittings")
			var seated := await until(HZ,func():return notes.has("pin"))
			if t.check(seated and is_instance_valid(c) and not c.changes.is_empty(),"an iron socket on unarmoured flesh"):
				var q: Dictionary = c.changes.values().front()
				var pin: SolidPieces.Piece = q.piece
				if not t.check(pin!=null and pin.fighter==f and pin.state==SolidPieces.LODGED and pin.owner_id==c.get_instance_id() and pin.caster==me and pin.cast==c.cast_id and hits.size()==1 and pin.part==hits[0].part,"the paid stud is embedded in the actual wounded limb"):
					await Kit.close(self,m)
					return
				var hole: Vector3 = pin.local*(Vector3.FORWARD*(pin.size_m*0.5-pin.depth))
				t.check(q.has("socket_local") and q.socket_local.is_equal_approx(hole),"the hammer starts at the seated socket")
				if case_=="tap":
					var cast_uid: int = c.get_instance_id()
					var origins := []
					c.home.said.connect(func(who: Node,event: String):
						if event=="tap" and who.get_instance_id()==cast_uid and pin.state==SolidPieces.LODGED:
							origins.append(pin.part.to_global(hole)))
					t.check(await until(HZ,func():return notes.has("tap")),"a visible hammer beats the same part")
					await Kit.steps(self,3)
					if t.check(hits.size()==2 and hits[0].part==hits[1].part,"a real second blow on the same body part"):
						t.check(notes.has("rap_point") and hits[1].h.point.is_equal_approx(notes.rap_point) and origins.size()==1 and notes.rap_point.is_equal_approx(origins[0]),"the impact follows the moving socket")
				else:
					c.felt("lightning" if case_=="spark" else "necromancy",q.at,0.34,1.0,c.ev.tip)
					await Kit.steps(self,HZ)
					t.check(not notes.has("tap") and hits.size()==1,"a stopped slug deals no later tap")
					t.check(notes.has("knocked_free" if case_=="spark" else "muted"),"counter resolves on the live object")
					if case_=="spark":
						t.check(pin.state!=SolidPieces.LODGED and (not is_instance_valid(c) or not c.changes.has(q.id)),"no late hammer on a lost pin")
		elif t.check(await until(HZ,func():return notes.has("rebel")),"an actual plate switches sides"):
			var q: Dictionary = c.rebels.values().front()
			t.check(q.body.gear.alive==0 and q.body.indices.size()>0 and q.body.wearer==f,"wearable removed once without copying cells")
			t.eq(q.seat.get_meta(&"raised_by"),me.get_instance_id(),"summon charged to caster")
			if case_=="frozen":
				var body: RigidBody3D = q.body
				var active: Dictionary = c.rebels
				body.freeze = true
				body.set_meta(&"ord_tk_held",m.wizard(1))
				var scale_ := 0.74
				body.gravity_scale = scale_
				await Kit.steps(self,HZ)
				t.check(active.is_empty() and not notes.has("rush") and not notes.has("swat"),"a taken plate cannot make a second attack")
				t.check(is_instance_valid(body) and body.freeze and is_equal_approx(body.gravity_scale,scale_) and hits.size()==1,"the new holder keeps its own physics")
				if is_instance_valid(body):
					body.remove_meta(&"ord_tk_held")
					body.gravity_scale = 1.0
					body.freeze = false
			elif case_=="release":
				c.felt("necromancy",q.body.global_position,0.35,1.0,c.ev.tip)
				t.check(notes.has("still") and c.rebels.is_empty(),"stilled before returning")
			else:
				t.check(await until(HZ,func():return notes.has("rush")),"one visible straight attack")
				await Kit.steps(self,HZ)
				t.check(notes.has("still") and hits.size()<=2,"evade or take one mass-limited swat")
			t.check(not is_instance_valid(q.seat) or q.seat.is_queued_for_deletion(),"the loose wearable does not retain a slot")
	await Kit.close(self,m)


func test_the_real_plate_leaves_its_socket() -> void:
	await _turn("plate")


func test_necromancy_stills_the_summon() -> void:
	await _turn("release")


func test_full_roster_leaves_the_piece_attached() -> void:
	await _turn("full")


func test_a_lodged_slug_taps_the_same_part() -> void:
	await _turn("tap")


func test_lightning_removes_the_little_hammer() -> void:
	await _turn("spark")


func test_silenced_iron_keeps_only_its_weight() -> void:
	await _turn("silence")


func test_a_newly_held_plate_does_not_take_its_old_swing() -> void:
	await _turn("frozen")


func test_a_blocked_spring_drops_its_weight_and_cannot_restart() -> void:
	await _spring_lane(true)


func test_a_nearby_wall_does_not_cancel_a_clear_spring() -> void:
	await _spring_lane(false)


func test_pressing_the_spring_against_stone_after_one_tap_saves_the_second() -> void:
	await _spring_lane(true,true)


func _spring_lane(block: bool,late := false) -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if not windy_paid(c,ID,"bolt"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = c.told
	var active: Dictionary = c.changes
	var seated := await until(HZ,func():return notes.has("pin"))
	if not t.check(seated and active.size()==1 and hits.size()==1 and is_zero_approx(f.armor_weight())
			and f.armor_cells(f.by_name.keys()).all==0,"one real hit on an unarmoured wizard"):
		await Kit.close(self,m)
		return
	var q: Dictionary = active.values().front()
	var pin: SolidPieces.Piece = q.piece
	var limb: VoxelPart = q.p
	var kg: float = q.weight
	var loaded := limb.mass
	# Introduce cover only after the iron is seated and the spring is moving.
	await Kit.steps(self,8)
	if not t.check(is_instance_valid(c) and active.has(q.id) and kg>0.0 and pin!=null and pin.state==SolidPieces.LODGED
			and pin.fighter==f and pin.part==limb and limb==hits[0].part and pin.caster==m.wizard(0).f
			and pin.owner_id==c.get_instance_id() and pin.cast==c.cast_id and q.has("spring_axis")
			and not notes.has("tap") and not notes.has("spring_jammed"),"live spring on the paid entry wound"):
		await Kit.close(self,m)
		return
	if late:
		c.quiet = true
		var first := []
		var second := []
		c._jack(first,q)
		var preview := q.duplicate()
		preview.tap_at = c.age
		c._jack(second,preview)
		t.check(not first.is_empty() and first==second,"reduced motion keeps a still glove without changing play")
		if not t.check(await until(HZ,func():return notes.has("tap")) and active.has(q.id),"first knock before the escape"):
			await Kit.close(self,m)
			return
		await Kit.steps(self,3)
		t.check(hits.size()==2 and hits[1].part==limb and notes.tap==1,"one real tap already landed")
	var axis: Vector3 = q.spring_axis
	t.check(axis.is_normalized(),"global spring axis has unit length")
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.9 else Vector3.RIGHT).normalized()
	var at: Vector3 = q.at+axis*0.20
	var wall := flue_cover(m.court,at if block else at+side*0.41,Vector3.ONE*0.15)
	if block:
		var before := 1 if late else 0
		var jammed := await until(HZ,func():return notes.has("spring_jammed") or notes.get("tap",0)>before)
		t.check(jammed and notes.get("spring_jammed",-1)==q.id and notes.get("tap",0)==before,"cover catches the extended head before its knock")
		t.check(notes.get("released",-1)==q.id and not active.has(q.id) and pin.state!=SolidPieces.LODGED
			and is_equal_approx(limb.mass,loaded-kg),"the actual stud and its weight leave on the jam tick")
		wall.queue_free()
		await Kit.steps(self,ceili(HZ*(Tuning.f("metal.lodge_s")+0.15)))
		t.check(hits.size()==1+before and notes.get("tap",0)==before and notes.has("rap_point")==late
			and is_equal_approx(limb.mass,loaded-kg),"removing cover cannot restart the hammer or subtract its mass twice")
		if is_instance_valid(c):
			var out := []
			c.details(out)
			t.check(out.is_empty(),"no spring geometry remains on the released limb")
	else:
		t.check(await until(HZ,func():return notes.has("tap")),"the unobstructed head finishes its stroke")
		await Kit.steps(self,3)
		t.check(not notes.has("spring_jammed") and hits.size()==2 and hits[1].part==limb
			and notes.has("rap_point") and hits[1].h.point.is_equal_approx(notes.rap_point),"a nearby wall preserves the real second blow")
	await Kit.close(self,m)


func test_uppercut_in_the_open_and_one_real_hat() -> void:
	await _prize_fight(false)


func test_wall_bank_costs_no_extra_hit_or_down_time() -> void:
	await _prize_fight(true)


func _prize_fight(wall: bool) -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	await Kit.steps(self,5)
	var wall_x := 5.34
	var stone: StaticBody3D
	if wall:
		stone = flue_cover(m.court,Vector3(wall_x,1.25,f.torso.global_position.z-0.31),Vector3(0.23,2.5,2.25))
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if not windy_paid(c,ID,"bolt"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = c.told
	var cast_uid: int = c.get_instance_id()
	var events := []
	c.home.said.connect(func(cast_: Node,label: String):
		if cast_.get_instance_id()==cast_uid and label in ["uppercut","ropes","brim_flip","hat_pop"]:
			events.append([label,f.down_timer,Engine.get_physics_frames()]))
	if not t.check(await until(HZ*2,func():return notes.has("tap")) and is_instance_valid(c) and not notes.has("uppercut") and notes.tap==1,"the jab leaves time to scrape off the pin"):
		await Kit.close(self,m)
		return
	var q: Dictionary = c.changes.values()[0]
	var one := q.duplicate()
	one.beats = 0
	one.tap_at = c.age+Tuning.f("combo.turncoat.tap_s")*0.30
	var two := one.duplicate()
	two.beats = 1
	t.check(c._inflate(one)>1.8 and c._inflate(two)>3.0,"the second wind is visibly bigger than the jab")
	if not t.check(await until(HZ,func():return notes.has("uppercut")),"the paid second punch launches a standing opponent"):
		await Kit.close(self,m)
		return
	var launch: Dictionary = notes.uppercut
	var origin := Knockback.com(f)
	var reach := 0.0
	var lift := 0.0
	var hat := m.wizard(1).hat
	var hat_base := hat.body_.global_position if is_instance_valid(hat) and is_instance_valid(hat.body_) else Vector3.ZERO
	var flip := 0.0
	var back := 0.0
	for step in HZ:
		await Kit.steps(self,1)
		var travel := Knockback.com(f)-origin
		reach = maxf(reach,travel.x)
		lift = maxf(lift,travel.y)
		if notes.has("ropes"):
			back = maxf(back,reach-travel.x)
		if notes.has("brim_flip") and is_instance_valid(hat.body_):
			flip = maxf(flip,hat.body_.global_position.y-hat_base.y)
	t.check(hits.size()==3 and hits[2].part==hits[0].part and hits[2].h.point.distance_to(launch.at)<0.06,"the actual final tap on the same part, no bonus attack")
	t.check(events.filter(func(e):return e[0]=="uppercut").size()==1 and launch.limit<=Tuning.f("combo.max_push") and lift>0.23,"one capped uppercut")
	if wall:
		var banks := events.filter(func(e):return e[0]=="ropes")
		if t.check(banks.size()==1 and notes.has("ropes"),"one solver-confirmed bank off the wall"):
			t.check(absf(notes.ropes.at.x-(wall_x-0.115))<0.05 and notes.ropes.normal.x < -0.9 and back>0.08,"the throw rebounds off the struck face")
			t.check(banks[0][1]<events[0][1] and banks[0][2]>events[0][2],"the bank does not reset the down timer")
	else:
		t.check(reach>1.5 and not notes.has("ropes"),"a clear lane throws the body forwards without a false wall")
		if notes.has("brim_flip"):
			t.check(is_instance_valid(hat.body_) and notes.brim_flip==hat.body_.get_instance_id() and flip>0.5,"the existing dropped hat pops up and spins")
	t.check(await until(3*HZ,func():return f.state=="stand") and f.alive and hits.size()==3,"the wizard can recover without another hit")
	print("RINGSIDE ",wall," peak ",Vector3(reach,lift,back)," events ",events," hat ",flip," state ",f.state)
	await Kit.close(self,m)
