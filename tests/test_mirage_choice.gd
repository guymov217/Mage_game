extends "res://tests/duel_a_kit.gd"
## One scripted choice of reply and fire tick. The live bot hand draws
## it, its delayed sight and limited turn do the aiming. No brain changes.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Route := preload("res://tests/spell_route.gd")
const Art := preload("res://scripts/duel/mirage_art.gd")
const Perception := preload("res://scripts/duel/double_perception.gd")
const HZ := 120
const FIRE_TICK := 156


class Observer extends Node:
	var duel: DuelMatch
	var ci: CasterInput
	var eyes := BotEyes.new(0.3)
	var speed := 0.0
	var aim := Vector3.INF
	var aligned := false
	var born := 0
	var first_shift := -1
	var restored := -1
	var reference := Vector3.ZERO
	var peak := 0.0

	func _physics_process(dt: float) -> void:
		var seen := eyes.see(duel.court, ci, duel.clock)
		if seen.is_empty() or seen.foe.is_empty():
			return
		var me := BotEyes.self_state(ci.wizard, ci.caster)
		aim = BotAim.target(me, seen.foe, duel.clock - float(seen.t), speed,
			0.0, false, false, "bolt", 4.0)
		aligned = BotAim.turn(ci, aim, Vector2.ZERO, 640.0, dt)
		# Measurement only. The actual torso never enters the turn above.
		var shift := aim.distance_to(reference)
		peak = maxf(peak, shift)
		if shift > 1.0 and first_shift < 0:
			first_shift = Engine.get_physics_frames() - born
		if first_shift >= 0 and shift < 0.1 and restored < 0:
			restored = Engine.get_physics_frames() - born


func _room(shadow: bool) -> DuelMatch:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
		"school_symbols":["crescent","crescent"] if shadow else ["question","plus"],
		"arena":"courtyard", "round_s":120.0, "final_test_at_s":110.0})
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
	var a := (m.court.spawns[0] as Marker3D).global_position
	var b := (m.court.spawns[1] as Marker3D).global_position
	m.wizard(1).f.teleport(a.lerp(b, 0.5))
	t.check(await Kit.fight(self, m), "fresh local laboratory")
	await Kit.steps(self, 48)
	return m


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
	var hand := BotHand.new(7)
	hand.synth = pen
	var recipe := {"symbols":ids, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "feint":false, "echo":false}
	if not t.check(hand.start(ci, recipe, get_viewport().get_visible_rect().size, 0.5), "begin " + school):
		return null
	var result := ""
	for i in 5 * HZ:
		await get_tree().physics_frame
		result = hand.advance(ci)
		if result != "":
			break
	if not t.check(result == "release" and ci.charged(), "real charged " + school):
		return null
	var ev := ci.caster.charge.ev as CastEvent
	var glyphs := []
	for g in ev.result.glyphs:
		glyphs.append(g.symbol)
		t.eq(g.polarity, RecognitionResult.Polarity.NORMAL, "forward glyph")
	t.eq(glyphs, ids, "actual recognized symbols")
	t.eq([ev.spec.subject,ev.spec.payload], [school,school if ids.size()==2 else ""], "recipe")
	t.check(ev.caster == ci.wizard and ev.spec.form == "bolt" and ev.spec.copies == 1 \
			and ev.spec.quality == RecognitionResult.Quality.CLEAN and not ev.result.echo \
			and not ev.spec.homing and not ev.spec.backfire and ev.spec.bounces == 0, "one clean Bolt")
	t.check(ev.mana_before > ev.mana_after and absf(ev.mana_before-ev.mana_after-ev.spec.mana_cost)<0.001 \
			and ev.blood_debt == 0.0, "one full charge price before firing")
	return ev


func _floor(w: Route.Witness, ev: CastEvent, ci: CasterInput, point: Vector3) -> Vector3:
	_aim(ci.cam, point)
	_tap(ci)
	var p := w.trial_body
	if not t.check(not w.releases.is_empty() and w.releases[-1] == ev and w.casts[-1] == ev and ev.slot == 0 \
			and not ev.auto_fired and ev.lock_point.distance_to(point) < 0.15 and p != null \
			and p.cast == w.serial_before+w.casts.size() and p.cast == w.lab.serial and p.caster == ci.wizard.f \
			and p.school == ev.spec.subject and p.has_meta(&"school_trial"), "paid, aimed lab launch"):
		return Vector3.INF
	var hits := []
	w.lab.duel.court.solid.contacted.connect(func(piece: SolidPieces.Piece, info: Dictionary):
		if p == piece and info.first and not info.body and info.normal.y > 0.7:
			hits.append(info.at))
	for i in HZ:
		if w.contacts.has(p):
			break
		await get_tree().physics_frame
	if not t.check(hits.size()==1 and absf(hits[0].y)<0.2 and not p.ward_hit \
			and w.reactions.size()==w.casts.size() and w.reactions[-1]==ev.spec.subject \
			and w.strengths[-1]>0.0, "one terrain reaction from this Bolt"):
		return Vector3.INF
	return hits[0]


