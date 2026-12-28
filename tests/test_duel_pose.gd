extends "res://tests/duel_a_kit.gd"
## Round-trip through Godot's object-free wire encoding, including a fresh
## court with different instance ids and a real hand-drawn, charged spell.
const Pose := preload("res://scripts/duel/duel_pose.gd")


func _match(local_slot := 0) -> DuelMatch:
	var m := DuelMatch.start(self, {"mode": "net", "foe": "dummy", "headless": true, "seed": 441, "local_slot": local_slot})
	m.inputs[0].frame_clock = true
	m._fight()
	return m


func _wire(data: Dictionary) -> Dictionary:
	var bytes := var_to_bytes(data)
	print("POSE bytes ", bytes.size())
	t.check(bytes.size() <= 5120, "bounded pose packet")
	return bytes_to_var(bytes)


func test_private_vitality_uses_the_host_heart_and_clears_missing_samples() -> void:
	var pose := Pose.new()
	var m := _match()
	await frames(34)
	var host := m.wizard(1).f
	host.blood = 77.5
	host.heart_t = 1.5
	var expected := host.vitality()
	var wound := _wire(pose.capture(m, 1))
	t.check(expected > 0.0 and expected < 0.2 and not wound.fighters[0].has("vitality")
			and is_equal_approx(wound.fighters[1].get("vitality", -1.0), expected), "only the owner receives the failing heart")
	t.check(not host.has_meta(&"ord_remote_vitality"), "capturing does not alter the host")
	host.state = "dead"
	var fatal := _wire(pose.capture(m, 1))
	m.queue_free()
	await frames(3)
	m = _match(1)
	m.opts.replica = true
	pose.freeze(m, 1)
	var guest := m.wizard(1).f
	var hud := m.court.hud
	t.check(hud.slot == 1 and not hud.visible_elements().has("health"), "no previous body on a joining client")
	t.check(not guest.has_meta(&"ord_remote_vitality"), "no guess before the first frame")
	t.check(pose.apply(m, wound) and is_equal_approx(guest.get_meta(&"ord_remote_vitality", -1.0), expected),
			"the guest sees the host result even without a heart timer")
	t.check(hud.visible_elements().has("health") and is_equal_approx(hud.health_fraction(), expected),
			"guest HUD reads its own seat's complete injury")
	t.check(guest.heart_t < 0.0 and guest.blood == 77.5 and guest.vitality() > expected
			and not m.wizard(0).f.has_meta(&"ord_remote_vitality"), "no invented local injury or opponent reading")
	var stale := fatal.duplicate(true)
	stale.round += 1
	t.check(not pose.apply(m, stale) and is_equal_approx(guest.get_meta(&"ord_remote_vitality", -1.0), expected),
			"wrong round cannot overwrite the current sample")
	for bad in [null, NAN, INF, -0.01, 1.01, "1.0"]:
		var broken := wound.duplicate(true)
		if bad == null:
			broken.fighters[1].erase("vitality")
		else:
			broken.fighters[1].vitality = bad
		t.check(pose.apply(m, broken) and not guest.has_meta(&"ord_remote_vitality"), "old protocol or invalid reading clears the mirror")
		t.check(not hud.visible_elements().has("health"), "an absent or invalid sample cannot display a stale heart")
		t.check(pose.apply(m, wound) and is_equal_approx(guest.get_meta(&"ord_remote_vitality", -1.0), expected),
				"one complete update restores the mirror")
	t.check(pose.apply(m, fatal) and not guest.alive and guest.get_meta(&"ord_remote_vitality", -1.0) == 0.0,
			"a confirmed death has a real zero value")
	t.check(hud.visible_elements().has("health") and hud.health_fraction() == 0.0, "the guest sees zero on death")
	pose.freeze(m, 1)
	t.check(not guest.has_meta(&"ord_remote_vitality"), "rebinding discards the old reading")
	m.queue_free()
	await frames(3)


func test_pose_drives_both_bodies_score_ward_and_damage() -> void:
	var pose := Pose.new()
	var m := _match()
	await frames(34)
	m.score = [1, 0]
	m.casters[1].pool.mana = 23.5
	m.casters[1].pool.focus = 44.0
	m.inputs[0].press(L)
	await frames(3)
	var a := m.wizard(0)
	var b := m.wizard(1)
	var wd := DuelWard.of(a)
	t.check(wd.up, "empty hand raised host Ward")
	wd.hp *= 0.6
	b.f.torso.remove_voxels([0, 1, 2], false, false)
	b.f.state = "down"
	var at := b.f.torso.global_position
	var hand := a.f.arm.R.fore as VoxelPart
	var right := hand.global_transform
	var tip := a.tip()
	var snap := _wire(pose.capture(m))
	m.queue_free()
	await frames(3)
	m = _match()
	pose.freeze(m)
	m.cams[1].yaw = 0.654
	pose.apply(m, snap)
	await frames(18)
	a = m.wizard(0)
	b = m.wizard(1)
	t.check(m.cams[1].current and is_equal_approx(m.cams[1].yaw, 0.654), "local input keeps its camera")
	t.check(b.f.torso.freeze and at.distance_to(b.f.torso.global_position) < 0.002, "no guest drift")
	t.check(a.f.arm.R.fore.global_transform.is_equal_approx(right) and a.tip().distance_to(tip) < 0.002, "forearm and wand")
	t.check(b.f.state == "down" and b.f.torso.alive[1] == 0 and m.court.rules.voxels_lost(b) == 3, "ragdoll and exact losses")
	t.check(DuelWard.of(a).up and is_equal_approx(DuelWard.of(a).hp, snap.fighters[0].hp), "host durability, no guest regen")
	t.check(m.casters[1].pool.mana == snap.fighters[1].mana and m.casters[1].pool.focus == snap.fighters[1].focus, "resources")
	t.check(m.score == [1, 0] and m.step_n == snap.step, "score and clock from host")
	snap.round += 1
	snap.score = [2, 0]
	pose.apply(m, snap)
	t.check(m.score == [1, 0], "wrong round ignored")
	m.queue_free()
	await frames(3)


