extends Node
## EVERY SPELL IS PHYSICAL, the Ward (docs/tech/spell_physics.md 4.4 and 10.1 "test_spell_ward", H1, C2): a spell that meets a
## warded wizard meets the Ward's curved pane in front of him, never him. The holder is pushed by defense.ward_push x the
## incoming NORMAL momentum (push only: no apply_hit, no voxels), the Ward loses durability 25-40 for an uncharged bolt of every
## school and size, a great charged bolt breaks it, matter drops in front of him and live energy (light, arcane) leaves along
## the pane's mirror. Coverage is Knockback.ward_check's (the Ward task's; here the test's own).

var t

const AT := Vector3(6.0, 0.0, 4.5)
const FROM_Z := -7.5
const CAST0 := 300000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _wiz(c: Courtyard) -> Fighter:
	var w := Wizard.spawn(c, AT, AT + Vector3(0, 0, -10), Color(0.3, 0.3, 0.5), 1, "ice", "Warded", "adept")
	await _steps(120)
	return w.f


func _shoot(f: Fighter, school: String, cast: int, size := 1, charge := 1.0) -> SolidPieces.Piece:
	var aim := f.torso.global_position + Vector3(0, 0.2, 0)
	return SpellPhysics.bolt({"school": school, "from": Vector3(aim.x, aim.y, FROM_Z), "to": aim, "size": size, "charge": charge, "cast": cast})


func test_the_ward_takes_it_and_pushes_him_by_half_the_normal_momentum() -> void:
	var c := _court()
	await _steps(4)
	var f := await _wiz(c)
	var sp := SolidPieces.current
	var phys := SpellPhysics.current
	var old := Knockback.ward_check
	Knockback.ward_check = func(who: Fighter, _dir: Vector3) -> bool: return who == f
	var n := 0
	for school: String in ["earth", "arcane", "fire", "light"]:
		var cast := CAST0 + n
		n += 1
		sp.clear()
		phys.ward_hp.clear()
		var l0 := phys.ward_log.size()
		var r0 := c.knock.record.size()
		var b0 := sp.blows.size()
		var p := _shoot(f, school, cast)
		var p0 := p.mass_kg * p.vel.length()
		await _steps(150)
		var logs := phys.ward_log.slice(l0)
		t.check(logs.size() >= 1, "%s: the Ward took it (%d)" % [school, logs.size()])
		t.check(sp.blows.slice(b0).filter(func(b: Dictionary) -> bool: return int(b.cast) == cast).is_empty(), "%s: no blow on him behind the Ward (no apply_hit, no chips)" % school)
		if logs.is_empty():
			continue
		var lg: Dictionary = logs[0]
		var want := Tuning.f("defense.ward_push") * p0
		t.check(absf(float(lg.push) - want) <= 0.1 * want + 0.3, "%s: the holder's push is ward_push x the incoming normal momentum (%.2f vs %.2f)" % [school, lg.push, want])
		var pushes := c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == f)
		t.check(not pushes.is_empty(), "%s: and he is pushed (Knockback)" % school)
		if not pushes.is_empty():
			var P := Knockback.hit_P(float(lg.push), Knockback.school_k(school))
			t.check(absf(float(pushes[0].P) - P) <= 0.1 * absf(P) + 0.05, "%s: on Knockback's record, P = hit_P(push) (%.2f vs %.2f)" % [school, pushes[0].P, P])
			t.check(bool(pushes[0].get("warded", false)), "%s: a warded push" % school)
		var con := phys.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast and bool(r.ward))
		t.check(not con.is_empty() and String(con[0].surface) == "ward", "%s: the contact is on the Ward's pane" % school)
		if school == "earth":
			t.check(p.state != SolidPieces.FLY or p.vel.z < 1.0, "earth: the stone stops and drops in front of him")
	Knockback.ward_check = old
	c.queue_free()


## C2: durability 25-40 for an uncharged bolt of every school and size; a great charged bolt breaks a full Ward.
func test_ward_durability_cost() -> void:
	var rng: Array = SpellContact.data().tests.ward_cost
	var lo := float(rng[0])
	var hi := float(rng[1])
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var worst := 0.0
	for s: Dictionary in raw.schools:
		for size in 3:
			var p := SpellPhysics.momentum(String(s.id), "bolt", size, 1.0)
			var cost := SpellContact.ward_cost(p, 1.0)
			t.check(cost >= lo - 1e-3 and cost <= hi + 1e-3, "%s size %d: the Ward pays %.1f (%s..%s)" % [s.id, size, cost, lo, hi])
	var cmax := Tuning.f("casting.charge_power_max")
	for school: String in ["earth", "water", "metal"]:
		var p := SpellPhysics.momentum(school, "bolt", 2, cmax)
		worst = maxf(worst, SpellContact.ward_cost(p, cmax))
	t.check(worst >= Tuning.f("defense.ward_durability"), "a great charged bolt breaks a full Ward (%.0f >= %.0f)" % [worst, Tuning.f("defense.ward_durability")])


## A great charged earth bolt breaks his Ward in the scene: the log says broken, and the next bolt meets him.
func test_a_great_charged_bolt_breaks_it() -> void:
	var c := _court()
	await _steps(4)
	var f := await _wiz(c)
	var sp := SolidPieces.current
	var phys := SpellPhysics.current
	var old := Knockback.ward_check
	Knockback.ward_check = func(who: Fighter, _dir: Vector3) -> bool: return who == f
	phys.ward_hp.clear()
	_shoot(f, "earth", CAST0 + 50, 2, Tuning.f("casting.charge_power_max"))
	await _steps(300)
	var broke := phys.ward_log.filter(func(l: Dictionary) -> bool: return bool(l.broken))
	t.check(not broke.is_empty(), "the great charged bolt broke his Ward (%s)" % [phys.ward_log.map(func(l: Dictionary) -> float: return snappedf(float(l.hp), 0.1))])
	sp.clear()
	var b0 := sp.blows.size()
	_shoot(f, "fire", CAST0 + 51)
	await _steps(300)
	t.check(sp.blows.slice(b0).any(func(b: Dictionary) -> bool: return int(b.cast) == CAST0 + 51), "with his Ward broken, the next bolt strikes him")
	Knockback.ward_check = old
	c.queue_free()
