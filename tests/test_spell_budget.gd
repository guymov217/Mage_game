extends Node
## EVERY SPELL IS PHYSICAL, the budget (docs/tech/spell_physics.md 8 and 10.1 "test_spell_budget"): the gate COUNTS, it never
## times (flaky headless). Live spell bodies in the duel never pass spell_physics.bodies_max (the oldest is retired, never a
## blow), and a volley of casts landing on one wizard in one step lands at most spell.hit_queue_per_tick apply_hit calls on him
## per step (HitQueue, H5), every blow still landing in its turn.

var t

const CAST0 := 900000
const AT := Vector3(6.0, 0.0, 4.5)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _live(sp: SolidPieces) -> int:
	return sp.pieces.filter(func(q: SolidPieces.Piece) -> bool: return q.clash and q.state == SolidPieces.FLY).size()


func test_live_bodies_never_pass_bodies_max() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	await _steps(4)
	var sp := SolidPieces.current
	sp.clear()
	var cap := Tuning.i("spell_physics.bodies_max")
	var n := cap + 8
	var first: Array = []
	var cap0 := int(SpellPhysics.current.stats.capped)
	# (n bolts up into the night sky, each its own cast, fanned so no two meet: nothing to hit for longer than the volley)
	for i in n:
		var a := TAU * float(i) / float(n)
		var from := Vector3(cos(a) * 1.5, 1.5, sin(a) * 1.5)
		var p := SpellPhysics.bolt({"school": ["fire", "lightning", "arcane", "light"][i % 4], "from": from, "to": from + Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4), "size": 0, "cast": CAST0 + i})
		first.append(p)
		t.check(_live(sp) <= cap, "after bolt %d: %d live bodies <= %d" % [i, _live(sp), cap])
	var most := 0
	for s in 12:
		await _steps(1)
		most = maxi(most, _live(sp))
	t.check(most <= cap, "in flight: at most %d live bodies (%d)" % [cap, most])
	t.check(int(SpellPhysics.current.stats.capped) - cap0 == n - cap, "%d retired (%d)" % [n - cap, int(SpellPhysics.current.stats.capped) - cap0])
	for i in n - cap:
		var p: SolidPieces.Piece = first[i]
		t.check(p.outcome == "capped", "bolt %d, among the oldest, was the one retired (%s)" % [i, p.outcome])
	var blows := sp.blows.filter(func(b: Dictionary) -> bool: return int(b.cast) >= CAST0 and int(b.cast) < CAST0 + n)
	t.check(blows.is_empty(), "a retired body never strikes (%d blows)" % blows.size())
	c.queue_free()
	await _steps(2)


func test_a_volley_lands_one_apply_hit_per_wizard_per_step() -> void:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	await _steps(4)
	var w := Wizard.spawn(c, AT, AT + Vector3(0, 0, -10), Color(0.3, 0.4, 0.3), 1, "ice", "Volley", "adept")
	var f: Fighter = w.f
	await _steps(120)
	var per := Tuning.i("spell.hit_queue_per_tick")
	var per_tick := {}
	var total := [0]
	c.hits.landed.connect(func(_ev: HitEvent, who: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
		if who == f:
			var k := Engine.get_physics_frames()
			per_tick[k] = int(per_tick.get(k, 0)) + 1
			total[0] += 1)
	# (six casts from six sides of the torso, timed to arrive in the same step)
	var aim := f.torso.global_position
	var schools := ["fire", "earth", "lightning", "arcane", "ice", "water"]
	for i in schools.size():
		var a := deg_to_rad(-60.0 + 24.0 * float(i))
		var from := aim + Vector3(sin(a), 0.1 * float(i % 2), -cos(a)) * 2.0
		SpellPhysics.bolt({"school": schools[i], "from": from, "to": aim, "size": 1, "cast": CAST0 + 100 + i, "speed": 20.0})
	await _steps(120)
	var most := 0
	for k: int in per_tick.keys():
		most = maxi(most, int(per_tick[k]))
	t.check(total[0] >= 3, "the volley landed (%d blows on him)" % total[0])
	t.check(most <= per, "at most %d apply_hit on him per step (%d)" % [per, most])
	t.check(c.hits.size() == 0, "nothing still waits in the queue")
	c.queue_free()
	await _steps(2)
