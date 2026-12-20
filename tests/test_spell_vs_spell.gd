extends Node
## EVERY SPELL IS PHYSICAL, spells that meet in the air (docs/tech/spell_physics.md 5 and 10.1 "test_spell_vs_spell"): two
## live bodies of different casts that meet collide by their momentum. A named reaction (data/interactions.json) makes ONE
## product at the meeting point with the merged momentum (Steam makes a cloud, no body); otherwise the two-body clash: equals
## head-on both break, the heavier one goes on with the law's speed and the lighter breaks; same-cast bodies never meet.

var t

const CAST0 := 400000
const Y := 1.6


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


## Two bolts fired at each other along the lane at x = 6 (from z -7 and z +7), meeting near z 0.
func _duel(a: String, b: String, cast: int, size_a := 1, size_b := 1, same := false) -> Array:
	var pa := SpellPhysics.bolt({"school": a, "from": Vector3(6.0, Y, -7.0), "to": Vector3(6.0, Y, 7.0), "size": size_a, "cast": cast})
	var pb := SpellPhysics.bolt({"school": b, "from": Vector3(6.0, Y, 7.0), "to": Vector3(6.0, Y, -7.0), "size": size_b, "cast": cast if same else cast + 1})
	return [pa, pb]


func _clash_of(cast: int) -> Dictionary:
	for r: Dictionary in SpellPhysics.current.clashes:
		if int(r.cast_a) == cast or int(r.cast_b) == cast:
			return r
	return {}


func test_equals_head_on_both_break() -> void:
	var c := _court()
	await _steps(4)
	var sp := SolidPieces.current
	for school: String in ["arcane", "earth", "lightning"]:
		sp.clear()
		var cast := CAST0 + 10 * (["arcane", "earth", "lightning"].find(school))
		var ps := _duel(school, school, cast)
		await _steps(80)
		var r := _clash_of(cast)
		t.check(not r.is_empty(), "%s vs %s: they met in the air" % [school, school])
		if r.is_empty():
			continue
		t.check(absf((r.at as Vector3).z) < 0.8, "%s: at the middle (%s)" % [school, r.at])
		t.check(bool(r.broke_a) and bool(r.broke_b), "%s: equals head-on, both break" % school)
		t.check((ps[0] as SolidPieces.Piece).state == SolidPieces.GONE and (ps[1] as SolidPieces.Piece).state == SolidPieces.GONE, "%s: neither goes on" % school)
	c.queue_free()


func test_the_heavier_wins_with_the_laws_speed() -> void:
	var c := _court()
	await _steps(4)
	var sp := SolidPieces.current
	sp.clear()
	var cast := CAST0 + 100
	var ps := _duel("earth", "lightning", cast, 2, 0)
	var a: SolidPieces.Piece = ps[0]
	var b: SolidPieces.Piece = ps[1]
	var law := SpellContact.clash(a.cls, a.mass_kg, a.vel, b.cls, b.mass_kg, b.vel, Vector3(0, 0, 1), SpellContact.counter_k("earth", "lightning"), SpellContact.counter_k("lightning", "earth"))
	await _steps(80)
	var r := _clash_of(cast)
	t.check(not r.is_empty(), "a large stone and a small spark met")
	if not r.is_empty():
		t.check(bool(r.broke_b) and not bool(r.broke_a), "the heavier stone goes on, the spark breaks (%s %s)" % [r.broke_a, r.broke_b])
		var want := (law.v1 as Vector3).length()
		t.check(absf((r.va as Vector3).length() - want) <= 0.1 * want + 0.1, "the survivor's speed is the law's (%.2f vs %.2f)" % [(r.va as Vector3).length(), want])
		t.check((r.va as Vector3).length() < a.p0 / a.mass_kg, "and it lost speed to the clash")
	c.queue_free()


func test_named_reactions_make_their_product_with_the_merged_momentum() -> void:
	var c := _court()
	await _steps(4)
	var sp := SolidPieces.current
	var k := 0
	for pair: Array in [["fire", "water"], ["water", "ice"], ["earth", "water"], ["fire", "air"]]:
		var name_ := SpellContact.reaction(pair[0], pair[1])
		if name_ == "":
			continue
		k += 1
		sp.clear()
		var cast := CAST0 + 200 + 10 * k
		var ps := _duel(pair[0], pair[1], cast)
		var a: SolidPieces.Piece = ps[0]
		var b: SolidPieces.Piece = ps[1]
		var merged := (a.vel * a.mass_kg + b.vel * b.mass_kg) / (a.mass_kg + b.mass_kg)
		await _steps(80)
		var r := _clash_of(cast)
		t.check(not r.is_empty() and String(r.kind) == "reaction", "%s + %s: a named reaction (%s)" % [pair[0], pair[1], r.get("product", "")])
		if r.is_empty():
			continue
		t.check(String(r.product) == name_, "%s + %s is %s" % [pair[0], pair[1], name_])
		t.check(absf((r.at as Vector3).z) < 1.2, "%s at the meeting point (%s)" % [name_, r.at])
		t.check(((r.v as Vector3) - merged).length() < 0.05, "%s carries the merged momentum (%s vs %s)" % [name_, r.v, merged])
	t.check(k >= 2, "the named reactions exist in interactions.json (%d)" % k)
	c.queue_free()


func test_same_cast_never_meets() -> void:
	var c := _court()
	await _steps(4)
	SolidPieces.current.clear()
	var cast := CAST0 + 900
	_duel("arcane", "arcane", cast, 1, 1, true)
	await _steps(80)
	t.check(_clash_of(cast).is_empty(), "two bodies of one cast never clash")
	c.queue_free()
