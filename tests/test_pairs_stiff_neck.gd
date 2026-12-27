extends "res://tests/pair_robe_kit.gd"
const BATCH := ["stiff_neck"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("stiff_neck")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.stiff_neck)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_body_turn_is_capped_while_camera_pen_and_ward_aim_stay_free() -> void:
	var m := await plain({"book":wide()})
	await lane(m,6.0)
	var w := m.wizard(0)
	var f := w.f
	var ci := m.court.caster
	var c := await rival_casts(m,BOOK.stiff_neck)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a rival's paid ice lens"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("collar")), "the warning sits on the living brow"):
			var body := w.face_yaw
			var yaw := ci.cam.yaw
			var pitch := ci.cam.pitch
			var rel := Vector2(-344.0,-37.0)
			var k := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")) * (1.0 - ci.arm_load)
			ci.look(rel)
			t.check(absf(angle_difference(ci.cam.yaw,yaw-rel.x*k)) < 0.0001 and is_equal_approx(ci.cam.pitch,pitch-rel.y*k), "unmodified look yaw and pitch")
			var new_aim := ci.cam.look_dir()
			await Kit.steps(self,5)
			var moved := absf(angle_difference(body,w.face_yaw))
			var limit := float(f.get_meta(&"frost_turn_rps",0.0))
			t.check(moved > 0.001 and moved <= limit*7.0/HZ, "only the physical turn is slowed")
			t.check(new_aim.is_equal_approx(ci.cam.look_dir()) and absf(angle_difference(w.face_yaw,ci.cam.yaw)) > 0.05, "aim stays where the player put it")
			var shield := DuelWard.of_fighter(f)
			t.check(is_instance_valid(shield) and shield.facing().is_equal_approx(ci.cam.flat_forward()),"Ward still faces the player's aim")
			ci.press(ci.wand_hand())
			await Kit.steps(self,1)
			if t.check(ci.drawing,"a collar cannot take the drawing hand"):
				var old := ci.pen
				var line := Vector2(18.0,-12.0)
				var travel := line*(1.0-ci.arm_load)
				ci.look(line)
				t.check((ci.pen-old).is_equal_approx(travel),"unmodified drawing displacement")
				ci.cancel("test_end")
			pairs_of(m).touch("fire","burn",f.head.global_position)
			t.check(events.has("thawed") and not f.has_meta(&"frost_turn_rps") and f.head.frozen_until <= VoxelPart.clock(),"fire releases the actual joint")
			var after := ci.cam.look_dir()
			await Kit.steps(self,4)
			t.check(after.is_equal_approx(ci.cam.look_dir()),"no stored turn applied to the camera")
	await Kit.close(self,m)


func _knock(f: Fighter, strength: float, blade := false) -> HitEvent:
	var h := HitEvent.new()
	h.caster_id = 0
	h.spell_name = "bolt"
	h.school = "blades" if blade else "earth"
	h.kind = "cut" if blade else "blunt"
	h.velocity = Vector3.RIGHT * strength
	h.normal = Vector3.LEFT
	h.mass_kg = 1.0
	h.point = f.head.to_global(f.head.ca)
	h.can_sever = true
	return h


func test_large_requires_a_separate_visible_hit_at_the_neck_itself() -> void:
	var m := await duel()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.stiff_neck,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before,"paid collar"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("collar")), "frost arrived"):
			var rule: Dictionary = Tuning.value("lab.frostbite")
			var large := float(rule.large_J)
			var early := _knock(f,large)
			t.check(not c.qualifies(early,f,f.head) and not f.head.severed,"the frost gives visible warning before the follow-up")
			await Kit.steps(self,ceili(float(c.cfg.show_s)*HZ)+3)
			var strike := _knock(f,large)
			var blade := _knock(f,large,true)
			var lesser := _knock(f,float(rule.medium_J))
			t.check(c.qualifies(strike,f,f.head) and c.qualifies(blade,f,f.head),"large blunt and large blade at the neck")
			t.check(not c.qualifies(lesser,f,f.head) and not c.qualifies(strike,f,f.torso),"a medium hammer and a trunk hit both fail")
			blade.point = f.head.global_position + UP * f.head.half_ext.y * 0.87
			t.check(not c.qualifies(blade,f,f.head),"the forehead is not the frozen seam")
			for passive: String in ["rune","wall","raise","rain","summon","debris","imbue"]:
				strike.spell_name = passive
				t.check(not c.qualifies(strike,f,f.head), passive + " cannot shatter a neck")
			strike.spell_name = "bolt"
			strike.set_meta(&"severed_part","arm")
			t.check(not c.qualifies(strike,f,f.head),"a spent sever cannot transfer to this joint")
			var hit := _knock(f,large)
			hit.set_meta(&"bone_safe",true)
			hit.set_meta(&"school_trial",true)
			var head := f.head
			HitQueue.current.push(hit,f,head,large,hit.point,972,Vector3.RIGHT)
			t.check(await until(HZ/2,func(): return events.has("snapped")), "a separate queued heavy blow breaks this collar")
			t.check(head.severed and SpellHits.severed_once(hit) and not f.has_meta(&"frost_turn_rps"),"one real detached head, no stale movement token")
	await Kit.close(self,m)


func test_beam_cannot_extend_its_control_or_take_more_than_one_budget() -> void:
	var m := await duel()
	await lane(m,5.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.stiff_neck,"beam",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"a paid continuous gaze"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("collar")), "beam makes the first collar"):
			var q: Dictionary = c.collars[f.get_instance_id()]
			var deadline := float(q.end)
			await Kit.steps(self,HZ/2)
			t.check(float(q.end) == deadline and int(q.beats) <= int(c.cfg.beam_limit),"a held gaze cannot buy extra control")
			t.check(c.left_for(f) >= -0.0001 and f.alive and not f.head.severed,"beam budget and head are intact")
			await Kit.steps(self,2*HZ)
			t.check(not f.has_meta(&"frost_turn_rps") and not f.has_meta(&"frost_turn_owner"),"the body turns normally again")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_light_or_looking_away_denies_the_collar() -> void:
	for arc: bool in [false,true]:
		var m := await duel()
		await lane(m,6.2)
		var f := m.wizard(1).f
		if not arc:
			aim_at(m,f.torso.global_position + Vector3.RIGHT * 3.8,1)
		var c := await cast_pair(m,BOOK.stiff_neck,"bolt",f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(),"an actual moving ice lens"):
			var events: Dictionary = c.told
			if arc:
				pairs_of(m).touch("light","flash",c.thrown[0].pos)
			await Kit.steps(self,HZ)
			t.check(events.has("deflected" if arc else "passed") and not events.has("collar") and not f.has_meta(&"frost_turn_rps"),"no contact after a counter")
		await Kit.close(self,m)
