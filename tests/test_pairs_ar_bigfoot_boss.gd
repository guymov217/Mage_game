extends "res://tests/pair_wave_kit.gd"
const ID := "ar_bigfoot"


func test_moth_mother_keeps_flying_with_one_briefly_heavier_section() -> void:
	var d := await room("moth_mother")
	var a: Creature = d.active[0]
	var start := a.pos()
	var original := a.visual.scale
	var witness := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
	var hits := []
	d.impact_landed.connect(func(_h: HitEvent, target: Creature, p: VoxelPart, _result: Dictionary, trial: int):
		if target == a and trial > 0 and trial == witness.trial:
			hits.append({"part": p, "mass": p.mass}))
	var c := await cast_at(d, a, BOOK[ID])
	if _paid_sweep(witness, d.caster, c, "boss Bolt"):
		t.check(a.boss and a.pos().distance_to(start) > 0.01, "the boss moved during the drawing")
		t.check(d.projectiles.event_for(witness.trial) == c.ev, "this exact drawing entered the director")
		var notes: Dictionary = c.told
		var ready := await until(2 * HZ, func(): return _sweep_loss(witness, a) and notes.has("scaled"))
		if t.check(ready and hits.size() == 1 and is_instance_valid(c) and c.loads.size() == 1,
				"one director hit and one load on a living boss, cells %d, %s" % [witness.lost, notes.keys()]):
			var q: Dictionary = c.loads.front()
			var p: VoxelPart = hits.front().part
			var mass: float = hits.front().mass
			var span := float(q.end) - float(q.start)
			var stride := a._measured_speed(1.0)
			t.check(q.has("skin") and a.visual.has_meta(&"ar_bigfoot_section"), "a single animated section carries the change")
			print("BIGFOOT boss ", p.part_name, " cells ", witness.lost, " factor ", q.factor, " stride ", stride, " seconds ", span)
			t.check(q.f == a and q.part == p and p.mass > mass, "weight on the director's actual receiver")
			t.check(a.visual.scale == original and q.factor > 1.0 and q.factor <= 1.10001, "bounded local change")
			t.check(span > 0.0 and span <= 1.8 * float(c.home.room.dazes(a)) + 0.00001, "boss resistance shortens the effect")
			t.check(stride > 0.9 and stride < 1.0, "boss steering remains available")
			await Kit.steps(self, ceili(span * HZ) + 2)
			t.check(a.alive and not a.visual.has_meta(&"ar_bigfoot_section") and not a.has_meta(&"measure_owner") and a._measured_speed(1.0) == 1.0, "full steering restored")
			t.check(is_instance_valid(p) and is_equal_approx(p.mass, mass) and a.visual.scale == original, "mass and silhouette restored")
	await shut(d)
