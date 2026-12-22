extends "res://tests/duel_a_kit.gd"
## Real release, sweep and placed device in a six-metre School Lab.
## A projectile presented to that device is a separate physical fixture.
const Kit := preload("res://tests/duel_c_kit.gd")
const Route := preload("res://tests/spell_route.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Spring := preload("res://scripts/duel/spring_pair.gd")
const Look := preload("res://scripts/duel/spring_pair_art.gd")
const HZ := 120
const UP := Vector3.UP


func _aim(c: Courtyard, at: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var d := at - cam.global_position
		cam.yaw = atan2(d.x,d.z)
		cam.pitch = atan2(d.y,Vector2(d.x,d.z).length())
		cam.place(0.0)


func _plant(m: DuelMatch, w: Route.Witness, row: Dictionary) -> bool:
	var c := m.court
	var ci := c.caster
	var ids := ["omega","S"] if row.hanging else ["S","omega"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var path := pen.draw({"symbols":ids,"ending":"bolt","noise":0.0,"size":0.23,
		"speed":1.2,"comma_s":0.55,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size})
	_aim(c,w.foe.torso.global_position)
	await draw(c,path,ci.wand_hand())
	if not t.check(ci.charged() and w.strokes.size()==1 and w.refused.is_empty(),"one charged pair "+str(ids)):
		return false
	var ev := c.casting.charge.ev as CastEvent
	await frames(15)
	var goal := w.foe.torso.global_position
	row.range_m = snappedf(goal.distance_to(m.wizard(0).f.torso.global_position),0.001)
	if row.mode!="direct":
		goal = goal.lerp(m.wizard(0).tip(),0.5)
		goal.y = 0.0
	_aim(c,goal)
	await tap(c,ci.wand_hand())
	if not t.check(ev!=null and w.casts==[ev] and w.releases==[ev] and ev.stroke==w.strokes[0] \
			and ev.caster==m.wizard(0) and ev.slot==0 and ev.charged_at>=0.0 and ev.fired_at>ev.charged_at \
			and not ev.auto_fired and Spring.matches(ev),"one paid manual release "+str(ids)):
		return false
	row.order = [ev.spec.subject,ev.spec.payload]
	row.symbols = [ev.result.glyphs[0].symbol,ev.result.glyphs[1].symbol]
	row.mana = snappedf(ev.mana_before-ev.mana_after,0.0001)
	t.eq(row.symbols,ids,"normal S and omega in the requested order")
	t.check(absf(row.range_m-6.0)<0.10 and ev.lock_point.distance_to(goal)<0.45,"actual crosshair at six metres")
	t.check(row.mana>0.0 and absf(row.mana-ev.spec.mana_cost)<0.001 and ev.blood_debt==0.0,"real mana debit")
	var p := w.trial_body
	if not t.check(p!=null and is_instance_valid(w.lab.kiln) and w.effects.is_empty() \
			and p.cast==w.serial_before+1 and p.cast==ev.get_meta(&"spring_paving",-1) \
			and p.cast==p.owner_id and p.caster==ev.caster.f and p.form=="bolt" \
			and p.school==row.order[0] and p.has_meta(&"school_trial"),"one verified carrier"):
		return false
	row.cast = p.cast
	t.check(p.g==0.0 if row.hanging else p.g>0.0,"levitation flies straight and alchemy arcs")
	w.lab.launch(ev)
	t.check(w.lab.last_body==p and w.lab.serial==p.cast,"no replay or extra serial")
	for i in HZ:
		if w.contacts.has(p):
			break
		await Kit.steps(self,1)
	if not t.check(w.contacts.has(p) and not w.contacts[p].ward and w.reactions==row.order,"single ordered contact"):
		return false
	row.first_ticks = w.contacts[p].travel_ticks
	var kiln := w.lab.kiln
	if row.mode=="direct":
		row.result = "body" if w.contacts[p].hit_target else "miss"
		return t.check(w.contacts[p].hit_target and kiln.fields.is_empty() and not kiln.is_physics_processing(),
			"the original hit never also arms a device")
	if not t.check(not w.contacts[p].hit_target and kiln.fields.size()==1 and kiln.last.cast==p.cast \
			and kiln.last.result=="winding","one paid spring on a real flagstone "+str(kiln.last)):
		return false
	var device: Spring = kiln.fields[0].device
	var at := device.anchor
	row.at = [snappedf(at.x,0.001),snappedf(at.y,0.001),snappedf(at.z,0.001)]
	row.distance_m = snappedf((w.foe.torso.global_position-at).slide(UP).length(),0.001)
	t.check(device.hanging==row.hanging and absf(at.y)<0.1 and row.distance_m>2.0 and row.distance_m<4.0,
		"an actual crossing is required")
	t.check(kiln.covers(at)!=row.hanging and device not in c.solid.blade_walls,"only the deck masks the paving")
	await Kit.steps(self,50)
	if not t.check(kiln.last.result=="winding" and device not in c.solid.blade_walls,"no early activation"):
		return false
	await Kit.steps(self,7)
	return t.check(kiln.last.result=="armed" and (device in c.solid.blade_walls)==row.hanging,
		"full warning before arming either spring")


func _slab(c: Courtyard, pos: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	wall.add_child(collision)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(wall)
	wall.global_position = pos


func _walk(m: DuelMatch, device: Spring, row: Dictionary) -> void:
	var slot := 0 if row.mode=="owner" else 1
	var f := m.wizard(slot).f
	var ci: CasterInput = m.inputs[slot]
	var pane := DuelWard.of(m.wizard(slot))
	var last := device.last
	var way := (device.anchor-f.torso.global_position).slide(UP).normalized()
	var out := -way if row.hanging else UP
	if row.mode=="cover":
		if row.hanging:
			_slab(m.court,device.centre,Vector3(0.7,0.7,0.2))
		else:
			_slab(m.court,device.anchor+UP*2.40,Vector3(4.4,0.10,4.4))
	var hp := pane.hp
	ci.cam.yaw = atan2(way.x,way.z)
	ci.cam.pitch = -deg_to_rad(65.0) if row.mode=="ward" and not row.hanging else 0.0
	m.wizard(slot).face_yaw = ci.cam.yaw
	ci.move_axis = Vector2(0,1)
	var ward := false
	for i in 3*HZ:
		if row.mode=="ward" and not ward and i==48:
			ci.press(1-ci.wand_hand())
			ward = true
		await Kit.steps(self,1)
		if last.result!="armed":
			break
	ci.move_axis = Vector2.ZERO
	if ward:
		ci.unpress(1-ci.wand_hand())
	row.slot = last.slot
	row.result = last.result
	row.after_contact_s = snappedf(float(last.get("at_s",m.clock))-float(last.born),0.001)
	row.dv_requested_mps = snappedf((last.dv as Vector3).length(),0.001)
	row.ward_cost = snappedf(hp-pane.hp,0.01)
	if row.mode in ["cover","ward"]:
		t.eq(last.result,"blocked" if row.mode=="cover" else "ward","physical counter")
		t.check(last.dv==Vector3.ZERO and (not ward or (row.ward_cost>0.0 and last.slot==slot)),
			"no impulse through a cover or raised Ward")
		return
	if not t.check(last.result==("rebound" if row.hanging else "jump") and last.slot==slot,
			"the approaching wizard actually entered "+str(last)):
		return
	var peak := 0.0
	var fastest := -INF
	var start: Vector3 = last.pos
	for i in HZ:
		await Kit.steps(self,1)
		peak = maxf(peak,(f.torso.global_position-start).dot(out))
		fastest = maxf(fastest,Knockback.com_velocity(f).dot(out))
	row.in_mps = snappedf((last.before as Vector3).dot(way),0.001)
	row.out_mps = snappedf(fastest,0.001)
	row.excursion_m = snappedf(peak,0.001)
	var cfg: Dictionary = Tuning.value("party.lab")
	var bound := float(cfg.dv_mps if row.hanging else cfg.lift_mps)
	t.check((last.dv as Vector3).normalized().dot(out)>0.96 and row.dv_requested_mps<=bound+0.001,
		"one bounded push along the intended direction")
	t.check(row.in_mps>0.35 and fastest>0.15 and peak>(0.025 if row.hanging else 0.08),
		"a measured change of trajectory, not just a requested push")
	t.check(f.state=="stand" and f.on_ground,"no forced knockdown or endless flight")


func _projectile(m: DuelMatch, d: Spring, row: Dictionary) -> void:
	var last := d.last
	var axis := d.axis
	var at := d.centre
	var school := "gravity" if row.mode=="gravity" else "earth"
	var sender := m.wizard(1).f
	var ns := minf(float(last.budget)*0.5,5.0)
	var p := SpellPhysics.bolt({"cast":41051,"school":school,"caster":sender,"from":at+axis*1.2,
		"to":at,"speed":12.0,"size":0,"J":ns})
	if not t.check(p!=null and p.vel.dot(axis)<-11.99 and ns>0.0,"incoming fixture"):
		return
	var speed := p.vel.length()
	await Kit.steps(self,17)
	row.result = last.result
	row.fixture = school
	row.in_ns = snappedf(ns,0.001)
	row.out_ns = snappedf(p.vel.dot(axis)*p.mass_kg,0.001)
	row.returned = p.has_meta(&"spring_return")
	row.hits = p.hits
	t.check(p.caster==sender and p.cast==41051 and p.owner_id==41051 and p.age>0.1 and p.contacts==0 and p.hits==0,
		"same age progression, ownership and contact budget")
	if row.hanging and school=="earth":
		t.check(last.result=="return" and last.returned==p.get_instance_id() and p.get_meta(&"spring_return",-1)==row.cast \
			and p.vel.dot(axis)>11.99 and is_equal_approx(speed,p.vel.length()),"the original stone returns without extra speed")
	else:
		t.check(not row.returned and p.vel.dot(axis)<-11.99,"travels through without redirection")
		t.eq(last.result,"dispelled" if row.hanging else "armed","gravity cancels the bumper only")
		if not row.hanging:
			await Kit.steps(self,3*HZ)


func _trial(m: DuelMatch, row: Dictionary) -> void:
	var c := m.court
	c.caster.human = false
	c.caster.frame_clock = true
	c.magister.frame_clock = true
	var a := (c.spawns[0] as Marker3D).global_position
	var b := (c.spawns[1] as Marker3D).global_position
	m.wizard(1).f.teleport(a.lerp(b,0.5))
	if not t.check(await Kit.fight(self,m),"local School Lab"):
		return
	await Kit.steps(self,48)
	var w := Route.Witness.new()
	w.watch(m)
	var curtains := c.solid.blade_walls.size()
	if not await _plant(m,w,row) or row.mode=="direct":
		return
	var kiln := w.lab.kiln
	var d: Spring = kiln.fields[0].device
	if row.mode in ["stone","gravity"]:
		await _projectile(m,d,row)
	elif row.mode=="idle":
		var last := d.last
		await Kit.steps(self,3*HZ)
		row.result = last.result
		t.check(last.result=="expired" and last.slot==-1 and last.dv==Vector3.ZERO,"no passive radius kick")
	else:
		await _walk(m,d,row)
		t.check(w.landed.is_empty(),"no extra body damage")
	await Kit.steps(self,3)
	t.check(kiln.fields.is_empty() and kiln.top.is_empty() and c.solid.blade_walls.size()==curtains \
		and w.casts.size()==1 and w.lab.serial==row.cast,"one charge and complete teardown")


func _pair(mode: String) -> void:
	for hanging: bool in [false,true]:
		if mode=="gravity" and not hanging:
			continue
		var row := {"mode":mode,"hanging":hanging}
		var m := Kit.start(self,{"mode":"bot","party":true,"school_lab":true,"probe":true,
			"school_symbols":["S","omega"],"clear_lane":true,"arena":"courtyard",
			"foe":"dummy","seed":7,"headless":true,"round_s":120.0,"final_test_at_s":110.0})
		await _trial(m,row)
		await Kit.close(self,m)
		print("ORDAN_SPRING_PAIR ",JSON.stringify(row))


func test_walking_into_the_deck_lifts_and_the_bumper_returns() -> void:
	await _pair("walk")


func test_the_caster_can_also_trigger_both_sides() -> void:
	await _pair("owner")


func test_downward_or_facing_ward_consumes_one_charge() -> void:
	await _pair("ward")


func test_low_ceiling_and_obstructed_bumper_prevent_kicks() -> void:
	await _pair("cover")


func test_direct_body_contact_never_places_a_spring() -> void:
	await _pair("direct")


func test_unentered_devices_expire_and_unhook() -> void:
	await _pair("idle")


func test_the_same_stone_crosses_the_deck_or_reverses_once() -> void:
	await _pair("stone")


func test_gravity_spends_the_bumper_without_reflecting() -> void:
	await _pair("gravity")


func test_bounded_artwork_and_reduced_motion() -> void:
	for vertical: bool in [false,true]:
		var art := Look.new()
		add_child(art)
		art.setup(Vector3.ZERO,vertical,Vector3.FORWARD,Spring.RADIUS,0.32,true)
		var live := PackedVector3Array()
		for x in range(-5,6):
			for z in range(-5,6):
				var p := Vector3(x,0,z)*0.32
				if p.length()<=1.52:
					live.append(p)
		art.show_tiles(live)
		art.wind(1.0)
		t.check(art.used>64 and art.used<Look.CAP and art.multimesh.visible_instance_count==art.used,
			"one bounded batch per device")
		art.show_tiles(PackedVector3Array())
		t.check((art.used==0)!=vertical,"only the deck follows active paving")
		art.released = true
		art.finish(false)
		t.check(art.is_queued_for_deletion() and not art.visible,"no extra animation in reduced motion")
