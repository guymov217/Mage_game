extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_winnow_bolt_credit() -> void:
	await _bolt_credit("winnow")


func test_winnow_ward_credit() -> void:
	await _guarded_credit("winnow")


func test_winnow_farther_attacker() -> void:
	await _crowded("winnow", "returned")


func test_plumage_bolt_credit() -> void:
	await _bolt_credit("plumage")


func test_plumage_ward_credit() -> void:
	await _guarded_credit("plumage")


func test_plumage_farther_attacker() -> void:
	await _crowded("plumage", "returned")


func test_sight_glass_bolt_credit() -> void:
	await _bolt_credit("sight_glass")


func test_sight_glass_ward_credit() -> void:
	await _guarded_credit("sight_glass")


func test_sight_glass_farther_attacker() -> void:
	await _crowded("sight_glass", "returned")


func test_glass_run_bolt_credit() -> void:
	await _bolt_credit("glass_run")


func test_glass_run_ward_credit() -> void:
	await _guarded_credit("glass_run")


func test_glass_run_farther_attacker() -> void:
	await _crowded("glass_run", "returned")


func test_birdlime_bolt_credit() -> void:
	await _bolt_credit("birdlime")


func test_birdlime_ward_credit() -> void:
	await _guarded_credit("birdlime")


func test_birdlime_farther_attacker() -> void:
	await _crowded("birdlime", "returned")


func test_resin_crust_bolt_credit() -> void:
	await _bolt_credit("resin_crust")


func test_resin_crust_ward_credit() -> void:
	await _guarded_credit("resin_crust")


func test_resin_crust_farther_attacker() -> void:
	await _crowded("resin_crust", "returned")


func test_plumage_occupies_only_the_paid_story_hit() -> void:
	const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, "plumage", "bolt")
	var c := await cast_at(d, a, BOOK.plumage)
	if not _paid_in_room(d, c, w, "plumage", "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var seen := _watch_approach(d, c, a, false)
	# This second ticket never enters the room. It must stay empty even
	# after this trial and recipient have both appeared on a genuine hit.
	var other := HitEvent.new()
	other.caster_id = c.source.slot
	var empty := Plate.ticket(c, other, a, a.torso)
	var landed := await until(2 * HZ, func(): return _sweep_loss(w, a))
	if t.check(landed and seen.has("row"), "one real gold bead, accepted by its own story target"):
		var q: Dictionary = seen.row
		t.check(Plate.outcome(c, q.arrival) == 1 and Plate.outcome(c, empty) == 0, "only the actual contact can fund this mantle")
		var first := a.last_spell_id
		d.impact(a, "air", "bolt", 0.08, a.pos(), Vector3.RIGHT)
		t.check(a.alive and a.last_spell_id != first and Plate.outcome(c, q.arrival) == 1, "a later room strike cannot erase the original event")
		t.check(await until(HZ / 2, func(): return notes.has("sailed")), "the original mantle develops on time")
		t.check(notes.get("sailed") == w.target and notes.get("pressure") == w.target and notes.get("contact") == q.p, "one named body and limb")
	await shut(d)


func test_glass_run_cannot_open_a_floor_under_a_new_ally() -> void:
	await _late_claim("glass_run")


func test_birdlime_drops_the_physical_load_once_when_claimed() -> void:
	await _late_claim("birdlime")


func _watch_approach(d: CreatureDirector, c: Node, a: Creature, claim: bool) -> Dictionary:
	var seen := {}
	var paid := int(c.cast_id)
	d.yard.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
		if piece.cast != paid or hit.get("fighter") != a or not hit.get("first", false) or not is_instance_valid(c):
			return
		# on_contact has committed the strike but Story has not yet drained.
		for stamp: Dictionary in c.stamps:
			if stamp.f != a or not stamp.has("arrival"):
				continue
			for row: Dictionary in c.home.room.waiting:
				if row.cast == c and row.a == a and row.id == c.trial_id and row.contact == stamp.ticket:
					seen["row"] = stamp
					seen["before"] = a.visual.cell_count()
					if claim:
						a.memory["summoner"] = c.source.slot
					return)
	return seen


