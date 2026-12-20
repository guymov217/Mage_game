extends OrdanTest
## EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 7 and 10.1 "test_spell_seed", M1): the cosmetic scatter is seeded so both
## sides of a networked duel see the same. The same contact and seed (VfxSeed.of(cast, "contact", index)) give a bit-identical
## CPU plan: count, directions, speeds, sizes, lives. A guest that rebuilds the contact from the HIT event's numbers (class,
## surface, mass, velocity, struck point velocity, normal) gets the host's plan and outcome. No particle starts into the surface.

const CASES := [
	["stone", "robe", 4.4, Vector3(0.3, -0.5, -14.0), Vector3.ZERO, Vector3(0, 0, 1)],
	["plasma", "stone", 1.25, Vector3(6.0, 0.0, -17.0), Vector3.ZERO, Vector3(0.2, 0, 1)],
	["liquid", "skin", 2.9, Vector3(0.0, -2.0, -15.5), Vector3(0, 0, 1.5), Vector3(0, 0.3, 1)],
	["gust", "robe", 0.97, Vector3(0.0, 0.0, -18.7), Vector3.ZERO, Vector3(0, 0, 1)],
	["field", "robe", 0.97, Vector3(0.0, 0.0, -18.7), Vector3.ZERO, Vector3(0, 0, 1)],
	["force", "wood", 1.86, Vector3(9.0, 0.0, -14.0), Vector3.ZERO, Vector3(0, 0, 1)],
	["light", "ice", 0.97, Vector3(10.0, 0.0, -15.0), Vector3.ZERO, Vector3(0, 0, 1)],
]


func _resolve(c: Array) -> SpellContact.Result:
	return SpellContact.resolve(c[0], c[1], c[2], c[3], c[4], (c[5] as Vector3).normalized())


func _same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		var x: Dictionary = a[i]
		var y: Dictionary = b[i]
		if x.dir != y.dir or x.speed != y.speed or x.vel != y.vel or x.size != y.size or x.life != y.life or x.g != y.g:
			return false
	return true


func test_the_same_contact_and_seed_give_the_same_plan() -> void:
	var i := 0
	for c: Array in CASES:
		var seed_ := VfxSeed.of(424242, "contact", i)
		var a := SpellContact.spray_plan(_resolve(c), seed_)
		var b := SpellContact.spray_plan(_resolve(c), seed_)
		check(_same(a, b), "%s on %s: the plan is bit-identical for the same event and seed (%d)" % [c[0], c[1], a.size()])
		if a.size() >= 3:
			var other := SpellContact.spray_plan(_resolve(c), VfxSeed.of(424242, "contact", i + 100))
			check(not _same(a, other), "%s: another contact's seed gives another plan" % c[0])
		i += 1


func test_a_guest_rebuilds_the_hosts_plan_from_the_hit_numbers() -> void:
	var i := 0
	for c: Array in CASES:
		var host := _resolve(c)
		var seed_ := VfxSeed.of(31337, "contact", i)
		var host_plan := SpellContact.spray_plan(host, seed_)
		# (the HIT event carries the class, surface, mass, velocities and normal as floats; the guest resolves them again)
		var ev := {"cls": host.cls, "surface": host.surface, "m": host.m, "v": host.w + host.u, "u": host.u, "n": host.n}
		var round_trip: Dictionary = str_to_var(var_to_str(ev))
		var guest := SpellContact.resolve(round_trip.cls, round_trip.surface, round_trip.m, round_trip.v, round_trip.u, round_trip.n)
		eq(guest.kind, host.kind, "%s: the guest's outcome is the host's" % c[0])
		near(guest.J.distance_to(host.J), 0.0, 1e-5, "%s: the same J" % c[0])
		eq(guest.live, host.live, "%s: the same live remainder" % c[0])
		check(_same(SpellContact.spray_plan(guest, seed_), host_plan), "%s: the guest's plan is the host's" % c[0])
		i += 1


func test_no_particle_starts_into_the_surface() -> void:
	var i := 0
	for c: Array in CASES:
		var r := _resolve(c)
		for e: Dictionary in SpellContact.spray_plan(r, VfxSeed.of(7, "contact", i)):
			check((e.dir as Vector3).dot(r.n) > 0.0, "%s on %s: every direction leaves the surface" % [c[0], c[1]])
		i += 1
