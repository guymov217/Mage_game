extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_steel_seam_bolt_credit() -> void:
	await _bolt_credit("steel_seam")


func test_steel_seam_ward_credit() -> void:
	await _guarded_credit("steel_seam")


func test_steel_seam_farther_attacker() -> void:
	await _crowded("steel_seam", "returned")


func test_bristle_bolt_credit() -> void:
	await _bolt_credit("bristle")


func test_bristle_ward_credit() -> void:
	await _guarded_credit("bristle")


func test_bristle_farther_attacker() -> void:
	await _crowded("bristle", "returned")


func test_fuelwood_bolt_credit() -> void:
	await _bolt_credit("fuelwood")


func test_fuelwood_ward_credit() -> void:
	await _guarded_credit("fuelwood")


func test_fuelwood_farther_attacker() -> void:
	await _crowded("fuelwood", "returned")


func test_bonfire_bolt_credit() -> void:
	await _bolt_credit("bonfire")


func test_bonfire_ward_credit() -> void:
	await _guarded_credit("bonfire")


func test_bonfire_farther_attacker() -> void:
	await _crowded("bonfire", "returned")


func test_waterline_bolt_credit() -> void:
	await _bolt_credit("waterline")


func test_waterline_ward_credit() -> void:
	await _guarded_credit("waterline")


func test_waterline_farther_attacker() -> void:
	await _crowded("waterline", "returned")


func test_engulf_bolt_credit() -> void:
	await _bolt_credit("engulf")


func test_engulf_ward_credit() -> void:
	await _guarded_credit("engulf")


func test_engulf_farther_attacker() -> void:
	await _crowded("engulf", "returned")


func test_each_an_bolt_spends_one_room_contact() -> void:
	for id: String in ["steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf"]:
		await _own_contact(id, false)


func test_a_seam_or_barb_cannot_pass_to_a_fresh_ally() -> void:
	for id: String in ["steel_seam", "bristle"]:
		await _own_contact(id, true)


func test_a_claim_after_contact_cancels_the_size_rider_and_floor() -> void:
	for id: String in ["fuelwood", "bonfire", "waterline", "engulf"]:
		await _own_contact(id, true)


func _own_contact(id: String, claim: bool) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if not _paid_in_room(d, c, w, id, "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var paid := int(c.cast_id)
	var effects := []
	var seen := {}
	var signs := []
	c.body_affected.connect(func(f: Fighter): effects.append(f.get_instance_id()))
	c.home.said.connect(func(actor: Node, tag: String) -> void:
		if actor.cast_id == paid:
			signs.append(tag))
	d.yard.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
		if piece.cast != paid or hit.get("fighter") != a or not hit.get("first", false) or not is_instance_valid(c):
			return
		for row: Dictionary in c.home.room.waiting:
			if row.cast != c or row.a != a or row.id != w.trial:
				continue
			var ticket: HitEvent = row.contact
			var receipt: Dictionary = ticket.get_meta(&"forge_arrival", {})
			if receipt.get("target") != w.target or receipt.get("trial") != w.trial:
				continue
			seen["receipt"] = receipt
			seen["event"] = ticket
			seen["before"] = a.visual.cell_count()
			seen["pending"] = receipt.status == 0 and effects.is_empty()
			if claim:
				a.memory["summoner"] = c.source.slot
			return)
	if not t.check(await until(2 * HZ, func(): return seen.has("event")), id + " queued the real paid body hit before settlement"):
		await shut(d)
		return
	t.check(seen.pending and w.struck.has(w.target), id + " no early body payoff")
	if claim:
		await Kit.steps(self, 12)
		t.check(seen.receipt.status == -1 and a.visual.cell_count() == seen.before and a.last_spell_id != w.trial, id + " changing allegiance denied this contact")
		t.check(effects.is_empty() and not w.affected, id + " denied the extra shove")
		for key: String in ["pressure", "sewn", "spurred", "measured", "soaked", "scale_hit", "engulfed", "fuel", "spark", "pool", "marker"]:
			t.check(not notes.has(key), id + " no " + key + " from a rejected bolt")
		a.memory.erase("summoner")
	else:
		var paid_loss := await until(HZ / 2, func(): return _sweep_loss(w, a))
		t.check(paid_loss and seen.receipt.status == 1, id + " own contact accepted on the original trial")
		await Kit.steps(self, 10)
		t.check(effects == [w.target] and signs.count("pressure") == 1, id + " one body and one pressure payment")
		if id in ["waterline", "engulf"]:
			t.check(is_zero_approx(seen.event.wet) and signs.count("soaked") == 1, id + " only the accepted receiver adds water")
		elif id in ["fuelwood", "bonfire"]:
			t.check(signs.count("scale_hit") == 1, id + " a single measurement")
		else:
			var fitting := "sewn" if id == "steel_seam" else "spurred"
			t.check(signs.count(fitting) == 1, id + " one local fitting")
	await shut(d)


