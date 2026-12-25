extends Node
## Release-line precision, actual swept flight, and explicit cancellation.
const Order := preload("res://scripts/duel/mixed_order.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const START := Vector3(6, 2.25, 4.3)
const END := START + Vector3.FORWARD * 12.0
var t


class Pen extends StrokeSynth:
	var flick := Vector2.ZERO

	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _st: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + flick.normalized() * box.size.length() * 0.65, 10)
		return out


func test_exact_scope_and_complementary_shapes() -> void:
	var total := 0
	for sa: String in GlyphShapes.all_symbols():
		var a := GlyphBank.school_of(sa)
		for sb: String in GlyphShapes.all_symbols():
			var b := GlyphBank.school_of(sb)
			var axis := Order.signature(a, b)
			if axis.is_zero_approx():
				continue
			total += 1
			t.check(a != b and not (Grammar.school(a).mvp and Grammar.school(b).mvp), "lab mixed only")
			for u: float in [0.0, 0.18, 0.32, 0.5, 0.73, 0.89, 1.0]:
				var x := Order.offset(a, b, u)
				var y := Order.offset(b, a, u)
				t.check((x + y).length() < 0.00001 and x.length() <= Order.BOW + 0.00001, "reflected, bounded turns")
				if u == 0.5:
					t.check((x - y).length() * Order.SPAN_M > 0.5, "recognisable separation " + a + "/" + b)
	t.eq(total, 78, "only the tied 39 contact pairs in both orders")


func _flight(a: String, b: String, axis: Vector3, speed: float, distance := 12.0) -> Order.Flight:
	var p := SolidPieces.Piece.new()
	p.g = 0.0
	p.school = a
	p.form = "bolt"
	p.pos = START
	p.vel = axis * speed
	p.basis = SolidPieces.basis_fwd(p.vel)
	p.mass_kg = 0.75
	p.set_meta(&"school_trial", true)
	return Order.Flight.new(p, b, p.pos + axis * distance)


func test_every_turn_returns_to_aim_with_the_original_speed_and_momentum() -> void:
	var worst := 0.0
	var lag := 0.0
	var count := 0
	for a: String in Order.POLE:
		for b: String in Order.POLE:
			if Order.signature(a, b).is_zero_approx():
				continue
			for speed: float in [12.0, 19.125, 30.0]:
				for dir: Vector3 in [Vector3.FORWARD, Vector3(0.74, 0.23, 0.4).normalized(), Vector3.DOWN]:
					var f := _flight(a, b, dir, speed)
					var p := f.p
					var dt := 1.0 / 120.0
					var flying := true
					var peak := 0.0
					var safe := true
					var travel := 0.0
					# One real launch order creates the bolt after the driver tick.
					if speed == 19.125:
						p.pos += p.vel * dt
						p.age += dt
					for step in 132:
						if flying:
							flying = Order.advance(f, dt)
						p.pos += p.vel * dt
						p.age += dt
						var error := (p.pos - START).cross(dir).length()
						travel = (p.pos - START).dot(dir)
						peak = maxf(peak, error)
						safe = safe and p.vel.is_finite() and absf(p.mass_kg * p.vel.length() - speed * 0.75) < 0.0001
						if travel >= 12.0:
							worst = maxf(worst, error)
							lag = maxf(lag, p.age * speed - travel)
							break
					t.check(safe and not flying and p.vel == f.original and travel >= 12.0, "speed and full forward recovery " + a + "/" + b)
					t.check(peak > 0.22 and peak < 0.27, "flourish stays in its corridor")
					count += 1
	t.eq(count, 702, "78 orders, three speeds, three elevations")
	t.check(worst < 0.02 and lag < 0.1, "less than two centimetres off-centre at twelve metres")
	print("   mixed orders ", count, " flights, worst centre error ", worst, " m, arc travel cost ", lag, " m")


