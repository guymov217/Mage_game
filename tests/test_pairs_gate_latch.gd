extends "res://tests/root_floor_kit.gd"
const ID := "gate_latch"
const ORDER := "metal+alchemy"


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



func _gate(m,a: Vector3,kind: String) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.32,1.91,0.32)
	return Breakable.make(m.court,"ac_column",kind,a,0.0,box,UP*0.96,[],{},false,2.0)


func _passing(case_: String) -> void:
	var m := await duel()
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var cloth := case_ in ["cloth","dislodge"]
	f.set_armor_pieces([] if cloth else ["lorica","manica","greaves"])
	await Kit.steps(self,5)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if cloth:
			var id := f.get_instance_id()
			if t.check(await until(HZ,func():return notes.has("pin")) and c.hooks.has(id) and is_zero_approx(f.armor_weight()),"a real slug catches ordinary flesh without gear"):
				var q: Dictionary = c.hooks[id].pin
				var pin: SolidPieces.Piece = q.piece
				t.check(hits.size()==1 and hits[0].part==q.p and pin.part==q.p and pin in m.court.solid.lodged_on(f) and pin.owner_id==c.get_instance_id(),"the lodged slug follows the paid contact")
				t.check(not notes.has("slug_tug") and not notes.has("slug_catch"),"open flooring offers no pull")
				var gate := _gate(m,foot_of(f)+Vector3.BACK*1.04,"iron")
				if t.check(await until(HZ,func():return notes.get("slug_catch")==gate.get_instance_id()),"a real nearby iron fixture creates the warning"):
					t.check(not notes.has("slug_tug"),"no early tug")
					if case_=="dislodge":
						m.court.solid._fall_out(pin,true)
						await Kit.steps(self,HZ/4)
						t.check(not c.hooks.has(id) and not c.changes.has(q.id) and not notes.has("slug_tug"),"removing the lodged pin cancels and restores its weight before control")
					else:
						if t.check(await until(HZ,func():return notes.get("slug_tug")==gate.get_instance_id()),"one actual pull into the iron post"):
							t.check(not c.hooks.has(id) and c.tugged.has(id) and not RuneTrap.claim_control(f,0.1),"the same pin cannot renew the pull")
							c.spark(m.court.solid.world_xform(pin).origin,0.47)
							t.check(not c.changes.has(q.id) and pin.state!=SolidPieces.LODGED,"lightning knocks the spent slug out")
			await Kit.steps(self,HZ/4)
			t.check(hits.size()==1 and not notes.has("stone"),"a normal slug, no invented plate")
		elif t.check(await until(HZ,func():return notes.has("stone")),"a surviving piece of iron turns magnetic"):
			var q: Dictionary = c.stones.front()
			t.check(q.gear.ad.has("forge_owner") and c.catches.is_empty(),"open floor stays safe")
			if case_=="dash":
				var dash := DuelDodge.of_fighter(f)
				if t.check(dash!=null and await until(HZ,func():return dash.can_dash()),"the marked rival can still dash"):
					t.check(dash.dodge(Vector3.BACK) and DuelDodge.passing(f),"a real evasive pass")
					await Kit.steps(self,2)
					t.check(c.catches.is_empty() and c.stones.has(q) and q.gear.ad.get("forge_owner")==c.get_instance_id(),"the same exposed iron survives the dash without pulling")
					t.check(await until(HZ,func():return not DuelDodge.passing(f)),"the pass ended")
					t.check(c.stones.has(q) and hits.size()==1,"the persistent mark is still on the original plate")
				await Kit.close(self,m)
				return
			var gate := _gate(m,foot_of(f)+Vector3.BACK*1.04,"wood" if case_=="wood" else "iron")
			if case_=="wood":
				await Kit.steps(self,HZ/3)
				t.check(not notes.has("catch"),"wood has no purchase")
			elif t.check(await until(HZ,func():return notes.get("catch")==gate.get_instance_id()),"a gate catches the passing plate"):
				var id := f.get_instance_id()
				if t.check(c.catches.has(id),"actual hold on this body"):
					var row: Dictionary = c.catches[id]
					t.check(row.left<float(c.cfg.catch_mps) and not RuneTrap.claim_control(f,0.1),"bounded pull with shared control immunity")
					if case_=="counter":
						var centre: Vector3 = q.gear.p.to_global(q.gear.lp)
						c.unmake(centre+UP*0.04,0.35)
						t.check(notes.has("undone") and c.stones.is_empty() and not q.gear.ad.has("forge_owner"),"alchemy clears only its own material lease")
					elif case_=="strip":
						f.set_armor_pieces([])
						f.set_armor_pieces(["lorica","manica","greaves"])
						await Kit.steps(self,3)
						t.check(c.stones.is_empty() and not q.gear.ad.has("forge_owner"),"no substitution of new iron")
					elif case_=="smash":
						gate.queue_free()
						await Kit.steps(self,3)
						t.check(not c.stones.is_empty(),"the stone survives the missing gate")
					else:
						await Kit.steps(self,HZ)
						t.check(not c.stones.is_empty() and absf(float(row.end)-float(c.age))>0.12,"one catch with no automatic renewal")
					t.check(c.catches.is_empty() and hits.size()==1,"release without a new injury")
	await Kit.close(self,m)


func test_living_gate_catches_once() -> void:
	await _passing("pass")


func test_a_replacement_plate_is_clean() -> void:
	await _passing("strip")


func test_breaking_the_iron_ends_the_hold() -> void:
	await _passing("smash")


func test_alchemy_clears_the_plate() -> void:
	await _passing("counter")


func test_wooden_posts_are_not_magnets() -> void:
	await _passing("wood")


func test_cloth_cannot_become_an_iron_plate() -> void:
	await _passing("cloth")
	await _passing("dislodge")


func test_dodging_does_not_clean_an_existing_plate() -> void:
	await _passing("dash")
