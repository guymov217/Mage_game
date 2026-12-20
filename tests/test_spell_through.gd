extends Node
## EVERY SPELL IS PHYSICAL (Guy's order, 20 Dec; docs/tech/spell_physics.md 10.1 "test_spell_through"): a medium Bolt of EVERY
## school (energy and matter, with built visuals or with the physics layer's placeholder matter) fired at a real wizard 12 m
## away in the courtyard. Each meets HIM (a body contact, the law's numbers), never passes through him: no live spell body is
## ever inside his hull or past his far side within his silhouette; each pushes him through Knockback (illusion excepted: it
## pushes nothing, DESIGN 498, and still stops at him) and its blow lands through the one hit path; the scatter's plan leaves
## along the mirror of its travel over his smooth surface, never into him. A spell that grazes him goes on along the mirror
## with most of its speed and gives him a fraction of the head-on push; the VFX path (SpellFx) strikes where its body meets him.

var t

const LANE_X := 6.0
const FROM_Z := -7.5
const AT := Vector3(LANE_X, 0.0, 4.5)
const CAST0 := 200000


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _wiz(c: Courtyard, at := AT) -> Fighter:
	var w := Wizard.spawn(c, at, at + Vector3(0, 0, -10), Color(0.4, 0.2, 0.2), 1, "ice", "Victim", "adept")
	await _steps(120)
	return w.f


## A fresh wizard on the lane: the last one is freed with the hat a hit knocked off him (it flies as its own body in the scene,
## and a later shot would rightly strike it first).
func _fresh(c: Courtyard, old: Fighter) -> Fighter:
	if old != null and is_instance_valid(old):
		if Combat.current != null:
			Combat.current.fighters.erase(old)
		old.get_parent().queue_free()
	var root := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for h: Node in root.find_children("FlyingHat*", "RigidBody3D", true, false):
		h.queue_free()
	await _steps(4)
	return await _wiz(c)


static func schools() -> Array:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var out := []
	for s: Dictionary in raw.schools:
		out.append(String(s.id))
	return out


## Is `p` inside any of `f`'s parts (their boxes)?
static func inside(f: Fighter, p: Vector3) -> bool:
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			continue
		var l := q.global_transform.affine_inverse() * p
		var h := q.half_ext * 0.92
		if absf(l.x) < h.x and absf(l.y) < h.y and absf(l.z) < h.z:
			return true
	return false


func test_every_school_strikes_him_and_never_passes_through() -> void:
	var c := _court()
	await _steps(4)
	var f: Fighter = null
	var sp := SolidPieces.current
	var phys := SpellPhysics.current
	var missed := []
	var through := []
	var beyond := []
	var unpushed := []
	var into := []
	var n := 0
	for school: String in schools():
		var cast := CAST0 + n
		n += 1
		phys.clear()
		sp.clear()   # (a live remainder of the last shot flying back would meet this one in the air: spells clash)
		f = await _fresh(c, f)   # (a fresh wizard each: the last one is staggered, his hat flying)
		var rec0 := c.knock.record.size()
		var from := Vector3(LANE_X, 1.3, FROM_Z)
		var target := f.torso.global_position
		var p := SpellPhysics.bolt({"school": school, "from": from, "to": target, "size": 1, "cast": cast})
		t.check(p != null, "%s: a live body (%s)" % [school, p])
		if p == null:
			continue
		var far_z := f.torso.global_position.z + 0.35
		for s in 180:
			await _steps(1)
			for q: SolidPieces.Piece in sp.of_cast(cast):
				if q.state == SolidPieces.FLY and q.contacts == 0 and inside(f, q.pos):
					through.append(school)
				if q.state == SolidPieces.FLY and q.pos.z > far_z and absf(q.pos.x - LANE_X) < 0.25 and q.pos.y > 0.3 and q.pos.y < 1.8:
					beyond.append(school)
		var mine := phys.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast)
		var on_him := mine.filter(func(r: Dictionary) -> bool: return bool(r.body))
		if on_him.is_empty():
			missed.append("%s(%s)" % [school, mine.map(func(r: Dictionary) -> String: return String(r.surface))])
		else:
			var r: Dictionary = on_him[0]
			# (the scatter plan never starts into his surface)
			if int(r.plan_n) > 0 and (r.plan_axis as Vector3).dot(r.n as Vector3) < -0.05:
				into.append(school)
		var pushes := c.knock.record.slice(rec0)
		if school != "illusion" and pushes.is_empty():
			unpushed.append(school)
		if school == "illusion":
			t.check(pushes.is_empty(), "illusion pushes nothing (DESIGN 498) (%d pushes)" % pushes.size())
		await _steps(30)   # (HitQueue drains)
	t.check(missed.is_empty(), "every school's Bolt met HIM (%s)" % [missed])
	t.check(through.is_empty(), "no live spell body was ever inside his hull without meeting him (%s)" % [through])
	t.check(beyond.is_empty(), "none went on past his far side within his silhouette (%s)" % [beyond])
	t.check(unpushed.is_empty(), "every school but illusion pushed him (%s)" % [unpushed])
	t.check(into.is_empty(), "no scatter plan started into his surface (%s)" % [into])
	c.queue_free()