func test_waterline_beam_needs_its_first_body_for_the_floor() -> void:
	for immune: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.78, 5.0)
		var f := m.wizard(1).f
		var arrivals := []
		f.untouchable = immune
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, result: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == "water+size":
				arrivals.append(result.is_empty() or result.get("blocked", false)))
		var c := await cast_pair(m, BOOK.waterline, "beam", f.torso.global_position)
		if t.check(_story_receipt(c, "waterline", "beam"), "paid Waterline Beam"):
			var notes: Dictionary = c.told
			var water: Variant = pairs_of(m).water_floor
			var met := await until(HZ / 3, func(): return is_instance_valid(c) and c.jet.get("hit", {}).get("fighter") == f)
			t.check(met, "the live beam actually reached the torso or limb")
			await Kit.steps(self, 12)
			# UniquePairs.can_hit rejects an already immune body even
			# before the queue. The ordinary target gets one real entry.
			t.check(arrivals == ([] if immune else [false]), "real direct beam outcome " + str(arrivals))
			if immune:
				t.check(not notes.has("pressure") and not notes.has("pool") and water.pools.is_empty(), "refused target cannot fund a water lane")
			else:
				t.check(notes.has("pressure") and notes.has("pool") and not water.pools.is_empty(), "accepted beam keeps the original wet lane")
		m.court.caster.unpress(m.court.caster.wand_hand())
		f.untouchable = false
		await Kit.close(self, m)


func test_engulf_opens_for_a_second_room_impact_only() -> void:
	# The fixed guardian stands far enough away for the travelling globe
	# to grow. Its normal puzzle protection stays in place.
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, "engulf", "bolt")
	var c := await cast_at(d, a, BOOK.engulf)
	if not _paid_in_room(d, c, w, "engulf", "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var ready := await until(2 * HZ, func(): return _sweep_loss(w, a) and notes.has("engulfed"))
	if t.check(ready and a.has_meta(&"measure_globe"), "paid size followed by water closed on the actual guardian"):
		var follow := []
		var pops := []
		var paid := int(c.cast_id)
		d.impact_landed.connect(func(h: HitEvent, who: Creature, p: VoxelPart, _r: Dictionary, _trial: int) -> void:
			if who == a and p.fighter == a:
				follow.append(h.school))
		c.home.said.connect(func(actor: Node, tag: String) -> void:
			if actor.cast_id == paid and tag == "popped":
				pops.append(actor.told.popped))
		var way := d.wizard.f.torso.global_position.direction_to(a.pos())
		a.untouchable = true
		d.impact(a, "air", "bolt", 0.14, a.pos(), way)
		a.untouchable = false
		t.check(follow.is_empty() and pops.is_empty() and a.has_meta(&"measure_globe"), "protected trial contact did not puncture the shell")
		var before := int(a.visual.cell_count())
		d.impact(a, "air", "bolt", 0.34, a.pos(), way)
		t.check(follow == ["air"] and a.visual.cell_count() < before, "an ordinary subsequent air hit touched live cells")
		t.check(pops == [w.target] and not a.has_meta(&"measure_globe") and not notes.has("froze"), "exactly one immediate pop via the director")
	await shut(d)


func test_engulf_checks_the_direct_ice_result_before_ambient_cold() -> void:
	for deny: bool in [true, false]:
		var m := await duel()
		await lane(m, 9.17, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.engulf, "bolt", f.torso.global_position)
		if t.check(_story_receipt(c, "engulf", "bolt"), "paid globe before the incoming ice"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("engulfed")), "globe visibly closed over the target"):
				var incoming := {}
				var results := []
				m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
					if piece.cast == 98126 and hit.get("fighter") == f and hit.get("first", false):
						incoming["waiting"] = f.has_meta(&"measure_globe") and not notes.has("froze")
						if deny:
							f.untouchable = true)
				m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, r: Dictionary) -> void:
					if who == f and h.school == "ice":
						results.append(r.is_empty() or r.get("blocked", false)))
				# A long path can deflect off loose gear after the water hit.
				# Test this direct follow-up with a short, swept ice flight.
				var shard := SpellPhysics.bolt({"cast":98126, "school":"ice", "size":0, "J":2.7, "speed":38.0,
					"caster":m.wizard(0).f, "from":f.torso.global_position + Vector3.LEFT * 2.8, "to":f.torso.global_position})
				if t.check(shard != null and await until(HZ / 2, func(): return not results.is_empty()), "a swept ice dart reached the body queue"):
					await Kit.steps(self, 3)
					t.check(incoming.get("waiting", false) and results.front() == deny, "surface spray waited for this body and result")
					if deny:
						t.check(f.has_meta(&"measure_globe") and not notes.has("popped") and not notes.has("froze"), "no ice or pop from the blocked blow")
					else:
						t.check(notes.has("froze") and c.frozen(f) != null and not notes.has("cracked"), "the accepted dart closed the ice without also breaking it")
						f.untouchable = true
						_next_knock(m, f, 98127)
						await Kit.steps(self, 3)
						t.check(c.frozen(f) != null and not notes.has("cracked"), "a denied follow-up cannot shatter the ice")
						f.untouchable = false
						_next_knock(m, f, 98128)
						await Kit.steps(self, 3)
						t.check(c.frozen(f) == null and notes.has("cracked"), "the next independent accepted knock breaks it")
				f.untouchable = false
		await Kit.close(self, m)


