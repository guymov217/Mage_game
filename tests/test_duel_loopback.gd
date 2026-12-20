extends "res://tests/duel_a_kit.gd"
## One in-process peer, one real host caster. No network singleton is started.

const Loopback := preload("res://scripts/duel/duel_loopback.gd")


func test_host_recognizes_at_120_ms_then_fires_once_at_fresh_aim() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var peer := Loopback.new(cs)
	cs.add_child(peer)
	var slot := cs.wizard.slot
	var fired: Array[CastEvent] = []
	cs.cast.connect(func(ev: CastEvent) -> void: fired.append(ev))
	var wire := stroke("M", "bolt").to_net()
	wire["spec"] = {"form": "burst", "subject": "water", "cost": 0}
	var start := cs.clock
	var mana := cs.pool.mana
	t.check(peer.send_stroke(slot, 1, wire), "stroke in flight")
	t.check(not peer.send_stroke(slot, 1, wire), "no duplicate while in flight")
	wire.q[0] = -999999
	wire.c[0] = -999.0
	await frames(13)
	t.check(cs.clock - start < 0.120 and cs.events.is_empty() and cs.pool.mana == mana, "no early charge or payment")
	await frames(3)
	if not t.check(cs.charge != null and cs.events.size() == 1 and fired.is_empty(), "exactly one charge, no fire yet"):
		done(c)
		return
	var ev := cs.charge.ev
	var lag := ev.charged_at - start
	t.check(lag >= 0.120 and lag < 0.120 + 1.0 / 120.0, "charge on first tick after 120 ms (%.4f)" % lag)
	t.check(ev.caster == cs.wizard and ev.slot == slot and ev.spec.form == "bolt" and ev.spec.subject == "fire",
		"host read the sampled M as Fire Bolt independently of claimed spec")
	t.check(ev.stroke.crosshair.x > 0.0 and ev.stroke.points[0].x > 0.0, "drawing snapshotted at send")
	t.check(cs.pool.mana < mana and cs.pool.mana == ev.mana_after, "host charged the real cost")
	start = cs.clock
	t.check(peer.send_fire(slot, 1, R) and not peer.send_fire(slot, 1, R), "one click in flight")
	c.caster.look(turn_px(30.0))
	await frames(13)
	t.check(cs.clock - start < 0.120 and fired.is_empty() and cs.pool.mana == ev.mana_after, "second delay, no second payment")
	var aim: Vector3 = cs.aim_at().point
	await frames(3)
	lag = ev.fired_at - start
	t.check(lag >= 0.120 and lag < 0.120 + 1.0 / 120.0, "fire on first tick after 120 ms (%.4f)" % lag)
	t.check(fired == [ev] and not ev.auto_fired and cs.charge == null, "one paid event released by click")
	t.check(ev.lock_point.distance_to(ev.press_point) > 0.5 and ev.lock_point.distance_to(aim) < 0.1, "aim at fire")
	t.check(not peer.send_fire(slot, 1, R) and not peer.send_stroke(slot, 1, wire), "spent id cannot be replayed")
	done(c)


func test_wrong_owner_or_late_click_cannot_spend_another_charge() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var peer := Loopback.new(cs)
	cs.add_child(peer)
	var slot := cs.wizard.slot
	var wire := stroke("M", "bolt").to_net()
	t.check(not peer.send_stroke(slot + 1, 99, wire), "cannot draw for another slot")
	t.check(not peer.send_fire(slot, 1, R), "no speculative click before a drawing")
	await frames(16)
	t.check(cs.events.is_empty() and cs.charge == null, "wrong slot never charged")
	t.check(peer.send_stroke(slot, 1, wire), "correct slot and id still valid")
	await frames(16)
	if not t.check(cs.charge != null, "real charge present"):
		done(c)
		return
	t.check(not peer.send_fire(slot + 1, 1, R) and not peer.send_fire(slot, 2, R)
		and not peer.send_fire(slot, 1, L), "reject another slot, another id or the empty hand")
	t.check(not peer.send_stroke(slot, 2, wire), "cannot overwrite the waiting charge")
	t.check(peer.send_fire(slot, 1, R), "valid click in flight")
	cs.drop_charge("dropped")
	# Another genuine release on the same hand, before the old click arrives.
	c.caster.stroke_started.emit(R, c.caster.lock_point)
	c.caster.stroke_released.emit(stroke("M", "bolt"), c.caster.lock_point)
	var replacement := cs.charge
	await frames(16)
	t.check(replacement != null and cs.charge == replacement and cs.events.size() == 2, "late click leaves replacement charged")
	t.check(not peer.send_fire(slot, 1, R), "expired id cannot take the new charge")
	done(c)


func test_bad_drawings_do_not_consume_the_id_and_a_burst_cannot_charge() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var peer := Loopback.new(cs)
	cs.add_child(peer)
	var slot := cs.wizard.slot
	var wire := stroke("M", "burst").to_net()
	var huge := PackedInt32Array()
	huge.resize(3 * (NetMsg.MAX_STROKE_POINTS + 1))
	for bad: Dictionary in [{"q": huge}, {"q": [1, 2, 3]}, {"q": PackedInt32Array([1, 2])},
			{"q": PackedInt32Array([1, 2, 5, 1, 2, 3])}, {"c": []}, {"b": [NAN, 0.0]},
			{"w": INF}, {"rel": -1}, {"hand": L}, {"dom": L}]:
		t.check(not peer.send_stroke(slot, 5, wire.merged(bad, true)), "discard invalid %s" % bad.keys()[0])
	var fired: Array[CastEvent] = []
	cs.cast.connect(func(ev: CastEvent) -> void: fired.append(ev))
	t.check(peer.send_stroke(slot, 5, wire) and peer.send_fire(slot, 5, R), "quick click while the stroke travels")
	await frames(16)
	t.check(cs.charge == null and fired.size() == 1 and fired[0].spec.form == "burst", "Burst goes out once on release")
	t.check(not peer.send_fire(slot, 5, R), "instant spell has no pending click")
	done(c)
