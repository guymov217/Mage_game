extends "res://tests/measure_kit.gd"
## Both controllers pay through the real pens. Three independent witnesses
## identify the incoming effect, the landed blow and the later response.


func test_crate_wake_shifts_a_body_lease_to_the_other_wizard() -> void:
	await _wizard_vs_coat("crate_wake")


func test_broad_front_spends_a_wide_share_without_reweighting() -> void:
	await _wizard_vs_coat("broad_front")


func test_rime_puck_replaces_a_wearer_guard_with_a_turn_cost() -> void:
	await _wizard_vs_coat("rime_puck")


func test_palm_press_replies_with_a_narrow_deep_pellet() -> void:
	await _wizard_vs_coat("palm_press")


func test_giant_palm_plucks_a_real_fastening_after_a_close_gust() -> void:
	await _wizard_vs_coat("giant_palm")


func test_tailoring_spends_its_thick_coat_on_a_cut_to_the_firing_wrist() -> void:
	await _wizard_vs_coat("tailoring")


func test_early_broad_front_has_a_more_concentrated_reply() -> void:
	await _wizard_vs_coat("broad_front", "early")


func test_waiting_for_the_giant_hand_protects_the_buckle() -> void:
	await _wizard_vs_coat("giant_palm", "late")


func test_press_answers_the_same_stone_the_giant_hand_catches() -> void:
	for id: String in ["palm_press", "giant_palm"]:
		await _wizard_vs_coat(id, "stone")


func test_a_far_wizard_spends_each_guard_without_a_remote_hit() -> void:
	for id: String in ["crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring"]:
		await _wizard_vs_coat(id, "far")


func _wizard_vs_coat(id: String, mode := "close") -> void:
	var m := await lab_match(BOOK[id], {"foe":"still", "pairs_both_seats":true})
	var gap := 6.37 if mode == "far" else (2.28 if mode == "stone" else 1.61)
	await lane(m, gap, 5.0)
	var owner := m.wizard(0).f
	var enemy := m.wizard(1).f
	var plated := id == "giant_palm" and mode in ["close", "late"]
	enemy.set_armor_pieces(["lorica", "greaves"] if plated else [])
	await Kit.steps(self, 7)
	var path := {"casts":[], "touches":[], "shed":[], "returns":[], "pending":{}, "catches":[],
		"mass":Knockback.body_mass(enemy), "owner_mass":Knockback.body_mass(owner),
		"pace":enemy.mods.speed, "chest":int(enemy.armor_cells(["torso"]).on),
		"boots":int(enemy.armor_cells(["shinL", "shinR"]).on)}
	var witness := _watch_sweep(pairs_of(m), m.casters[0], enemy, id, "imbue")
	# AO drains its exact ticket inside its landed callback. Observe it
	# before that callback is registered and keep the same dictionary.
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, _r: Dictionary):
		if not is_instance_valid(path.get("actor")) or f != enemy or h.caster_id != owner.slot:
			return
		var actor: Node = path.actor
		var waiting: Dictionary = actor._cuts.waiting if id == "tailoring" else actor._measure_hits.waiting
		var q: Dictionary = waiting.get(h,{})
		if q.get("h") == h and q.f == f and q.p == p and not q.landed:
			path.pending[h] = q)
	var c := await cast_pair(m, BOOK[id], "imbue", enemy.torso.global_position, 0.16)
	if t.check(not witness.is_empty() and _story_receipt(c, id, "imbue") and c.source == owner
			and c.lasting and c.coat > 0.0 and c.ev == m.casters[0].events.back() and not c.reverse,
			id+" first wizard bought the ordinary-direction coat") \
			and _paid_sweep(witness, m.casters[0], c, id+" Imbue"):
		path.actor = c
		_check_wearer(c, owner, enemy, id, path)
		await _attack_wearer(m, c, id, mode, path, witness)
	await Kit.close(self, m)


