extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const StoneFloor := preload("res://scripts/duel/pairs/fault_line.gd")
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_thunderclap_bolt_credit() -> void:
	await _bolt_credit("thunderclap")


func test_thunderclap_ward_credit() -> void:
	await _guarded_credit("thunderclap")


func test_thunderclap_farther_attacker() -> void:
	await _crowded("thunderclap")


func test_fire_front_bolt_credit() -> void:
	await _bolt_credit("fire_front")


func test_fire_front_ward_credit() -> void:
	await _guarded_credit("fire_front")


func test_fire_front_farther_attacker() -> void:
	await _crowded("fire_front")


func test_water_hammer_bolt_credit() -> void:
	await _bolt_credit("water_hammer")


func test_water_hammer_ward_credit() -> void:
	await _guarded_credit("water_hammer")


func test_water_hammer_farther_attacker() -> void:
	await _crowded("water_hammer")


func test_fogbank_bolt_credit() -> void:
	await _bolt_credit("fogbank")


func test_fogbank_ward_credit() -> void:
	await _guarded_credit("fogbank")


func test_fogbank_farther_attacker() -> void:
	await _crowded("fogbank")


func test_tremor_bolt_credit() -> void:
	await _bolt_credit("tremor")


func test_tremor_ward_credit() -> void:
	await _guarded_credit("tremor")


func test_tremor_farther_attacker() -> void:
	await _crowded("tremor")


func test_ground_wave_bolt_credit() -> void:
	await _bolt_credit("ground_wave")


func test_ground_wave_ward_credit() -> void:
	await _guarded_credit("ground_wave")


func test_ground_wave_farther_attacker() -> void:
	await _crowded("ground_wave")


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _rider(notes: Dictionary, id: String, uid: int, coat: bool, _owner_id: int) -> bool:
	if notes.get("pressure", -1) != uid or (coat and not notes.has("shed")):
		return false
	match id:
		"thunderclap":
			return notes.get("pressure",-1)==uid
		"fire_front":
			return notes.get("pressure",-1)==uid
		"water_hammer":
			return notes.get("pressure",-1)==uid
		"fogbank":
			return notes.get("pressure",-1)==uid
		"tremor":
			return notes.get("stumbled",-1)==uid
		"ground_wave":
			return notes.get("pressure",-1)==uid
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
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var spawn_at := d.player().slide(UP) + UP * near_.pos().y + axis * 1.43
	if id=="tremor":
		# Keep the same distance and bystander, but strike from solid floor.
		for turn: float in [1.25,-1.25,0.73,-0.73,0.0]:
			var trial := d.player().slide(UP) + UP * near_.pos().y + axis.rotated(UP,turn) * 1.43
			var base := StoneFloor.foot(c,trial)
			if base.is_finite() and absf(base.y)<0.20:
				spawn_at = trial
				break
	var enemy := d.spawn("alchemy_toad", spawn_at)
	if id=="tremor":
		await Kit.steps(self,3)
		t.check(is_instance_valid(enemy) and StoneFloor.foot(c,enemy.torso.global_position).is_finite(),
			"the farther sender stands on actual stone before striking")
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
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		# A real Ground Wave has two paths. The Ward stops the air front.
		# The slower earth pulse still travels through continuous stone.
		var ground := id == "ground_wave"
		var given: Dictionary = c._given if ground else {}
		var blocked: Dictionary = c.blocked if ground else {}
		var limit: float = c.budget if ground else 0.0
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		if ground:
			var uid := own.get_instance_id()
			t.check(blocked.has(uid) and notes.has("ward") and notes.has("stone") and notes.get("jolt")==uid
					and notes.get("pressure")==uid and notes.get("paid_off")==own and not notes.has("returned"),
					"only the floor route reaches the warded defender")
			if t.check(events.size()==1 and watch.affected and watch.landed and watch.struck.size()==1 and watch.struck.has(uid),
					"one actual jolt on the defender and no airborne second strike"):
				var h: HitEvent = events[0]
				var debit := float(given.get(uid,0.0))
				t.check(h.school=="earth" and h.caster_id==1 and h.get_meta(&"school_trial",false)
						and h.velocity.y>0.0 and debit>0.0 and debit<=limit+0.001 and absf(debit-h.momentum())<0.001,
						"the opposing earth contact accounts for the entire debit")
		else:
			t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
					and not notes.has("puppet") and not notes.has("risen") and not notes.has("overgrown") and not notes.has("planted")
					and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
					id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
