extends Node
## EVERY SPELL IS PHYSICAL, blast fronts (docs/tech/spell_physics.md 6, 4.3 M6; forms.nova and forms.rune in the data): a Nova's
## ring goes out from the caster and strikes each thing in its radius ONCE as it reaches it: a wizard is thrown away from the
## centre (Knockback.on_blast at p x his unblocked share, falling off with distance), a wizard behind a stone screen takes less,
## the caster none; a Breakable is struck once; a live bolt of another cast is bent outward by momentum (a light fire bolt more
## than a stone). A rune's boom is the same front from its glyph: it lifts the wizard standing on it and never severs.

var t

const AT := Vector3(6.0, 0.0, 4.5)
const CAST0 := 950000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _wiz(c: Courtyard, at: Vector3, face: Vector3, nm: String) -> Fighter:
	var w := Wizard.spawn(c, at, face, Color(0.35, 0.3, 0.4), 1, "ice", nm, "adept")
	return w.f


func _mine(cast: int, what: String) -> Array:
	return SpellPhysics.current.blasts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast and String(r.what) == what)


## The pure side: the class's push share of a blast (the law head-on, at most 1).
func test_push_share_by_class() -> void:
	t.check(absf(SpellPhysics.push_share("plasma") - 1.0) < 0.05, "fire gives its whole blast (%.2f)" % SpellPhysics.push_share("plasma"))
	t.check(absf(SpellPhysics.push_share("stone") - 1.0) < 0.01, "stone gives its whole blast, never more (%.2f)" % SpellPhysics.push_share("stone"))
	t.check(SpellPhysics.push_share("gust") > 0.6 and SpellPhysics.push_share("gust") < 0.8, "air: 30%% leaves as streams (%.2f)" % SpellPhysics.push_share("gust"))
	t.check(SpellPhysics.push_share("phantom") < 0.01, "illusion pushes nothing (%.2f)" % SpellPhysics.push_share("phantom"))
	t.check(SpellPhysics.push_share("arcane") <= 1.0, "arcane never bounces a blast back (%.2f)" % SpellPhysics.push_share("arcane"))


func test_a_nova_throws_each_once_away_from_the_caster() -> void:
	var c := _court()
	await _steps(4)
	var caster := _wiz(c, AT, AT + Vector3(0, 0, 10), "Caster")
	var open := _wiz(c, AT + Vector3(1.6, 0, 0), AT + Vector3(-10, 0, 0), "Open")
	var behind := _wiz(c, AT + Vector3(-1.7, 0, 0), AT + Vector3(10, 0, 0), "Behind")
	await _steps(120)
	# (a stone screen between the caster and the wizard on his left; a crate in the ring in front of him)
	Breakable.make(c, "sp_wall_stone", "stone", AT + Vector3(-0.85, 0, 0), PI * 0.5, Courtyard._box(Vector3(1.2, 2.4, 0.3)), Vector3(0, 1.2, 0), [], {}, false, 6.0)
	var crate := Breakable.make(c, "sp_wall_stone", "wood", AT + Vector3(0, 0, 1.5), 0.0, Courtyard._box(Vector3(0.6, 0.6, 0.6)), Vector3(0, 0.3, 0), [], {}, false, 1.0)
	await _steps(3)
	var hp0 := crate.hp
	var struck := [0]
	crate.hit.connect(func(_p: Breakable, _a: Vector3, _J: float, _d: Vector3) -> void: struck[0] += 1)
	var r0 := c.knock.record.size()
	var o0 := Knockback.com(open)
	var k0 := Knockback.com(caster)
	var cast := CAST0
	var fr := SpellPhysics.blast({"school": "fire", "form": "nova", "cast": cast, "caster": caster, "centre": Knockback.com(caster), "size": 1, "charge": 1.0})
	t.check(not fr.is_empty() and float(fr.p) > 15.0, "the Nova carries the grammar's momentum (%.1f N s)" % float(fr.get("p", 0.0)))
	t.check(float(fr.get("R", 0.0)) > 1.8, "its ring reaches %.1f m" % float(fr.get("R", 0.0)))
	await _steps(2)
	t.check(_mine(cast, "wizard").is_empty(), "the ring has not reached anyone yet (it travels)")
	await _steps(60)
	var wz := _mine(cast, "wizard")
	var by := {}
	for r: Dictionary in wz:
		by[(r.f as Fighter).get_instance_id()] = int(by.get((r.f as Fighter).get_instance_id(), 0)) + 1
	t.check(not by.has(caster.get_instance_id()), "the caster is never struck by his own ring")
	t.eq(int(by.get(open.get_instance_id(), 0)), 1, "the open wizard is struck once")
	t.eq(int(by.get(behind.get_instance_id(), 0)), 1, "the covered wizard is reached once")
	var sh := {}
	for r: Dictionary in wz:
		sh[(r.f as Fighter).get_instance_id()] = float(r.share)
	t.check(float(sh.get(open.get_instance_id(), 0.0)) > 0.85, "in the open every ray reaches him (%.2f)" % float(sh.get(open.get_instance_id(), 0.0)))
	t.check(float(sh.get(behind.get_instance_id(), 1.0)) < 0.6, "behind the screen most rays are stopped (%.2f)" % float(sh.get(behind.get_instance_id(), 1.0)))
	var blasts := c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == open and bool(r.get("blast", false)))
	t.check(not blasts.is_empty(), "Knockback threw the open wizard (on_blast)")
	if not blasts.is_empty():
		var out := Vector3(1, 0, 0)
		t.check((blasts[0].dir as Vector3).dot(out) > 0.6, "away from the caster (%s)" % blasts[0].dir)
	await _steps(40)
	var o1 := Knockback.com(open)
	t.check((o1 - o0).x > 0.05, "he moved away from the ring's centre (%.2f m)" % (o1 - o0).x)
	t.check(Knockback.com(caster).distance_to(k0) < 0.08, "the caster stays (%.3f m)" % Knockback.com(caster).distance_to(k0))
	t.eq(struck[0], 1, "the crate is struck once")
	t.check(crate.hp < hp0 or crate.broken, "and loses hp (%.1f -> %.1f)" % [hp0, crate.hp])
	c.queue_free()