func _check_wearer(c: Node, owner: Fighter, enemy: Fighter, id: String, path: Dictionary) -> void:
	var tag := c.get_instance_id()
	var who := owner.get_instance_id()
	t.check(not enemy.has_meta(&"measure_owner") and not enemy.has_meta(&"tailor_coat")
			and not enemy.has_meta(&"frost_turn_rps") and not c.told.has("returned"), id+" opponent starts clear")
	if id in ["crate_wake", "rime_puck", "tailoring"]:
		var q: Dictionary = c.stitches.get(who,{}) if id == "tailoring" else c.changes.get(who,{})
		t.check(q.get("p") == owner.torso and q.f == owner and q.k > 1.0
				and owner.get_meta(&"measure_owner",0) == tag and Knockback.body_mass(owner) > float(path.owner_mass),
				id+" only the wearer carries new weight before contact")
		if id == "tailoring":
			t.check(owner.get_meta(&"tailor_coat",0) == tag and owner.torso.get_meta(&"tailor_fit",{}).get("owner") == tag,
					"Tailoring has actually fitted the torso")
		elif id == "rime_puck":
			t.check(q.get("guard",false) and owner.get_meta(&"ord_puck_skin",null) == c, "a guard, not a skating prisoner")
	elif id == "palm_press":
		t.check(not owner.has_meta(&"measure_owner") and c.awaiting_stamp.is_empty() and not c.told.has("gripped"),
				"the pressed palm needs no borrowed debris")
	else:
		t.check(c.distance_body and c.mantle_k < 1.0 and c.changes.is_empty()
				and not owner.has_meta(&"measure_owner"), id+" grows a field instead of the wearer's body")


func _attack_wearer(m: DuelMatch, c: Node, id: String, mode: String, path: Dictionary, witness: Dictionary) -> void:
	var ci: CasterInput = m.inputs[1]
	var rival: Caster = m.casters[1]
	var wearer := m.wizard(0).f
	var enemy := m.wizard(1).f
	var previous := rival.events.size()
	var calls := (m.casters[0] as Caster).events.size()
	var order := GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	var label := id+" "+mode
	var serial: int = c.cast_id
	var cap: float = c.budget
	var tag := c.get_instance_id()
	var notes: Dictionary = c.told
	var debits: Dictionary = c._given
	var target := enemy.get_instance_id()
	var incoming := []
	var replies := []
	var taps := []
	var gust := id == "giant_palm" and mode != "stone"
	var school := "air" if gust else "earth"
	_watch_counter(m, c, id, order, school, path, incoming, replies, taps)
	if (id == "broad_front" and mode == "close") or mode == "late":
		await Kit.steps(self, roundi(2.07 * HZ))
		if not t.check(is_instance_valid(c) and c.coat > 0.0 and is_equal_approx(c.mantle_k, Tuning.f("size.max_scale")),
				label+" elapsed time grew the mantle"):
			return
	# A stone has to be caught before bodily contact by Giant Palm. Use
	# the swept, non-solid Air Bolt to actually test its contact reply.
	var glyph := "spiral" if gust else "square"
	rival.symbols = [glyph]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(glyph)
	var how := {"symbols":[glyph], "ending":"bolt", "noise":0.0, "size":0.16,
		"speed":1.68 if gust else 1.2, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size}
	var st := practised(rival, [glyph], "bolt", how, pen)
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	var point := 1
	var ticks := 0
	while true:
		ticks += 1
		var elapsed := float(ticks) / HZ
		while point < st.size() and st.times[point] <= elapsed:
			ci.look(st.points[point] - st.points[point - 1])
			point += 1
		await frames(1)
		if elapsed >= maxf(st.released_at, st.times[-1]) and point == st.size():
			break
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 6)
	if not t.check(ci.charged() and is_instance_valid(c) and c.coat > 0.0 and path.shed.is_empty()
			and incoming.is_empty() and replies.is_empty() and taps.is_empty() and not notes.has("returned"),
			label+" drawing alone does not trigger retaliation"):
		return
	var ev: CastEvent = rival.charge.ev
	aim_at(m, wearer.torso.global_position, 1)
	ci.press(ci.wand_hand())
	await frames(2)
	ci.unpress(ci.wand_hand())
	var shed := await until(HZ,func(): return not path.shed.is_empty())
	if not t.check(shed and rival.events.size() == previous+1 and rival.events.back() == ev and ev.caster == m.wizard(1)
			and ev.stroke != null and ev.slot == enemy.slot and ev.mana_before > ev.mana_after
			and not ev.auto_fired and ev.spec.subject == school and ev.spec.payload == ""
			and ev.spec.form == "bolt" and ev.spec.quality == RecognitionResult.Quality.CLEAN
			and path.casts.size() == 1 and path.casts[0].release == ev and path.casts[0].serial >= 0,
			label+" opposing hand paid for its own clean "+school+" Bolt"):
		return
	if mode == "stone" and id == "giant_palm":
		await Kit.steps(self, HZ)
		t.check(path.catches.size() == 1 and path.catches[0].serial == path.casts[0].serial
				and path.catches[0].dropped and path.catches[0].frame == path.shed[0].frame
				and path.touches.is_empty() and incoming.is_empty(), label+" that very stone dropped before a body hit")
		_check_silence(label,path,replies,taps,notes,witness,debits,target)
	elif not t.check(_incoming_paid(path, incoming, enemy, gust), label+" paid physical hit spent this robe on that slot"):
		return
	elif mode == "far":
		await Kit.steps(self, HZ)
		t.check(path.shed[0].gap > 4.0, label+" out of contact reach")
		_check_silence(label,path,replies,taps,notes,witness,debits,target)
	else:
		var responded := await until(HZ,func(): return not taps.is_empty())
		if not t.check(responded and taps == [target] and replies.size() == 1 and path.returns == [target]
				and path.catches.is_empty() and witness.landed and witness.affected and witness.struck.has(target)
				and notes.get("paid_off") == enemy and notes.get("pressure") == target, label+" just the attacker received the reply"):
			return
		var hit: Dictionary = replies[0]
		var h: HitEvent = hit.h
		var p: VoxelPart = hit.p
		var debit := float(debits.get(target,0.0))
		var q: Dictionary = path.pending.get(h,{})
		if not t.check(hit.f == enemy and is_instance_valid(p) and p.fighter == enemy and hit.frame > path.shed[0].frame
				and hit.accepted and hit.serial == serial and h.caster_id == wearer.slot and h.get_meta(&"pair","") == order
				and debit > 0.0 and debit <= cap+0.001 and is_equal_approx(debit,h.momentum())
				and q.get("h") == h and q.f == enemy and q.p == p and q.landed,
				label+" same queued receipt, owner, limb, serial and one positive bounded debit"):
			return
		print("AO_HAND ",label," limb=",p.part_name," serial=",serial," latency=",hit.frame-path.shed[0].frame,
				" J=",debit," k=",notes.get("scale_hit",0.0)," drive=",notes.get("drive",0.0))
		await _check_counter(id,mode,enemy,wearer,tag,notes,hit,path)
		await Kit.steps(self, 29)
		t.check(path.shed.size() == 1 and replies.size() == 1 and taps == [target] and path.returns == [target]
				and is_equal_approx(float(debits.get(target,0.0)),debit), label+" no repeat or additional debit")
	t.check((m.casters[0] as Caster).events.size() == calls and rival.events.size() == previous+1
			and path.casts.size() == 1, label+" neither hand released a second spell")


