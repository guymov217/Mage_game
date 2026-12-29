extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_white_leash_bolt_credit() -> void:
	await _bolt_credit("white_leash")


func test_white_leash_ward_credit() -> void:
	await _guarded_credit("white_leash")


func test_white_leash_farther_attacker() -> void:
	await _crowded("white_leash")


func test_locked_fold_bolt_credit() -> void:
	await _bolt_credit("locked_fold")


func test_locked_fold_ward_credit() -> void:
	await _guarded_credit("locked_fold")


func test_locked_fold_farther_attacker() -> void:
	await _crowded("locked_fold")


func test_quickling_bolt_credit() -> void:
	await _bolt_credit("quickling")


func test_quickling_ward_credit() -> void:
	await _guarded_credit("quickling")


func test_quickling_farther_attacker() -> void:
	await _crowded("quickling")


func test_mockingbird_bolt_credit() -> void:
	await _bolt_credit("mockingbird")


func test_mockingbird_ward_credit() -> void:
	await _guarded_credit("mockingbird")


func test_mockingbird_farther_attacker() -> void:
	await _crowded("mockingbird")


func test_rider_bolt_credit() -> void:
	await _bolt_credit("rider")


func test_rider_ward_credit() -> void:
	await _guarded_credit("rider")


func test_rider_farther_attacker() -> void:
	await _crowded("rider")


func test_stargrains_bolt_credit() -> void:
	await _bolt_credit("stargrains")


func test_stargrains_ward_credit() -> void:
	await _guarded_credit("stargrains")


func test_stargrains_farther_attacker() -> void:
	await _crowded("stargrains")


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _rider(notes: Dictionary, id: String, uid: int, coat: bool, _owner_id: int) -> bool:
	if notes.get("pressure", -1) != uid or (coat and not notes.has("shed")):
		return false
	match id:
		"white_leash":
			var part := notes.get("bite" if coat else "hit") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"locked_fold":
			var part := notes.get("bite") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"quickling":
			var part := notes.get("bite") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"mockingbird":
			var part := notes.get("beak") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"rider":
			var part := notes.get("riding") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"stargrains":
			var part := notes.get("bite") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
	return false


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev and c.ev.get_meta(&"unique_pair", -1) == c.cast_id, label + " recognised and credited to this hand"):
		return false
	var paid := d.caster.events.slice(int(w.first)).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	return t.check(_mana(c, id, form) and paid.size() == 1 and paid[0] == c.ev and c.ev.caster == d.wizard, label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var owner_id := d.wizard.f.get_instance_id()
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, a) and _rider(notes, id, w.target, false, owner_id))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var owner_id := d.wizard.f.get_instance_id()
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	if id in ["white_leash","stargrains"]:
		# Keep the tether or hand orbit in reach before drawing.
		var toward := (d.player()-near_.pos()).slide(UP).normalized()
		f.teleport(near_.pos().slide(UP) + toward * 2.55, true)
		await Kit.steps(self, 20)
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	var approach := near_.pos().slide(UP) + axis * 1.09
	if id in ["white_leash","locked_fold"]:
		# Preserve the occupied shoulder or leash during the approach.
		var start := foot_of(f)
		var steps := maxi(1,ceili(start.distance_to(approach)/0.72))
		for i: int in steps:
			f.teleport(start.lerp(approach, float(i+1)/steps), true)
			await Kit.steps(self, 12 if id == "white_leash" else 2)
		if not t.check(is_instance_valid(c) and c.coat > 0.0 and c.pets.size() == 1 and c.pets[0].waiting
				and not c.told.has("blocked") and not c.told.has("snapped"), "the companion is live before the farther attacker arrives"):
			await shut(d)
			return
	else:
		f.teleport(approach, true)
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, enemy) and _rider(notes, id, far_w.target, true, owner_id))
	t.check(removed and notes.get("returned", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var m := await duel()
	await lane(m, 5.86, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h))
	var watch := _watch_sweep(pairs_of(m), cs, own, id, "bolt")
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(not watch.is_empty() and _mana(c, id, "bolt") and paid.size() == 1
			and paid[0] == c.ev and c.ev.caster == m.wizard(1) and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt") and _paid_sweep(watch, cs, c, id):
		var notes: Dictionary = c.told
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
		if id=="rider":
			t.check(await until(2*HZ,func(): return notes.has("landed") and not events.is_empty()),"the announced overhead strike passes the frontal shield")
			t.check(notes.get("paid_off")==own and notes.get("pressure")==own.get_instance_id() and not notes.has("ward"),"the paid Rider reached its defender above the Ward")
			ci.unpress(1 - ci.wand_hand())
			await Kit.close(self,m)
			return
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and not notes.has("puppet") and not notes.has("risen") and not notes.has("overgrown") and not notes.has("planted")
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