func _reveal(w: Route.Witness, obs: Observer, row: Dictionary) -> void:
	var m := obs.duel
	var decoy: Dictionary = w.lab.mirrors[0]
	var cooldown := w.lab.trick_after
	var first := obs.born + ceili(Tuning.f("casting.fire_grace_s") * HZ) + 2
	while Engine.get_physics_frames() < first:
		await get_tree().physics_frame
	var light := await _charge(m.court.caster, ["plus"], "light")
	if light == null:
		return
	await Kit.steps(self, 3)
	var point: Vector3 = decoy.pos + Vector3.FORWARD * 1.65
	point.y = 0.0
	row.light_mana = snappedf(light.mana_before-light.mana_after, 0.0001)
	var spot := await _floor(w, light, m.court.caster, point)
	if not spot.is_finite():
		return
	row.reveal_tick = Engine.get_physics_frames() - obs.born
	row.light_to_copy_m = snappedf(spot.distance_to(decoy.pos), 0.001)
	row.light_to_bot_m = snappedf(spot.distance_to(w.foe.torso.global_position), 0.001)
	row.remaining_s = snappedf(float(decoy.end) - m.clock, 0.0001)
	var radius := float(w.lab.cfg.radius_m)
	t.check(row.light_to_copy_m < radius and row.light_to_bot_m > radius and row.remaining_s > 0.0 \
			and w.lab.mirrors.is_empty() and not w.lab.is_physics_processing() \
			and w.lab.trick_after == cooldown, "own paid Light reaches only the active copy without refund")


