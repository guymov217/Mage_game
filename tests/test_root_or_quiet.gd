extends "res://tests/duel_a_kit.gd"
## Same local lane and floor aim. Compare two plans against two different
## intentions, then use the other hand to recover a paid, stored Fire Bolt.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Route := preload("res://tests/spell_route.gd")
const HZ := 120
const RUN := 90
const REACT := 18
const SIGNS := {"nature":"Y", "sound":"three_arcs"}


func _aim(cam: MagisterCam, at: Vector3) -> void:
	for i in 7:
		var delta := at - cam.global_position
		cam.yaw = atan2(delta.x, delta.z)
		cam.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
		cam.place(0.0)


func _tap(ci: CasterInput) -> void:
	var hand := ci.wand_hand()
	ci.press(hand)
	ci.unpress(hand)


func _charge(ci: CasterInput, ids: Array, school: String) -> CastEvent:
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var path := pen.draw({"symbols":ids, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
	var hand := ci.wand_hand()
	ci.press(hand)
	var i := 1
	var until := maxf(path.released_at,path.times[path.size()-1])
	for tick in range(1,ceili(until*HZ)+1):
		while i < path.size() and path.times[i] <= float(tick)/HZ:
			ci.look(path.points[i] - path.points[i-1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(hand)
	await get_tree().physics_frame
	if not t.check(ci.charged(), "stored "+school+" Bolt from real samples"):
		return null
	var ev := ci.caster.charge.ev as CastEvent
	var seen := []
	for g in ev.result.glyphs:
		seen.append(g.symbol)
		t.eq(g.polarity, RecognitionResult.Polarity.NORMAL, "forward strokes")
	t.eq(seen,ids,"actual repeated school or single reply")
	t.eq([ev.spec.subject,ev.spec.payload],[school,school if ids.size()==2 else ""],"recipe")
	t.check(ev.caster == ci.wizard and ev.spec.form == "bolt" and ev.spec.copies == 1 \
			and ev.spec.quality == RecognitionResult.Quality.CLEAN and not ev.result.echo \
			and not ev.spec.homing and not ev.spec.backfire and ev.spec.bounces == 0,"one clean aimed Bolt")
	t.check(ev.mana_before > ev.mana_after and absf(ev.mana_before-ev.mana_after-ev.spec.mana_cost)<0.001 \
			and ev.blood_debt == 0.0,"one full charge price before firing")
	return ev


func _answer(m: DuelMatch, w: Route.Witness, row: Dictionary, reply: CastEvent, tick: int) -> void:
	var other: CasterInput = m.inputs[1]
	var shots := []
	other.caster.cast.connect(func(ev: CastEvent):
		shots.append({"ev":ev, "tick":Engine.get_physics_frames()-tick, "quiet":other.trial_guard}))
	while Engine.get_physics_frames() < tick + REACT:
		await get_tree().physics_frame
	if not t.check(other.charged() and other.caster.charge.ev == reply and not other.ward_held() \
			and other.holds.is_empty(), "same paid Fire Bolt waiting at click"):
		return
	row.click_ticks = Engine.get_physics_frames()-tick
	row.quiet_at_click = other.trial_guard
	_tap(other)
	row.initially_blocked = shots.is_empty()
	t.eq(row.click_ticks, REACT, "same 150 ms reply at 120 Hz")
	t.eq(row.quiet_at_click, row.school == "sound", "only Sound inhibits the wand")
	t.eq(row.initially_blocked, row.school == "sound", "first actual fire click")
	if row.school == "sound":
		if not t.check(other.charged() and other.caster.charge.ev == reply and not reply.auto_fired,
				"refused click did not consume the stored shot"):
			return
		if row.mode == "cleanse":
			# The original floor contact has already happened. Defending
			# now can only cleanse the resonance, never intercept the Bolt.
			await Kit.steps(self,18)
			var free := 1-other.wand_hand()
			other.press(free)
			await Kit.steps(self,12)
			t.check(other.ward_held() and not other.wizard.tip_light_off and other.charged(),"Ward broke silence")
			other.unpress(free)
			await Kit.steps(self,8)
			t.check(not other.ward_held() and not other.trial_guard and shots.is_empty(),"clear to retry")
			row.retry_ticks = Engine.get_physics_frames()-tick
			_tap(other)
	for i in HZ*2:
		if not shots.is_empty():
			break
		await get_tree().physics_frame
	if not t.check(shots.size()==1 and shots[0].ev == reply and w.releases.size()==2 and w.releases[1]==reply \
			and reply.slot==1 and not other.charged(),"original Fire Bolt actually left exactly once"):
		return
	row.reply_ticks = shots[0].tick
	row.quiet_at_fire = shots[0].quiet
	row.reply_mana = snappedf(reply.mana_before-reply.mana_after,0.0001)
	row.auto = reply.auto_fired
	if row.school == "sound" and row.mode == "ready":
		var life := Tuning.f("casting.charge_max_s")
		t.check(row.auto and row.reply_ticks>REACT and absf(reply.fired_at-reply.charged_at-life)<=1.01/HZ,
			"silence delays a click but cannot destroy the automatic release")
	else:
		t.check(not row.auto and row.reply_ticks == row.get("retry_ticks",REACT),"manual shot on the accepted click")


func _play(m: DuelMatch, row: Dictionary) -> void:
	var c := m.court
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	var other: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	var a := (c.spawns[0] as Marker3D).global_position
	var b := (c.spawns[1] as Marker3D).global_position
	f.teleport(a.lerp(b,0.5)) # fixture only, before the bow plants either pair of feet
	if not t.check(await Kit.fight(self,m),"two-seat local laboratory"):
		return
	await Kit.steps(self,48)
	var w := Route.Witness.new()
	w.watch(m)
	var floor_hits := []
	var damage := []
	c.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
		if p.cast == w.serial_before+1 and hit.first:
			floor_hits.append({"piece":p, "normal":hit.normal, "at":hit.at, "body":hit.body, "collider":hit.collider}))
	c.hits.landed.connect(func(hit: HitEvent, victim: Fighter, part: VoxelPart, _result: Dictionary):
		if hit.caster_id == 0:
			damage.append({"school":hit.school,"form":hit.spell_name,"part":str(part.part_name),
				"slot":victim.slot,"trial":hit.has_meta(&"school_trial"),
				"ns":snappedf(hit.velocity.length()*hit.mass_kg,0.001)}))
	_aim(c.magister,f.torso.global_position)
	var symbol: String = SIGNS[row.school]
	var ev := await _charge(c.caster,[symbol,symbol],row.school)
	if ev == null:
		return
	var hint := Picker.bolt_hint([symbol,symbol])
	t.check(not hint.is_empty() and c.hud.caption_text().contains(hint),"advice for the real paid double")
	var reply: CastEvent
	if row.mode != "run":
		_aim(other.cam,m.wizard(0).f.torso.global_position)
		reply = await _charge(other,["M"],"fire")
		if reply == null:
			return
	await Kit.steps(self,15)
	var start := f.torso.global_position
	# An oblique floor strike keeps the outgoing piece clear of the
	# legs even if it glances off the paving. Both fields must still
	# reach the torso; never count a later physical hit as a slowdown.
	var aim := start + Vector3.BACK*1.0 + Vector3.LEFT*1.25
	aim.y = 0.0
	_aim(c.magister,aim)
	row.range_m = snappedf(start.distance_to(m.wizard(0).f.torso.global_position),0.001)
	if row.mode == "run":
		other.move_axis = Vector2(Vector3.RIGHT.dot(other.cam.flat_right()),Vector3.RIGHT.dot(other.cam.flat_forward()))
	_tap(c.caster)
	var fired := Engine.get_physics_frames()
	var p := w.trial_body
	if not t.check(w.strokes == [ev.stroke] and w.refused.is_empty() and w.casts == [ev] and w.releases == [ev] \
			and ev.slot == 0 and not ev.auto_fired and ev.fired_at > ev.charged_at and w.fired_tick == fired \
			and p != null and p.cast == w.serial_before+1 and p.cast == w.lab.serial and p.owner_id == p.cast \
			and p.caster == m.wizard(0).f and p.school == row.school and p.has_meta(&"school_trial"),"one paid launch"):
		return
	row.mana = snappedf(ev.mana_before-ev.mana_after,0.0001)
	row.aim_error_m = snappedf(ev.lock_point.distance_to(aim),0.001)
	t.check(absf(row.range_m-6.0)<0.10 and row.aim_error_m<0.15,"same crosshair and six-metre firing lane")
	for i in RUN:
		if w.contacts.has(p):
			break
		await get_tree().physics_frame
	if not t.check(w.contacts.has(p) and floor_hits.size()==1 and floor_hits[0].piece==p and not p.ward_hit,
			"original Bolt reached the floor"):
		return
	var contact: Dictionary = floor_hits[0]
	var spot: Vector3 = contact.at
	var ray := PhysicsRayQueryParameters3D.create(spot+Vector3.UP*0.2,spot-Vector3.UP*0.2,VoxelPart.LAYER_WORLD)
	var paving := c.get_world_3d().direct_space_state.intersect_ray(ray)
	row.flight_ticks = w.contacts[p].travel_ticks
	row.foe_m = snappedf(spot.distance_to(f.torso.global_position),0.001)
	row.strength = w.strengths[0] if not w.strengths.is_empty() else 0.0
	if not t.check(not contact.body and contact.normal.y>0.7 and absf(spot.y)<0.2 and contact.collider!=null \
			and paving.get("collider")==contact.collider and row.foe_m<float(w.lab.cfg.radius_m) \
			and w.reactions==[row.school] and row.strength>0.0 and damage.is_empty(),"one close terrain response"):
		return
	if row.mode == "run":
		row.speed_at_floor_mps = snappedf(Knockback.com_velocity(f).x,0.001)
		row.side_at_floor_m = snappedf(f.torso.global_position.x-start.x,0.001)
		row.min_speed_mps = row.speed_at_floor_mps
		while Engine.get_physics_frames() < fired+RUN:
			await get_tree().physics_frame
			row.min_speed_mps = minf(row.min_speed_mps,snappedf(Knockback.com_velocity(f).x,0.001))
		row.walk_ticks = Engine.get_physics_frames()-fired
		row.side_m = snappedf(f.torso.global_position.x-start.x,0.001)
		row.quiet = other.trial_guard
		var held := other.move_axis.length()
		other.move_axis = Vector2.ZERO
		t.eq(row.quiet,row.school=="sound","Sound reaches the runner without taking his feet")
		# The root can actually reverse a running body. Validate the
		# approach before activation, then keep signed end displacement.
		t.check(row.walk_ticks==RUN and held>0.99 and row.speed_at_floor_mps>0.7 \
			and row.side_at_floor_m>0.05 and not other.ward_held(),"equal input and real approach before control")
		if row.school == "nature":
			t.check(w.lab.ready_at.has(f.slot) and w.lab.forces.fields.size()==1 and w.lab.forces.fields[0].spent,
				"running activated the root once")
		else:
			t.check(row.side_m>0.25 and row.min_speed_mps>0.0,"silenced runner kept advancing")
	else:
		await _answer(m,w,row,reply,fired+int(row.flight_ticks))
	row.body_hits = damage
	t.eq(w.lab.serial,p.cast,"one lab ticket")
	t.eq(w.casts,[ev],"one attack")
	t.eq(w.reactions,[row.school],"one reaction")
	t.check(damage.is_empty(),"no subsequent body blow from the attacking caster")


func _case(school: String, mode: String) -> Dictionary:
	var sym: String = SIGNS[school]
	var row := {"school":school,"mode":mode}
	var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,"clear_lane":true,
		"school_symbols":[sym,sym],"foe":"dummy","arena":"courtyard","seed":7,
		"headless":true,"round_s":120.0,"final_test_at_s":110.0})
	await _play(m,row)
	await Kit.close(self,m)
	print("ORDAN_ROOT_QUIET ",JSON.stringify(row))
	return row


func test_nature_costs_a_runner_ground_but_sound_does_not() -> void:
	var root := await _case("nature","run")
	var quiet := await _case("sound","run")
	if root.has("side_m") and quiet.has("side_m"):
		t.check(quiet.side_m-root.side_m>0.05 and quiet.min_speed_mps>root.min_speed_mps,
			"Nature reduced both speed and actual progress over the same walk")


func test_sound_delays_a_ready_fire_bolt_but_nature_does_not() -> void:
	var root := await _case("nature","ready")
	var quiet := await _case("sound","ready")
	if root.has("reply_ticks") and quiet.has("reply_ticks"):
		t.check(quiet.reply_ticks>root.reply_ticks and is_equal_approx(root.reply_mana,quiet.reply_mana),
			"the same paid reply left later under Sound")


func test_ward_after_silence_allows_a_manual_retry() -> void:
	await _case("sound","cleanse")