func _next_knock(m: DuelMatch, f: Fighter, serial: int) -> void:
	var h := HitEvent.new()
	h.school = "earth"
	h.kind = "blunt"
	h.velocity = Vector3.RIGHT * 3.1
	h.mass_kg = 1.0
	h.point = f.torso.global_position
	h.caster_id = m.wizard(0).f.slot
	m.court.hits.push(h, f, f.torso, h.momentum(), h.point, serial, Vector3.RIGHT)
	m.court.hits.drain()


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev, label + " recognised and credited to this hand"):
		return false
	return t.check(_story_receipt(c, id, form), label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(2 * HZ, func(): return _sweep_loss(w, a))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String, signature: String) -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0, id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	if not t.check(is_instance_valid(enemy) and enemy != near_ and enemy.alive and near_.alive and d.active.has(near_)
			and d.player().distance_to(near_.pos()) < d.player().distance_to(enemy.pos()), id + " bystander is closer"):
		await shut(d)
		return
	var reach := 1.84
	if not t.check(c.brushes(enemy, d.player(), reach) != null and c.brushes(near_, d.player(), reach) != null,
			id + " both within reach"):
		await shut(d)
		return
	var far_w := {"trial": w.trial, "before": enemy.visual.cell_count(), "target": enemy.get_instance_id(),
		"struck": w.struck, "affected": false, "lost": 0}
	var victims := []
	c.body_affected.connect(func(body: Fighter) -> void:
		victims.append(body.get_instance_id())
		if body.get_instance_id() == far_w.target:
			far_w.affected = true)
	enemy.died.connect(func(body: Fighter, _why: String) -> void:
		_sweep_loss(far_w, body as Creature))
	var direct := []
	var notes: Dictionary = c.told
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body == f and h.school == "earth":
			direct.append(CoatOrigin.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty(), id + " one real attacker before any reply")
	var removed := await until(HZ, func(): return _sweep_loss(far_w, enemy))
	t.check(removed and notes.get(signature, -1) == far_w.target and notes.get("pressure", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(_story_receipt(c, id, "bolt") and paid.size() == 1 and paid[0] == c.ev and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt"):
		var notes: Dictionary = c.told
		var strikes: Dictionary = c.struck
		var taps := []
		c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
		await Kit.steps(self, HZ)
		t.check(notes.has("ward") and not notes.has("paid_off") and not notes.has("pressure") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
			id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
