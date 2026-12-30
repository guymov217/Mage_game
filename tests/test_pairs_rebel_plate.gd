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
