extends "res://tests/clutter_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_clockwork_swing_bolt_credit() -> void:
	await _bolt_credit("clockwork_swing")


func test_clockwork_swing_ward_credit() -> void:
	await _guarded_credit("clockwork_swing")


func test_clockwork_swing_farther_attacker() -> void:
	await _crowded("clockwork_swing")


func test_second_charge_bolt_credit() -> void:
	await _bolt_credit("second_charge")


func test_second_charge_ward_credit() -> void:
	await _guarded_credit("second_charge")


func test_second_charge_farther_attacker() -> void:
	await _crowded("second_charge")


func test_amber_wave_bolt_credit() -> void:
	await _bolt_credit("amber_wave")


func test_amber_wave_ward_credit() -> void:
	await _guarded_credit("amber_wave")


func test_amber_wave_farther_attacker() -> void:
	await _crowded("amber_wave")


func test_wall_return_bolt_credit() -> void:
	await _bolt_credit("wall_return")


func test_wall_return_ward_credit() -> void:
	await _guarded_credit("wall_return")


func test_wall_return_farther_attacker() -> void:
	await _crowded("wall_return")


func test_spotlight_exit_bolt_credit() -> void:
	await _bolt_credit("spotlight_exit")


func test_spotlight_exit_ward_credit() -> void:
	await _guarded_credit("spotlight_exit")


func test_spotlight_exit_farther_attacker() -> void:
	await _crowded("spotlight_exit")


func test_light_pipe_bolt_credit() -> void:
	await _bolt_credit("light_pipe")


func test_light_pipe_ward_credit() -> void:
	await _guarded_credit("light_pipe")


func test_light_pipe_farther_attacker() -> void:
	await _crowded("light_pipe")


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and not c.ev.result.echo and c.ev.get_meta(&"unique_pair",-1)==c.cast_id and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","loose","stored","returned","paid_off","magnet","concussion","reversed","turned"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if not notes.has("paid_off") or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	match credit.id:
		"clockwork_swing":
			return String(notes.get("hit",""))!="" and notes.has("wound")
		"second_charge":
			return int(notes.get("launches",0))>0 and _point_record(notes,"heading")
		"amber_wave":
			return String(notes.get("hit",""))!="" and _point_record(notes,"low_ring")
		"wall_return":
			return _point_record(notes,"listening") or _point_record(notes,"open")
		"spotlight_exit":
			return _point_record(notes,"chosen") or _point_record(notes,"dark")
		"light_pipe":
						var lamp: OmniLight3D = credit.lamp
			return is_instance_valid(lamp) and lamp.is_visible_in_tree() and lamp.light_energy>0.0 \
				and _point_record(notes,"opened") and _point_record(notes,"intake") \
				and notes.intake.distance_to(lamp.global_position)<0.03 and notes.has("fed") and notes.get("lit")==uid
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


func _supply_light(d: CreatureDirector, credit: Dictionary) -> void:
	if credit.id!="light_pipe":
		return
	var lamp := OmniLight3D.new()
	lamp.name = "ReadingLantern"
	lamp.light_energy = 9.0
	d.yard.add_child(lamp)
	lamp.global_position = d.wizard.f.torso.global_position+Vector3.RIGHT*1.16
	credit.lamp = lamp


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	_supply_light(d,credit)
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, instance_from_id(int(w.target)) as Creature) and _rider(notes, credit, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	_supply_light(d,credit)
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id], true)
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	await Kit.steps(self, 2)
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
	var contacts := []
	if id=="second_charge":
		d.impact_landed.connect(func(h: HitEvent, target: Creature, part: VoxelPart, result: Dictionary, trial: int) -> void:
			if trial==int(w.trial):
				var valid: bool = is_instance_valid(part) and part.fighter==target and not result.is_empty() and not result.get("blocked",false) and h.momentum()>0.0
				contacts.append({"target":target.get_instance_id(),"tick":Engine.get_physics_frames(),"school":h.school,"valid":valid}))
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, instance_from_id(int(far_w.target)) as Creature) and _rider(notes, credit, far_w.target, true))
	t.check(removed and _returned(notes,credit,far_w.target), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	var expected := [far_w.target]
	if id == "second_charge":
		# The authorised replay is a separate contact by the same paid hand.
		expected.append(far_w.target)
		print("CHARGE_CONTACTS trial=",w.trial," sender=",far_w.target," nearer=",w.target," recipients=",victims," contacts=",contacts," marks=",notes.keys())
		t.check(notes.get("second",-1)==far_w.target and notes.get("launches",0)==1 and notes.get("axis")==notes.get("heading"),"only the straight replay reached the original attacker")
		if t.check(contacts.size()==2,"one impact and exactly one delayed replay"):
			t.check(contacts[0].target==far_w.target and contacts[1].target==far_w.target
				and contacts[0].school=="time" and contacts[1].school=="animation"
				and contacts[1].tick>contacts[0].tick and contacts[0].valid and contacts[1].valid,
				"two positive, separately landed hits belong to the same attacker and trial")
	t.check(victims == expected and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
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
	var pane := DuelWard.of(m.wizard(0))
	var first := pane.strikes.size()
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
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(pane.strikes.size()==first+1 and float(pane.strikes[first].cost)>0.0, id+" one real frontal Ward payment")
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and _no_body_rider(notes)
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
