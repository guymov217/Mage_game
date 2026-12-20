extends Node
## EVERY SPELL IS PHYSICAL, cover (docs/tech/spell_physics.md 4.1, H3, H4 and 10.1 "test_spell_cover"): a stone screen between
## the caster and a wizard stops every class's Bolt. The wizard behind moves < 2 cm and takes no blow; the screen loses hp with
## ONE struck per cast per step (the cast's contacts summed); an energy Burst whose target rays are half covered pushes him
## with about half the share (H4).

var t

const AT := Vector3(6.0, 0.0, 4.5)
const SCREEN_Z := 2.5
const CAST0 := 600000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _screen(c: Courtyard, x := 6.0, w := 1.8) -> Breakable:
	return Breakable.make(c, "sp_wall_stone", "stone", Vector3(x, 0, SCREEN_Z), 0.0, Courtyard._box(Vector3(w, 2.4, 0.45)), Vector3(0, 1.2, 0), [], {}, false, 6.0)


func test_every_class_stops_at_the_screen() -> void:
	var c := _court()
	await _steps(4)
	var w := Wizard.spawn(c, AT, AT + Vector3(0, 0, -10), Color(0.4, 0.3, 0.2), 1, "ice", "Behind", "adept")
	await _steps(120)
	var f: Fighter = w.f
	var sp := SolidPieces.current
	var per_step := {}
	var n := 0
	var seen := {}
	for school: String in ["earth", "fire", "water", "air", "ice", "telekinesis", "lightning", "arcane", "metal", "light", "sound", "nature"]:
		var cls := SpellContact.class_of(school)
		if seen.has(cls):
			continue
		seen[cls] = true
		var scr := _screen(c)
		await _steps(2)
		var cast := CAST0 + n
		n += 1
		per_step.clear()
		var hp0 := scr.hp
		scr.hit.connect(func(_p: Breakable, _a: Vector3, _J: float, _d: Vector3) -> void:
			var fr := Engine.get_physics_frames()
			per_step[fr] = int(per_step.get(fr, 0)) + 1)
		sp.clear()
		var b0 := sp.blows.size()
		var torso0 := f.torso.global_position
		var aim := f.torso.global_position + Vector3(0, 0.2, 0)
		SpellPhysics.bolt({"school": school, "from": Vector3(aim.x, aim.y, -7.0), "to": aim, "size": 1, "cast": cast})
		await _steps(100)
		var moved := f.torso.global_position.distance_to(torso0)
		t.check(sp.blows.slice(b0).filter(func(b: Dictionary) -> bool: return int(b.cast) == cast).is_empty(), "%s (%s): no blow reached him behind the screen" % [school, cls])
		t.check(moved < 0.02, "%s: he moved %.3f m (< 2 cm)" % [school, moved])
		if cls != "phantom":
			t.check(scr.hp < hp0 or scr.broken, "%s: the screen took it (hp %.1f -> %.1f)" % [school, hp0, scr.hp])
		var most := 0
		for k: int in per_step.keys():
			most = maxi(most, int(per_step[k]))
		t.check(most <= 1, "%s: one struck per cast per step (%d)" % [school, most])
		scr.queue_free()
		await _steps(2)
	c.queue_free()


## H4: a Burst's push on a wizard is its unblocked share of target rays: half covered, about half.
func test_a_half_covered_blast_pushes_with_its_share() -> void:
	var c := _court()
	await _steps(4)
	var w := Wizard.spawn(c, AT, AT + Vector3(0, 0, -10), Color(0.4, 0.3, 0.2), 1, "ice", "Half", "adept")
	await _steps(120)
	var f: Fighter = w.f
	var centre := Vector3(AT.x, 1.2, AT.z - 3.0)
	var open := SpellPhysics.blast_share(centre, f)
	t.check(absf(float(open.share) - 1.0) < 1e-3, "in the open every ray reaches him (%.2f)" % open.share)
	# A screen covering his left half (as seen from the blast).
	var scr := _screen(c, AT.x - 0.45, 0.9)
	scr.global_position.z = AT.z - 1.5
	await _steps(3)
	var half := SpellPhysics.blast_share(centre, f)
	t.check(float(half.share) > 0.2 and float(half.share) < 0.8, "half covered, a part of the rays reach him (%.2f)" % half.share)
	t.check(not (half.blocked as Array).is_empty(), "the screen is named as what blocked")
	c.queue_free()