func _check_silence(label: String, path: Dictionary, replies: Array, taps: Array, notes: Dictionary,
		witness: Dictionary, debits: Dictionary, target: int) -> void:
	t.check(path.shed.size() == 1 and replies.is_empty() and taps.is_empty() and path.returns.is_empty()
			and path.pending.is_empty() and not notes.has("returned") and not witness.landed and not witness.affected
			and not witness.struck.has(target) and not debits.has(target), label+" no invented return or debit")


func _watch_counter(m: DuelMatch, c: Node, id: String, order: String, school: String, path: Dictionary,
		incoming: Array, replies: Array, taps: Array) -> void:
	var wearer := m.wizard(0).f
	var enemy := m.wizard(1).f
	var tag := c.get_instance_id()
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	spells.released.connect(func(ev: CastEvent, effects: Array):
		if ev.slot == enemy.slot:
			var single: bool = effects.size() == 1 and is_instance_valid(effects[0])
			path.casts.append({"release":ev, "serial":effects[0].id if single else -1}))
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
		if p.caster == enemy and p.school == school and p.form == "bolt" and info.get("fighter") == wearer and info.body:
			path.touches.append({"serial":p.cast,"p":info.part,"J":info.J,"energy":p.energy}))
	c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
	c.home.said.connect(func(who: Node, what: String):
		if who.get_instance_id() == tag:
			_track_charge(who,id,what,enemy,path))
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary):
		var out: bool = h.get_meta(&"pair","") == order
		var attack: bool = f == wearer and h.caster_id == enemy.slot and h.school == school and h.momentum() > 0.0
		if not out and not attack:
			return
		var hit := {"h":h,"p":p,"f":f,"frame":Engine.get_physics_frames(),"serial":-1,
			"accepted":not res.is_empty() and not res.get("blocked",false) and not res.get("stone",false)
				and not res.get("stopped",false) and not res.get("clot",false) and not res.get("cocoon",false)}
		for q: Dictionary in m.court.hits._q:
			if q.ev == h and q.f == f and q.part == p:
				hit.serial = q.cast
				break
		if attack:
			# Tailoring announces shed immediately before Razor spends the
			# sleeve. Check its actual slot after both callbacks complete.
			# A far coat can finish before the last queued contact.
			# Keep observing the queue without capturing a freed Node.
			if is_instance_valid(path.get("actor")):
				var actor: Node = path.actor
				var pending: Dictionary = actor._razor_reply if id == "tailoring" else actor._reply
				hit["spent"] = actor.coat <= 0.0 and pending.get("slot",-1) == enemy.slot and pending.get("beast",-1) == 0
			incoming.append(hit)
		if out:
			replies.append(hit))