func _run_lane(m: DuelMatch, row: Dictionary) -> void:
	var shadow: bool = row.mode == "shadow"
	var clean: bool = row.mode == "reveal"
	var w := Route.Witness.new()
	w.watch(m)
	var ci := m.court.caster
	var other: CasterInput = m.inputs[1]
	var caster := m.wizard(0).f
	var foe := w.foe
	var blows := []
	m.court.hits.landed.connect(func(hit: HitEvent, victim: Fighter, part: VoxelPart, _result: Dictionary):
		if hit.caster_id == 1 and victim == caster and hit.school == "fire" and hit.spell_name == "bolt":
			blows.append(str(part.part_name)))
	_aim(ci.cam, foe.torso.global_position)
	var ev := await _charge(ci, ["crescent","crescent"] if shadow else ["question"], "shadow" if shadow else "illusion")
	if ev == null:
		return
	_aim(other.cam, caster.torso.global_position)
	var reply := await _charge(other, ["M"], "fire")
	if reply == null:
		return
	await Kit.steps(self, 8)
	var obs := Observer.new()
	obs.duel = m
	obs.ci = other
	obs.reference = caster.torso.global_position
	obs.speed = reply.spec.speed_mps
	obs.born = Engine.get_physics_frames()
	m.court.add_child(obs)
	row.range_m = snappedf(obs.reference.distance_to(foe.torso.global_position), 0.001)
	row.mana = snappedf(ev.mana_before-ev.mana_after, 0.0001)
	row.fire_mana = snappedf(reply.mana_before-reply.mana_after, 0.0001)
	var point := foe.torso.global_position + Vector3.BACK + Vector3.LEFT * 1.25
	point.y = 0.0
	var spot := await _floor(w, ev, ci, point)
	if not spot.is_finite():
		return
	row.contact_tick = Engine.get_physics_frames() - obs.born
	row.contact_to_bot_m = snappedf(spot.distance_to(foe.torso.global_position), 0.001)
	t.check(absf(row.range_m-6.0)<0.1 and row.contact_to_bot_m<float(w.lab.cfg.radius_m) \
			and other.charged() and other.caster.charge.ev == reply, "same six-metre exchange during Fire charge")
	if shadow:
		t.check(w.lab.perception != null and w.lab.perception.kind == "shadow", "double Shadow field exists")
	elif not t.check(w.lab.mirrors.has(0) and w.lab.mirrors[0].id == "illusion", "one anchored decoy"):
		return
	if clean:
		await _reveal(w, obs, row)
	while Engine.get_physics_frames() < obs.born + FIRE_TICK:
		await get_tree().physics_frame
	obs.set_physics_process(false)
	row.read_s = obs.eyes.reaction_s
	row.shift_tick = obs.first_shift
	row.restore_tick = obs.restored
	row.peak_m = snappedf(obs.peak, 0.001)
	row.fire_tick = Engine.get_physics_frames() - obs.born
	if not t.check(row.fire_tick == FIRE_TICK and other.charged() and other.caster.charge.ev == reply \
			and not other.trial_guard and other.holds.is_empty() and obs.aim.is_finite() and obs.aligned,
			"same Fire Bolt ready, aiming only from delayed vision"):
		return
	row.aim_m = snappedf(obs.aim.distance_to(caster.torso.global_position), 0.001)
	t.check(obs.reference.distance_to(caster.torso.global_position)<0.1, "defender never sidestepped")
	if shadow:
		t.check(obs.first_shift < 0 and obs.peak < 0.1, "double Shadow does not move the visible target")
	else:
		t.check(absf(obs.peak-1.35)<0.1 and obs.first_shift-row.contact_tick >= floori(obs.eyes.reaction_s*HZ)-1,
			"one false sighting after the bot delay")
		if clean:
			t.check(row.has("reveal_tick") and obs.restored-row.reveal_tick >= floori(obs.eyes.reaction_s*HZ)-1 \
					and row.aim_m<0.1, "Light restores the true reading after the same delay")
		else:
			t.check(obs.restored<0 and row.aim_m>1.2 and w.lab.mirrors.has(0), "active copy still draws aim")
	_tap(other)
	if not t.check(w.releases.size()==(3 if clean else 2) and w.releases[-1]==reply and not reply.auto_fired \
			and reply.slot==1 and w.effects.size()==1 and w.effects[0] is SpellFx,
			"one manual release of the paid reply"):
		return
	# The released signal carries the presentation immediately. Fire is
	# energy, attached as a swept piece only on SpellFx's release frame.
	# Witness.primary() here would still point at our previous lab cast.
	var fx := w.effects[0] as SpellFx
	if not t.check(fx.school=="fire" and fx.form=="bolt" and not fx.draw_only, "real Fire presentation"):
		return
	for i in 12:
		if not is_instance_valid(fx) or fx.piece != null:
			break
		await get_tree().physics_frame
	var fire := fx.piece as SolidPieces.Piece if is_instance_valid(fx) else null
	row.fire_spawn_ticks = Engine.get_physics_frames()-w.fired_tick
	if not t.check(fire != null and fire.caster == foe and fire.school == "fire" and fire.energy \
			and fire.cast==fx.id and fire.owner_id==fx.id, "opposing Fire energy on its own SpellFx"):
		return
	var closest := INF
	for i in HZ:
		closest = minf(closest, fire.pos.distance_to(obs.reference))
		if w.contacts.has(fire):
			break
		await get_tree().physics_frame
	await Kit.steps(self, 8)
	row.closest_sample_m = snappedf(closest, 0.001)
	row.fire_hits = blows
	row.surface = w.contacts.get(fire, {}).get("surface", "")
	row.fire_travel_ticks = w.contacts.get(fire, {}).get("travel_ticks", -1)
	if not t.check(w.contacts.has(fire) and row.fire_travel_ticks>row.fire_spawn_ticks \
			and not fire.ward_hit and w.landed.is_empty() and w.refused.is_empty() and is_instance_valid(fx) \
			and fx.solid_hit.get("first",false), "same live Fire contact, no Ward or body blow from floor spell"):
		return
	row.impact = fx.surface
	row.impact_m = snappedf(obs.reference.distance_to(fx.solid_hit.at), 0.001)
	if shadow or clean:
		t.check(not blows.is_empty() and fx.solid_hit.body and fx.solid_hit.fighter==caster \
				and w.contacts[fire].part in blows, "visible stationary wizard hit by the same Fire Bolt")
	else:
		t.check(blows.is_empty() and closest>0.6 and not fx.solid_hit.body and w.contacts[fire].part=="",
			"Fire passes the actual robe and lands on terrain")


func _case(mode: String) -> Dictionary:
	var row := {"mode":mode}
	var m := await _room(mode == "shadow")
	await _run_lane(m, row)
	await Kit.close(self, m)
	print("ORDAN_MIRAGE ", JSON.stringify(row))
	return row


func test_decoy_draws_the_paid_fire_away_but_double_shadow_does_not() -> void:
	var illusion := await _case("illusion")
	var shadow := await _case("shadow")
	t.check(illusion.has("fire_hits") and shadow.has("fire_hits") and illusion.fire_mana == shadow.fire_mana \
			and illusion.fire_tick == shadow.fire_tick, "matched paid reply and release tick")


func test_paid_light_beside_my_copy_restores_the_opponents_shot() -> void:
	await _case("reveal")