func _late_claim(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if not _paid_in_room(d, c, w, id, "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var paid := int(c.cast_id)
	var drops := []
	c.home.said.connect(func(actor: Node, tag: String) -> void:
		if actor.cast_id == paid and tag == "dropped":
			for debris: SolidPieces.Piece in d.yard.solid.pieces:
				if debris.id == actor.told.dropped and debris.get_meta(&"resin_drop", 0) == paid:
					drops.append(debris.mass_kg))
	var seen := _watch_approach(d, c, a, true)
	if t.check(await until(2 * HZ, func(): return seen.has("row")), id + " hostile contact physically swept before the change"):
		var q: Dictionary = seen.row
		await Kit.steps(self, 10)
		t.check(w.struck.has(w.target) and a.last_spell_id != w.trial and a.visual.cell_count() == seen.before, id + " no contact loss on our side")
		t.check(not w.affected and not notes.has("contact") and not notes.has("pressure"), id + " no secondary shove")
		if id == "glass_run":
			t.check(q.has("floor_at") and not notes.has("marker") and not notes.has("slick"), "a reserved glaze cannot turn into a free floor")
		else:
			t.check(not notes.has("glued") and not notes.has("attached") and not a.has_meta(&"resin_burden"), "the carrier never binds an ally")
			t.check(drops.size() == 1 and is_equal_approx(float(drops.front()), float(q.item.kg)), "the original stone mass returns to loose physics only once")
		a.memory.erase("summoner")
	await shut(d)


func test_birdlime_grips_its_ammunition_without_seizing_a_story_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var start := d.wizard.f.torso.global_position.slide(UP) + UP * 0.14 + Vector3.BACK * 0.71
	var stone := d.yard.solid.spawn({"cast":41622, "school":"earth", "cls":"stone", "pos":start,
		"mass_kg":0.54, "form":"bolt", "draw":false})
	stone.state = SolidPieces.REST
	stone.ground = true
	stone.vel = Vector3.ZERO
	var w := _watch_sweep(pairs_in(d), d.caster, a, "birdlime", "bolt")
	var c := await cast_at(d, a, BOOK.birdlime)
	if _paid_in_room(d, c, w, "birdlime", "bolt"):
		var marks: Dictionary = c.told
		var grants := []
		c.body_affected.connect(func(f: Fighter) -> void:
			if f == a:
				grants.append(a.reactor().grip_state.is_empty()))
		if t.check(await until(2 * HZ, func(): return _sweep_loss(w, a)), "a real paid stone struck the moving toad"):
			var direct := []
			var payload := []
			var record: Array = Knockback.current.record if is_instance_valid(Knockback.current) else []
			for hit: Dictionary in record:
				if hit.get("f") != a:
					continue
				if hit.get("school") == "telekinesis":
					direct.append(hit.get("tk", true))
				elif hit.get("school") == "alchemy":
					payload.append(hit.get("tk", true))
			t.check(direct == [false] and payload == [false] and grants == [true], "a real impact and bounded recoil, neither grips the victim")
			t.check(stone.state == SolidPieces.GONE and not marks.has("tap"), "one piece spent with no extra strike")
			if t.check(await until(HZ / 4, func(): return marks.has("attached")) and is_instance_valid(c) and c.bonds.has(w.target), "the mobile toad now carries the thrown material"):
				var q: Dictionary = c.bonds[w.target]
				t.check(q.p == marks.contact and q.stock.size() == 1 and is_equal_approx(float(q.load), 0.54), "weight belongs to the exact struck body")
				t.check(a.reactor().grip_state.is_empty(), "the load never starts a delayed throw")
	await shut(d)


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