func _incoming_paid(path: Dictionary, incoming: Array, enemy: Fighter, gust: bool) -> bool:
	if path.shed.size() != 1 or incoming.is_empty() or path.casts[0].release.slot != enemy.slot:
		return false
	var first: Dictionary = incoming[0]
	if not first.accepted or not first.get("spent",false) or first.serial != path.casts[0].serial \
			or first.frame != path.shed[0].frame or not is_instance_valid(first.p):
		return false
	for point: Dictionary in path.touches:
		if point.serial == first.serial and point.p == first.p and point.J > 0.0 and point.energy == gust:
			return true
	return false


func _track_charge(c: Node, id: String, what: String, enemy: Fighter, path: Dictionary) -> void:
	var v: Variant = c.told[what]
	var who := enemy.get_instance_id()
	var frame := Engine.get_physics_frames()
	if what == "shed":
		path.shed.append({"frame":frame,"gap":enemy.torso.global_position.distance_to(c.source.torso.global_position)})
		if id in ["broad_front", "giant_palm"]:
			path.mantle = c.mantle_k
	if what == "caught_throw" and id == "giant_palm":
		for p: SolidPieces.Piece in c.court.solid.pieces:
			if p.id == v and p.caster == enemy and p.form == "bolt" and p.school == "earth":
				path.catches.append({"serial":p.cast,"frame":frame,"dropped":c.coat <= 0.0 and not p.energy
					and p.state == SolidPieces.LOOSE and p.contacts == 1 and p.outcome == "dropped"
					and not p.clash and not p.on_contact.is_valid() and p.vel.y < 0.0})
	if what == "returned":
		path.returns.append(v)
		if id == "tailoring":
			path.wrist = c._paid_cut.has(who) and not c.stitches.has(who) and not enemy.has_meta(&"tailor_coat")
			return
		path.empty = not c.changes.has(who) and not enemy.has_meta(&"measure_owner")
		if id in ["crate_wake", "rime_puck"] and c.changes.has(who):
			var q: Dictionary = c.changes[who]
			path.bulk = q.f == enemy and q.p == enemy.torso and not c.changes.has(c.source.get_instance_id()) \
					and enemy.get_meta(&"measure_owner",0) == c.get_instance_id() \
					and enemy.torso.get_meta(&"measure_limb_owner",0) == c.get_instance_id() \
					and is_equal_approx(float(q.k),Tuning.f("size.payload_step_up")) \
					and is_equal_approx(float(q.k),float(enemy.torso.get_meta(&"measure_bulk",0.0))) \
					and Knockback.body_mass(enemy) > float(path.mass)
		if id == "broad_front":
			var total := minf(Tuning.f("combo.max_push"),float(c.cfg.push_mps)) * clampf(sqrt(c.spec.power),0.44,1.0)
			var u := inverse_lerp(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),float(path.mantle))
			var wide := float(c.cfg.push_mps) * float(c.cfg.air_share)
			var expected := minf(total, lerpf(float(c.cfg.push_mps),wide,clampf(u,0.0,1.0)))
			path.wide = wide
			path.share = is_equal_approx(float(c.told.drive),expected) and is_equal_approx(float(c.impulse_left)+expected,total)
		if id == "palm_press":
			path.deep = c.cfg.deep_k
		if id == "rime_puck":
			path.limit = deg_to_rad(float(c.cfg.turn_deg_s))
			path.slow = float(path.pace) * float(c.cfg.pace)
	if what == "unbuckled" and id == "giant_palm":
		path.plate = is_instance_valid(v) and v is RigidBody3D and v.wearer == enemy and v.indices.size() == int(path.chest)