func test_remote_stroke_becomes_the_actual_host_charge_and_clears() -> void:
	var pose := Pose.new()
	var m := _match()
	await frames(36)
	var ci: CasterInput = m.inputs[0]
	ci.press(R)
	for i in 110:
		ci.look(Vector2(2.0, sin(i * 0.05) * 3.0))
	var drawing := _wire(pose.capture(m))
	ci.cancel()
	await frames(45)
	await charge_bolt(m.court)
	var cs: Caster = m.casters[0]
	t.check(cs.charge != null, "drawn host fire bolt charged")
	var charged := _wire(pose.capture(m))
	await tap(m.court)
	var fired := _wire(pose.capture(m))
	pose.freeze(m)
	pose.apply(m, drawing)
	t.check(ci.drawing and is_instance_valid(ci.trace) and ci.trace.pts.size() == Pose.POINTS, "bounded live trace")
	pose.apply(m, charged)
	var has_orb := cs.charge != null and cs.charge.school == "fire" and cs.charge.form == "bolt"
	t.check(has_orb and cs.pool.charged and not ci.drawing, "host charge shrinks the trace")
	var same := cs.charge
	pose.apply(m, charged)
	t.check(cs.charge == same, "a repeated update keeps the existing orb")
	pose.apply(m, fired)
	t.check(not ci.charged() and not cs.pool.charged, "host fired, no second local cast")
	m.queue_free()
	await frames(3)


func test_a_dropped_wound_page_recovers_and_an_interrupted_stroke_cancels() -> void:
	var pose := Pose.new()
	var m := _match()
	await frames(34)
	var w := m.wizard(1)
	w.f.swap_hands()
	w.f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
	var ci: CasterInput = m.inputs[1]
	ci.press(L)
	ci.look(Vector2(90, 23))
	var first := pose.capture(m)
	t.check(first.fighters[1].scars.size() == Pose.WOUNDS, "large loss is paged")
	var second := _wire(pose.capture(m))
	var again := _wire(pose.capture(m))
	m.queue_free()
	await frames(3)
	m = _match()
	pose.freeze(m)
	pose.apply(m, second)
	w = m.wizard(1)
	t.check(m.court.rules.voxels_lost(w) == Pose.WOUNDS + 3, "full damage before the lost page arrives")
	t.check(m.inputs[1].wand_hand() == L and m.inputs[1].drawing, "left wand and active host line")
	pose.apply(m, again)
	t.check(w.f.torso.dead_voxels().size() == Pose.WOUNDS + 3, "missed page repainted")
	m._stop_casting()
	t.check(not m.inputs[1].drawing, "round change cancels the remote preview cleanly")
	m.queue_free()
	await frames(3)


func test_guest_sees_own_quill_estimate_and_localized_notices_without_casting() -> void:
	var pose := Pose.new()
	var m := _match()
	await frames(36)
	var ci: CasterInput = m.inputs[1]
	ci.press(R)
	ci.look(Vector2(30.0, -21.0))
	ci.caster.preview = {"school": "fire", "cost": 17.5, "debt": 3.5, "perfect": true}
	var drawing := _wire(pose.capture(m))
	t.check(not drawing.fighters[0].has("ink"), "no opponent cost hint")
	ci.cancel()
	var cleared := _wire(pose.capture(m))
	await charge_bolt(m.court)
	var ev: CastEvent = m.casters[0].charge.ev
	var wire: Dictionary = bytes_to_var(var_to_bytes(OrdanHud.duel_notice(ev)))
	var refused := OrdanHud.duel_notice(ev, true)
	var expected := SpellNames.of(ev.spec, "de")
	m.queue_free()
	await frames(3)
	m = _match(1)
	pose.freeze(m)
	var guest: Caster = m.casters[1]
	guest.language = "de"
	var hud := m.court.hud
	pose.apply(m, drawing)
	t.check(hud.caster == guest and hud.pool == guest.pool, "guest HUD belongs to slot one")
	t.check(guest.preview.get("cost") == 17.5 and guest.preview.get("debt") == 3.5 and guest.preview.get("perfect"), "live quill cost and blood debt")
	drawing.fighters[1].ink = Vector3(INF, INF, 0.0)
	pose.apply(m, drawing)
	t.check(guest.preview.is_empty(), "non-finite estimate ignored")
	pose.apply(m, cleared)
	t.check(guest.preview.is_empty(), "no stale cost after release")
	var mana := guest.pool.mana
	hud.apply_notice({"school": "fire"})
	t.check(hud._pending_caption.is_empty(), "malformed label ignored")
	hud.apply_notice(wire)
	t.eq(hud._pending_caption.get("text"), expected, "local spell name from parts")
	hud._pending_caption.clear()
	for i in Tuning.i("hud.name_teach_casts"):
		hud.apply_notice(wire)
		hud._pending_caption.clear()
	hud.apply_notice(wire)
	t.eq(hud._pending_caption.get("text"), expected, "and still named after its first casts")
	hud.apply_notice(refused)
	t.eq(hud.caption_kind, "refused", "native refused-form caption")
	t.check(guest.events.is_empty() and guest.pool.mana == mana and guest.charge == null, "labels never recast or spend")
	m.queue_free()
	await frames(3)