# Exact placements below probe the rules, not additional paid casts.
func test_mirror_requires_local_authority_clear_light_and_a_live_clock() -> void:
	var m := await _room(false)
	var lab: Route.SchoolBolt = m.court.get_node("PartyMagic").lab
	var user := m.wizard(0).f
	var bot := m.wizard(1).f
	var there := bot.torso.global_position
	m.opts.ranked = true
	lab._perception("illusion", user, there, Vector3.RIGHT, 1.0)
	m.opts.ranked = false
	lab._perception("illusion", bot, user.torso.global_position, Vector3.RIGHT, 1.0)
	t.check(lab.mirrors.is_empty() and lab.trick_after < m.clock, "no ranked trick or free opponent copy")
	lab._perception("illusion", user, there, Vector3.RIGHT, 0.5)
	if not t.check(lab.mirrors.has(0), "open lane permits one projection"):
		await Kit.close(self, m)
		return
	var image: Vector3 = lab.mirrors[0].pos
	var deadline := lab.trick_after
	var p := user.torso.global_position
	var state := {"slot":0, "pos":p, "head":p+Vector3.UP*0.3, "arm":p+Vector3.RIGHT*0.25,
		"pair":"fire+water", "drawing":true, "colors":[Color.RED,Color.BLUE], "orb":{"tip":p}}
	var fake := lab.perceived(state)
	t.check(fake.pos==image and not fake.has("pair") and not fake.drawing and fake.colors.is_empty() \
			and fake.orb.is_empty() and state.has("pair") and state.drawing, "no phantom ink or stored shot")
	lab._perception("light", user, image + Vector3.BACK*3.2, Vector3.RIGHT, 1.0)
	t.check(lab.mirrors.has(0), "distant Light cannot clear the trick")
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 3, 0.14)
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = image + Vector3.FORWARD * 0.7
	await Kit.steps(self, 3)
	lab._perception("light", user, image + Vector3.FORWARD*1.35, Vector3.RIGHT, 1.0)
	t.check(lab.mirrors.has(0) and lab.perceived(state)==state, "new wall blocks both Light and the false sighting")
	wall.free()
	await Kit.steps(self, 3)
	t.check(lab.perceived(state).pos==image, "same projection visible when cover is gone")
	await Kit.steps(self, 90)
	t.check(lab.mirrors.is_empty() and not lab.is_physics_processing() and lab.trick_after==deadline \
			and lab.perceived(state)==state, "expiry releases the pose and leaves recovery intact")
	await Kit.close(self, m)


func test_light_beside_one_outer_echo_clears_all_three_without_bonus_field() -> void:
	var m := await _room(false)
	var lab: Route.SchoolBolt = m.court.get_node("PartyMagic").lab
	var cue := Perception.new()
	lab.perception = cue
	lab.add_child(cue)
	var user := m.wizard(0).f
	var bot := m.wizard(1).f
	cue.resolve(lab, "illusion", user, bot, bot.torso, bot.torso.global_position, Vector3.FORWARD, 1.0, false)
	await Kit.steps(self, 50)
	if t.check(cue.echoes.size()==3, "three projected copies"):
		var deadline := lab.trick_after
		var at := cue.echoes[2] + Vector3.RIGHT * 1.15
		var radius := float(lab.cfg.radius_m)
		t.check(at.distance_to(user.torso.global_position)>radius and at.distance_to(bot.torso.global_position)>radius \
				and lab._clear(at, cue.echoes[2]), "only the image is within reach")
		cue.resolve(lab, "light", user, null, null, at, Vector3.FORWARD, 1.0, false)
		t.check(cue.kind.is_empty() and cue.echoes.is_empty() and not cue.is_physics_processing() \
				and lab.trick_after==deadline, "one clear echo disperses all three without creating a remote Light field")
	await Kit.close(self, m)


func test_waving_mirror_is_one_bounded_depth_tested_surface() -> void:
	for calm: bool in [false, true]:
		var fx := Art.new()
		add_child(fx)
		var point := Vector3(6.4, 1.1, 4.5)
		fx.place(point, Vector3.FORWARD, 1.4, calm)
		var first: PackedVector3Array = fx.pen.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		fx.track(0.87)
		var next: PackedVector3Array = fx.pen.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		t.eq(first==next, calm, "reduced motion holds the same pose")
		t.check(not fx.material.no_depth_test and not fx.is_processing() and fx.get_child_count()==0 \
				and fx.pen.get_surface_count()==1 and fx.stroke_count>120 and fx.stroke_count<300 \
				and next.size()==3*fx.stroke_count, "one bounded mesh without gameplay nodes")
		var box := AABB(next[0], Vector3.ZERO)
		for p in next:
			box = box.expand(p)
		t.check(box.size.is_finite() and fx.global_position.is_equal_approx(point) \
				and box.size.y>1.7 and box.size.y<2.2 and box.size.x<1.35 and box.size.z>0.3,
				"life-size, anchored and narrower than the separation")
		fx.free()
