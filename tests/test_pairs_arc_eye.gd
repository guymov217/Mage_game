extends "res://tests/conductor_kit.gd"
const ID := "arc_eye"
const ORDER := "lightning+light"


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


func _face(m: DuelMatch,seat: int,at: Vector3,away := false) -> void:
	var w := m.wizard(seat)
	var d := w.f.torso.global_position.direction_to(at)
	if away:
		d = -d
	w.face_yaw = atan2(d.x,d.z)
	if is_instance_valid(m.inputs[seat].cam):
		m.inputs[seat].cam.yaw = w.face_yaw


func _flash(case_: String) -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var f := m.wizard(2).f
	var witness := m.wizard(3).f
	var friend := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var other := gravity_hits(m,witness,ORDER)
	var a := f.torso.global_position
	_face(m,2,m.wizard(0).f.torso.global_position,true)
	_face(m,3,a,case_=="away")
	_face(m,1,a)
	var c := await cast_pair(m,BOOK[ID],"bolt",a,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("entry")),"one real burn"):
			var id := witness.get_instance_id()
			var manager := pairs_of(m)
			t.check(not manager.blinded(witness) and not manager.blinded(f),"a real warning before any loss of sight")
			t.check(not c.watched.has(friend.get_instance_id()) and not c.watched.has(f.get_instance_id()),"an ally and an averted victim are not witnesses")
			t.eq(c.watched.has(id),case_!="away","view sampled on the actual entry")
			if case_ in ["turn","away"]:
				_face(m,3,a,case_=="turn")
			elif case_=="control":
				t.check(RuneTrap.claim_control(witness,1.41),"reserve another control first")
			elif case_=="cancel":
				c.retire()
			elif case_=="friend":
				witness.set_meta(&"duel_side",0)
				witness.set_meta(&"duel_players",4)
			var frames := ceili(Tuning.f("combo.lt_light.delay_s")*HZ)+4
			await Kit.steps(self,frames)
			t.eq(manager.blinded(witness),case_ in ["seen","turn"],"no late retarget or control override")
			t.check(hits.size()==1 and other.is_empty(),"the watcher gets no free body hit")
			t.check(not manager.blinded(friend),"the observing teammate stays safe")
			t.eq(manager.blinded(m.wizard(0).f),case_!="cancel","direct aim saw the flash except when explicitly cancelled")
	await Kit.close(self,m)


func test_a_nearby_watcher_can_see_the_burn() -> void:
	await _flash("seen")


func test_looking_after_the_flash_is_safe() -> void:
	await _flash("away")


func test_looking_away_after_the_flash_is_too_late() -> void:
	await _flash("turn")


func test_immunity_is_respected_at_delivery() -> void:
	await _flash("control")


func test_retiring_the_cast_clears_the_warning() -> void:
	await _flash("cancel")


func test_no_stale_warning_after_a_team_change() -> void:
	await _flash("friend")


func _own_warning(case_: String) -> void:
	var m := await duel()
	await lane(m,5.23,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var p := foot_of(f)
	f.teleport(p+Vector3.BACK*3.72,true)
	var paid := gravity_hits(m,f,ORDER)
	var own := gravity_hits(m,me,ORDER)
	var manager := pairs_of(m)
	var c := await cast_pair(m,BOOK[ID],"rune",p)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"real waiting rune"):
		var notes: Dictionary = c.told
		var spot: Vector3 = c.trap.at
		var id := me.get_instance_id()
		if case_=="cover":
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.16,3.41,2.43)
			shape.shape = box
			wall.add_child(shape)
			wall.collision_layer = VoxelPart.LAYER_WORLD
			m.court.add_child(wall)
			wall.global_position = foot_of(me).lerp(spot,0.5)+UP*1.49
		_face(m,0,spot,case_=="away")
		await Kit.steps(self,HZ/2)
		t.check(not c.trap.is_empty() and not c.watched.has(id),"nothing before the foot arrives")
		f.teleport(spot,true)
		if t.check(await until(HZ,func():return notes.has("entry") and paid.size()==1),"real discharge on the crossing"):
			var witnessed := case_ in ["watch","dim"]
			t.eq(c.watched.has(id) and c.warnings.has(id),witnessed,"only the original clear gaze buys a warning")
			t.check(not manager.blinded(me) and own.is_empty(),"time to read it, no owner damage")
			if witnessed and c.warnings.has(id):
				var warning: Dictionary = c.warnings[id]
				t.check(warning.due>c.age and warning.f==me,"pending warning belongs to this caster")
				if case_=="dim":
					manager.touch("shadow","bolt",warning.at)
					t.check(notes.has("dimmed") and not c.warnings.has(id),"shadow snuffed the watched contact")
			_face(m,0,spot,witnessed)
			await Kit.steps(self,ceili(Tuning.f("combo.lt_light.delay_s")*HZ)+5)
			t.eq(manager.blinded(me),case_=="watch","turning then cannot invent or remove an exposure")
			if case_=="watch":
				var cap := float(Tuning.value("light.glare").limit_s)
				t.check(float(me.get_meta(&"pair_blind",-1.0))-manager.room.clock()<=cap,"regular short cap")
				t.check(await until(ceili(cap*HZ)+2,func():return not manager.blinded(me)),"vision restores itself")
			t.check(own.is_empty() and paid.size()==1,"no physical self-hit and no second strike")
	await Kit.close(self,m)


func test_camera_on_the_rune_risks_one_afterimage() -> void:
	await _own_warning("watch")


func test_avert_before_the_rune_fires() -> void:
	await _own_warning("away")


func test_cover_breaks_the_casters_sightline() -> void:
	await _own_warning("cover")


func test_shadow_on_the_pending_flash_protects_the_caster() -> void:
	await _own_warning("dim")