## Head-on the law gives him the whole momentum (1.00-1.08 of p for most classes; air and sound 0.70: their streams and
## ripple take the rest); the blow that lands is the law's J, along its way.
func test_head_on_blow_is_the_laws() -> void:
	var c := _court()
	await _steps(4)
	var sp := SolidPieces.current
	var n := 0
	var heads := 0
	var f: Fighter = null
	for school: String in ["fire", "earth", "air", "lightning", "arcane", "sound", "water"]:
		var cast := CAST0 + 100 + n
		n += 1
		sp.clear()   # (the last shot's live remainder, an arcane bead flying back, would meet this one in the air: spells clash)
		f = await _fresh(c, f)   # (a fresh wizard each, on the clear lane: the last one is staggered, his hat flying)
		var b0 := sp.blows.size()
		# (at the head's centre: he leans into his stance, the head is the first thing on the lane and its normal is a sphere's)
		var aim := f.head.global_position
		var p := SpellPhysics.bolt({"school": school, "from": Vector3(aim.x, aim.y, FROM_Z), "to": aim, "size": 1, "cast": cast})
		var p0 := p.mass_kg * p.vel.length()
		await _steps(120)
		var mine := sp.blows.slice(b0).filter(func(b: Dictionary) -> bool: return int(b.cast) == cast)
		t.check(not mine.is_empty(), "%s: a blow landed" % school)
		if mine.is_empty():
			continue
		var J := float(mine[0].J)
		var share := J / p0
		var con := SpellPhysics.current.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast and bool(r.body))
		var alpha := float(con[0].alpha) if not con.is_empty() else 90.0
		var law_J := float(con[0].J) if not con.is_empty() else -1.0
		t.check(absf(J - law_J) <= 0.02 * maxf(law_J, 1.0), "%s: the blow that landed is the law's J (%.2f vs %.2f)" % [school, J, law_J])
		if alpha < 30.0:
			var lo := 0.6 if school in ["air", "sound"] else 0.9
			t.check(share > lo and share < 1.6, "%s: head-on (%.0f deg) it is the law's share of p (%.2f of %.1f N s)" % [school, alpha, share, p0])
			var way: Vector3 = mine[0].way
			t.check(way.z > 0.5, "%s: it pushes him along its travel (way %s)" % [school, way])
		heads += 1 if alpha < 30.0 else 0
	t.check(heads >= 4, "most met him head-on (%d)" % heads)
	c.queue_free()


## A graze: aimed to skim his side, it goes on along the mirror with most of its speed and gives a fraction of the head-on push.
func test_a_graze_goes_on_along_the_mirror() -> void:
	var c := _court()
	await _steps(4)
	var f := await _wiz(c)
	var phys := SpellPhysics.current
	var tor := f.torso.global_position
	var half := f.torso.half_ext
	var got := 0
	for school: String in ["fire", "arcane", "light", "air"]:
		var cast := CAST0 + 300 + got
		phys.clear()
		# (aimed at his side so it meets the trunk's curved flank obliquely)
		var side := tor + Vector3(minf(half.x, half.z) * 1.0 + 0.04, 0.0, 0.0)
		var from := side + Vector3(-0.5, 0.0, -11.5)
		SpellPhysics.bolt({"school": school, "from": from, "to": side + (side - from).normalized() * 2.0, "size": 1, "cast": cast})
		await _steps(150)
		var mine := phys.contacts.filter(func(r: Dictionary) -> bool: return int(r.cast) == cast and bool(r.body))
		if mine.is_empty():
			continue
		got += 1
		var r: Dictionary = mine[0]
		if float(r.alpha) > 60.0 and school != "light":
			t.check(float(r.J) <= 0.55 * float(r.p_in), "%s: a graze (%.0f deg) gives at most half the push (%.2f)" % [school, float(r.alpha), float(r.J) / float(r.p_in)])
			t.check((r.v_out as Vector3).length() > 0.4 * (r.w as Vector3).length(), "%s: and flies on with most of its speed (%.1f of %.1f m/s)" % [school, (r.v_out as Vector3).length(), (r.w as Vector3).length()])
			t.check((r.v_out as Vector3).dot(r.n as Vector3) >= -0.01, "%s: out of his surface, never into it" % school)
		await _steps(40)
	t.check(got >= 2, "the grazing shots met his flank (%d)" % got)
	c.queue_free()


## The VFX path: an energy Bolt played through the director strikes where its body meets him, not at a point fixed at the cast.
func test_vfx_bolts_strike_where_they_meet_him() -> void:
	var c := _court()
	await _steps(4)
	var f := await _wiz(c)
	var d := VfxDirector.attach(c, true)
	d.feel.drive_time_scale = false
	d.floor_y = 0.0
	for school: String in ["fire", "air", "telekinesis"]:
		var rec0 := c.knock.record.size()
		# (aimed 3 m past him: the old fixed impact would have played in the air behind him)
		var fx := d.play({"school": school, "form": "bolt", "size": 1, "charge": 1.0, "from": Vector3(LANE_X, 1.25, FROM_Z), "to": f.torso.global_position + Vector3(0, 0, 3.0),
			"surface": "body", "hold_frames": 2})
		for s in 240:
			await _steps(1)
		t.check(fx.piece != null, "%s: its missile is a live body" % school)
		t.check(not fx.solid_hit.is_empty() and bool(fx.solid_hit.get("body", false)), "%s: it struck him (%s)" % [school, fx.solid_hit.get("kind", "none")])
		if not fx.solid_hit.is_empty():
			t.check(absf((fx.solid_hit.at as Vector3).z - f.torso.global_position.z) < 0.8, "%s: where he stands (z %.2f)" % [school, (fx.solid_hit.at as Vector3).z])
		t.check(c.knock.record.size() > rec0, "%s: and it pushed him" % school)
		d.clear()
		await _steps(60)
	c.queue_free()
