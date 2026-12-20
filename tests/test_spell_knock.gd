extends Node
## EVERY SPELL IS PHYSICAL, the push (docs/tech/spell_physics.md 2.3, L4, H6, H7 and 10.1 "test_spell_knock"): every blow goes
## through Knockback, and the test reads Knockback's record, never the body's motion: P = gain_hit x |J| x school_k (hit_P)
## within transfer_pct for head-on and graze, three classes; the push follows the law's way; two casts on one part in one step
## stay two entries with their own schools (H6).

var t

const AT := Vector3(6.0, 0.0, 4.5)
const CAST0 := 700000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _fresh(c: Courtyard, old: Fighter) -> Fighter:
	if old != null and is_instance_valid(old):
		if Combat.current != null:
			Combat.current.fighters.erase(old)
		old.get_parent().queue_free()
	var root := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for h: Node in root.find_children("FlyingHat*", "RigidBody3D", true, false):
		h.queue_free()
	await _steps(4)
	var w := Wizard.spawn(c, AT, AT + Vector3(0, 0, -10), Color(0.3, 0.4, 0.3), 1, "ice", "Pushed", "adept")
	await _steps(120)
	return w.f


func test_the_push_is_the_laws_J_on_knockbacks_record() -> void:
	var c := _court()
	await _steps(4)
	var sp := SolidPieces.current
	var pct := float(SpellContact.data().tests.transfer_pct) / 100.0
	var f: Fighter = null
	var n := 0
	for school: String in ["earth", "fire", "arcane"]:
		for graze: bool in [false, true]:
			f = await _fresh(c, f)
			sp.clear()
			var cast := CAST0 + n
			n += 1
			var r0 := c.knock.record.size()
			var b0 := sp.blows.size()
			var head := f.head.global_position
			# (head-on: at the head's centre; graze: aimed to skim the side of his head)
			var aim := head + (Vector3(0.11, 0, 0) if graze else Vector3.ZERO)
			SpellPhysics.bolt({"school": school, "from": Vector3(aim.x, aim.y, -7.5), "to": aim, "size": 1, "cast": cast})
			await _steps(150)
			var mine := sp.blows.slice(b0).filter(func(b: Dictionary) -> bool: return int(b.cast) == cast)
			var pushes := c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == f and not bool(r.get("blast", false)))
			t.check(not mine.is_empty(), "%s %s: a blow landed" % [school, "graze" if graze else "head-on"])
			t.check(not pushes.is_empty(), "%s %s: Knockback pushed him" % [school, "graze" if graze else "head-on"])
			if mine.is_empty() or pushes.is_empty():
				continue
			var J := float(mine[0].J)
			var P := absf(Knockback.hit_P(J, Knockback.school_k(school)))
			var got := absf(float(pushes[0].P))
			t.check(absf(got - P) <= pct * P + 0.05, "%s %s: P on the record = hit_P(|J|) (%.2f vs %.2f, J %.2f)" % [school, "graze" if graze else "head-on", got, P, J])
			var way: Vector3 = mine[0].way
			t.check((pushes[0].dir as Vector3).dot(Knockback.clamp_way(way)) > 0.8, "%s: the push follows the law's way" % school)
	c.queue_free()


## H6: two casts on one part in one step stay two entries, each with its own school.
func test_two_casts_on_one_part_stay_two() -> void:
	var c := _court()
	await _steps(4)
	var f: Fighter = await _fresh(c, null)
	var q := HitQueue.current
	t.check(q != null, "the hit queue is in the scene")
	if q == null:
		return
	q.drain()
	var n0 := q.size()
	for k in 2:
		var ev := HitEvent.new()
		ev.school = ["fire", "earth"][k]
		ev.kind = "bolt"
		ev.point = f.torso.global_position
		ev.velocity = Vector3(0, 0, 1)
		q.push(ev, f, f.torso, 10.0, null, CAST0 + 900 + k, Vector3(0, 0, 1))
	t.check(q.size() - n0 == 2, "two casts on one part are two entries (%d)" % (q.size() - n0))
	var ev2 := HitEvent.new()
	ev2.school = "fire"
	ev2.kind = "bolt"
	ev2.point = f.torso.global_position
	ev2.velocity = Vector3(0, 0, 1)
	q.push(ev2, f, f.torso, 5.0, null, CAST0 + 900, Vector3(0, 0, 1))
	t.check(q.size() - n0 == 2, "a second blow of the same cast on the part merges into its entry")
	c.queue_free()