func _check_counter(id: String, mode: String, enemy: Fighter, wearer: Fighter, tag: int,
		notes: Dictionary, hit: Dictionary, path: Dictionary) -> void:
	var h: HitEvent = hit.h
	var p: VoxelPart = hit.p
	var who := enemy.get_instance_id()
	var q: Dictionary = path.pending[h]
	t.check(not wearer.has_meta(&"measure_owner") and not wearer.torso.has_meta(&"measure_bulk"),
			id+" spending the robe released the wearer's size lease")
	if id == "tailoring":
		t.check(h.kind == "cut" and h.school == "blades" and h.get_meta(&"razor",-1) == hit.serial
				and not h.has_meta(&"tailor_owner") and p.part_name in ["forearmL","forearmR"]
				and notes.get("caught") == p.part_name and notes.get("cut") == p.part_name
				and path.get("wrist",false) and not p.has_meta(&"tailor_fit") and not wearer.has_meta(&"tailor_coat")
				and not wearer.torso.has_meta(&"tailor_fit"), "the spent sleeve cuts the firing wrist without fitting the sender")
		return
	t.check(p == enemy.torso and h.get_meta(&"bone_safe",false) and q.get("upon_receipt",false)
			and q.push > 0.0 and notes.has("scale_hit"), id+" the paid torso, guarded impact and positive recoil agree")
	var k := float(notes.get("scale_hit",0.0))
	if id in ["crate_wake", "rime_puck"]:
		t.check(h.get_meta(&"measured_cast",0) == tag and path.get("bulk",false)
				and is_equal_approx(k,Tuning.f("size.payload_step_up")), id+" the paid attacker acquires the mass")
		if id == "rime_puck":
			t.check(h.school == "ice" and h.kind == "stab" and h.heat < 0.0 and notes.get("creak") == who
					and not notes.has("puck") and not wearer.has_meta(&"ord_puck_skin") and enemy.has_meta(&"ord_puck_skin")
					and is_equal_approx(float(enemy.get_meta(&"frost_turn_rps",-1.0)),float(path.limit))
					and is_equal_approx(enemy.mods.speed,float(path.slow)), "an icy turn limit and a real walking penalty, no skating override")
		else:
			t.check(h.school == "air" and h.kind == "blunt" and is_equal_approx(float(notes.drive),float(q.push)*0.82)
					and not enemy.has_meta(&"frost_turn_rps"), "Crate Wake trades a share of the gust for a heavier attacker")
		t.check(await until(4*HZ,func(): return notes.get("restored") == who)
				and not enemy.has_meta(&"measure_owner") and not enemy.torso.has_meta(&"measure_bulk")
				and is_equal_approx(Knockback.body_mass(enemy),float(path.mass)), id+" the exact lease expires")
		if id == "rime_puck":
			t.check(not enemy.has_meta(&"ord_puck_skin") and not enemy.has_meta(&"frost_turn_rps")
					and is_equal_approx(enemy.mods.speed,float(path.pace)), "turning and walking recover together")
		return
	t.check(path.get("empty",false) and not enemy.has_meta(&"measure_owner"),
			id+" pressure does not transfer a body lease")
	if id == "broad_front":
		t.check(h.school == "size" and h.kind == "blunt" and not notes.has("braced") and not notes.has("measured")
				and path.get("share",false) and is_equal_approx(k,float(path.mantle))
				and (float(notes.drive) > float(path.wide) if mode == "early" else is_equal_approx(float(notes.drive),float(path.wide))),
				"Broad Front spends its actual charge fraction from one finite gust")
	elif id == "palm_press":
		t.check(h.school == "telekinesis" and h.kind == "blunt" and h.get_meta(&"mark_motion","") == "time"
				and is_equal_approx(float(h.get_meta(&"depth_k",-1.0)),float(path.deep))
				and is_equal_approx(k,Tuning.f("size.payload_step_down")) and notes.get("pellet") == who
				and not notes.has("stamped") and not notes.has("flattened"), "Palm Press answers with a narrow deep hit, no cargo or second control")
	else:
		t.check(h.school == "telekinesis" and h.kind == "blunt" and h.get_meta(&"mark_motion","") == "size"
				and is_equal_approx(k,float(path.mantle)) and not notes.has("ballast") and not notes.has("hoisted")
				and path.boots > 0 and path.chest > 0 and int(enemy.armor_cells(["shinL","shinR"]).on) == path.boots,
				"the gust bypasses interception and the response never lifts a second load")
		var now := int(enemy.armor_cells(["torso"]).on)
		if mode == "late":
			t.check(k > 1.0 and q.fastening.is_empty() and not notes.has("unbuckled") and now > 0,
					"a grown hand gets a heavier push but leaves the buckle attached")
		else:
			t.check(k <= 1.0 and q.fastening.get("limb") == p and path.get("plate",false)
					and now == 0 and not notes.has("hat"), "the short hand removes the exact chest plate and spares the shins")