func test_no_interference_after_portals_ward_deflection_or_contact() -> void:
	for reason in ["portal", "ward", "contact", "bend", "shift", "clash", "pause"]:
		var f := _flight("space", "lightning", Vector3.FORWARD, 17.5)
		var p := f.p
		var dt := 1.0 / 120.0
		for i in 11:
			t.check(Order.advance(f, dt), "still bending")
			p.pos += p.vel * dt
			p.age += dt
		match reason:
			"portal": p.set_meta(&"space_crossed", true)
			"ward": p.ward_hit = true
			"contact": p.contacts = 1
			"bend": p.vel = p.vel.rotated(Vector3.UP, 0.4)
			"shift": p.pos += Vector3.UP * 0.2
			"clash": p.vel *= 0.81
			"pause": p.state = SolidPieces.WAIT_WARD
		var before := [p.pos, p.vel, p.basis]
		t.check(not Order.advance(f, dt), "permanent release on " + reason)
		t.eq([p.pos, p.vel, p.basis], before, "external response untouched")
	var near := _flight("levitation", "gravity", Vector3.FORWARD, 22.0, 3.7)
	t.check(not Order.advance(near, 1.0 / 120.0) and near.p.vel == near.original, "near field always straight")


func _shoot(m: DuelMatch, reverse: bool) -> SolidPieces.Piece:
	var lab = m.court.get_node("PartyMagic").lab
	var cs: Caster = m.casters[0]
	var symbols := ["anchor", "omega"] if reverse else ["omega", "anchor"]
	var pen := Pen.new(12)
	pen.flick = Picker.flick(symbols[-1])
	var stroke := pen.draw({"symbols":symbols, "ending":"bolt", "noise":0.0,
		"size":0.23, "speed":1.2, "comma_s":0.55, "events":true})
	var read := cs.recognizer.recognize(stroke, cs.read_opts())
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	var ev := CastEvent.new()
	ev.caster = m.wizard(0)
	ev.slot = 0
	ev.spec = Grammar.compose(read, ctx)
	t.eq([ev.spec.subject, ev.spec.payload, ev.spec.form], [GlyphBank.school_of(symbols[0]), GlyphBank.school_of(symbols[1]), "bolt"], "actual drawn pair")
	ev.tip = START
	ev.lock_point = END
	ev.aim_dir = START.direction_to(END)
	var last: SolidPieces.Piece = lab.last_body
	(m.court.get_node("DuelSpells") as DuelSpells).execute(ev)
	t.check(lab.last_body != null and lab.last_body != last, "new physical projectile")
	return lab.last_body


func test_live_lab_release_twelve_metre_aim_and_intervening_cover() -> void:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["omega", "anchor"]})
	t.check(await Kit.fight(self, m), "lab open")
	m.wizard(0).f.teleport(Vector3(8.3, 0.0, 4.3), true)
	m.wizard(1).f.teleport(Vector3(8.3, 0.0, -7.5), true)
	await Kit.steps(self, 40)
	for reverse: bool in [false, true]:
		var p := _shoot(m, reverse)
		if p == null:
			break
		var peak := 0.0
		for i in 132:
			await Kit.steps(self, 1)
			peak = maxf(peak, (p.pos.y - START.y) * (-1.0 if reverse else 1.0))
			if p.pos.z <= END.z or not p.in_flight():
				break
		var miss := Vector2(p.pos.x - END.x, p.pos.y - END.y).length()
		print("   live reverse ", reverse, " peak ", peak, " centre error ", miss, " m, end ", p.pos)
		t.check(peak > 0.22 and peak < 0.27 and miss < 0.02 and p.pos.z <= END.z, "body actually returns to aim")
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 0.18)
	collider.shape = box
	wall.add_child(collider)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = START + Vector3.FORWARD * 3.0
	await Kit.steps(self, 3)
	var blocked := _shoot(m, false)
	if blocked != null:
		var drift := 0.0
		for i in 42:
			await Kit.steps(self, 1)
			if blocked.contacts > 0 or not blocked.in_flight():
				break
			drift = maxf(drift, absf(blocked.pos.y - START.y))
		t.check(drift < 0.001 and blocked.contacts > 0 and blocked.pos.z >= wall.global_position.z, "occupied lane retains straight contact")
	await Kit.close(self, m)