## M6: the front is a moving medium: a live bolt of another cast it crosses is pushed outward, by momentum.
func test_the_front_bends_live_bolts_by_momentum() -> void:
	var c := _court()
	await _steps(4)
	var deg := {}
	var n := 0
	for school: String in ["fire", "earth"]:
		SolidPieces.current.clear()
		SpellPhysics.current.clear()
		var bc := CAST0 + 10 + n
		var nc := CAST0 + 20 + n
		n += 1
		# (a bolt crossing the lane along +x; the Nova's centre ahead of it, 0.9 m beside its path: the ring goes out across it.
		# A ring behind a bolt faster than the front (12 m/s) never catches it)
		SpellPhysics.bolt({"school": school, "from": Vector3(2.0, 1.2, 4.5), "to": Vector3(12.0, 1.2, 4.5), "size": 1, "cast": bc})
		await _steps(14)
		SpellPhysics.blast({"school": "air", "form": "nova", "cast": nc, "centre": Vector3(6.4, 1.2, 3.6), "size": 1, "charge": 1.0})
		await _steps(30)
		var r := _mine(nc, "spell")
		t.check(not r.is_empty(), "%s: the ring crossed the bolt" % school)
		if not r.is_empty():
			deg[school] = float(r[0].deflect_deg)
			t.check((r[0].way as Vector3).z > 0.3, "%s: pushed outward, away from the ring's centre" % school)
	if deg.size() == 2:
		t.check(float(deg.fire) > 2.0 * float(deg.earth), "a light fire bolt bends far more than a stone (%.1f vs %.1f deg)" % [deg.fire, deg.earth])
		t.check(float(deg.earth) > 0.5, "the stone bends a little (%.1f deg)" % deg.earth)
	c.queue_free()


## The Nova played through the VFX director: the caster's charged orb breaks into the ring; the foe beside him is thrown.
func test_the_vfx_nova_is_the_front() -> void:
	var c := _court()
	await _steps(4)
	var caster := _wiz(c, AT, AT + Vector3(0, 0, 10), "Caster")
	var foe := _wiz(c, AT + Vector3(0, 0, 1.4), AT + Vector3(0, 0, -10), "Foe")
	await _steps(120)
	var d := VfxDirector.attach(c, true)
	d.feel.drive_time_scale = false
	d.floor_y = 0.0
	var r0 := c.knock.record.size()
	var hits := [0]
	var fx := d.play({"school": "fire", "form": "nova", "size": 1, "charge": 1.0, "from": caster.torso.global_position + Vector3(0, 0.3, 0.3), "to": foe.torso.global_position,
		"surface": "body", "hold_frames": 2, "on_impact": func(_f: SpellFx, _a: Vector3, _n: Vector3, _J: float) -> void: hits[0] += 1})
	fx.set_meta("caster_fighter", caster)
	for s in 150:
		await _steps(1)
	t.check(not fx.blast_front.is_empty(), "the Nova sent its front")
	t.eq(hits[0], 0, "the drawn impact strikes nothing: the front does")
	var mine := _mine(fx.id, "wizard")
	t.eq(mine.size(), 1, "the foe was reached once, the caster never")
	var pushes := c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == foe and bool(r.get("blast", false)))
	t.check(not pushes.is_empty() and (pushes[0].dir as Vector3).z > 0.5, "the foe is thrown away from the caster")
	t.check(c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == caster).is_empty(), "the caster is not pushed")
	c.queue_free()


## A rune's boom: the front from its glyph lifts the wizard standing on it, and a trap never severs.
func test_a_rune_boom_lifts_and_never_severs() -> void:
	var c := _court()
	await _steps(4)
	var f := _wiz(c, AT, AT + Vector3(0, 0, -10), "Stepper")
	await _steps(120)
	var r0 := c.knock.record.size()
	var parts0 := f.parts.filter(func(p: VoxelPart) -> bool: return is_instance_valid(p) and p.severed).size()
	var fr := SpellPhysics.blast({"school": "earth", "form": "rune", "cast": CAST0 + 40, "centre": Vector3(AT.x, 0.05, AT.z + 0.15), "size": 2, "charge": 1.6, "can_sever": false})
	t.check(not fr.is_empty() and not bool(fr.can_sever), "the boom never severs")
	await _steps(60)
	var pushes := c.knock.record.slice(r0).filter(func(r: Dictionary) -> bool: return r.f == f and bool(r.get("blast", false)))
	t.check(not pushes.is_empty(), "the boom threw him")
	if not pushes.is_empty():
		t.check((pushes[0].dir as Vector3).y > 0.3, "up, from the glyph beneath him (%s)" % pushes[0].dir)
	var parts1 := f.parts.filter(func(p: VoxelPart) -> bool: return is_instance_valid(p) and p.severed).size()
	t.eq(parts1, parts0, "no part came off")
	c.queue_free()
