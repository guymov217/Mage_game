extends "res://tests/bronze_kit.gd"
const ID := "bronze_rill"
const ORDER := "alchemy+fire"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await bronze_bot(false)
	await friendly_flue(ID, ORDER)


func test_one_plate_or_water_hardening_and_weight_cleanup() -> void:
	await bronze_plate(ID, true, "")
	await bronze_plate(ID, true, "water")
	await bronze_plate(ID, true, "retire")


func test_the_gold_arc_is_swept_and_a_reversed_bead_can_turn_it() -> void:
	var m := await duel()
	await lane(m, 8.42, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "single bead"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var speed := p.vel.length()
		var v := p.vel
		t.check(p.g > 0.0 and p.vel.y > c.ev.aim_dir.y * speed and p.school == "alchemy", "real shallow gold arc")
		pairs_of(m).touch("alchemy", "bolt", p.pos)
		t.check(v.is_equal_approx(p.vel), "a normal single contact cannot reverse the bead")
		pairs_of(m).alchemy_contact(p.pos)
		var turned := p.vel
		pairs_of(m).alchemy_contact(p.pos)
		t.check(notes.get("deflected") == p.id and v.angle_to(turned) > 0.71 and is_equal_approx(speed, p.vel.length()) and turned.is_equal_approx(p.vel), "same bead, one reversal")
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure"), "no phantom contact on the old line")
	await Kit.close(self, m)


func test_a_paid_single_mirrored_s_marks_only_its_real_projectile() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.0, 5.0)
	var pen := preload("res://tests/test_alchemy_floor.gd").Pen.new(12)
	var cs: Caster = m.casters[0]
	var pick := m.court.get_node("SchoolPicker") as Picker
	pick._choices = ["S"]
	pick._apply()
	var lab: Node = m.court.get_node("PartyMagic").lab
	for polarity: String in ["normal", "mirrored"]:
		cs.pool.mana = Tuning.f("mana.max")
		cs.pool.focus = Tuning.f("focus.max")
		var want := RecognitionResult.Polarity.MIRRORED if polarity == "mirrored" else RecognitionResult.Polarity.NORMAL
		var tried := false
		for attempt in 24:
			var st := pen.draw({"symbols":["S"], "ending":"bolt", "noise":0.0, "size":0.23, "speed":1.2, "polarity":polarity, "events":true})
			var r := cs.recognizer.recognize(st, cs.read_opts())
			if r.ending != "bolt" or r.quality != RecognitionResult.Quality.CLEAN or r.glyphs.size() != 1 or r.subject().symbol != "S" or r.subject().polarity != want:
				continue
			await draw(m.court, st)
			if t.check(cs.charge != null and cs.fire({"point":Vector3(0.0,0.0,5.0)}), "paid " + polarity + " alchemy"):
				var ev := cs.last_event
				var p: SolidPieces.Piece = lab.last_body
				t.check(ev.mana_after < ev.mana_before and ev.stroke != null and ev.spec.subject == "alchemy", "event is an actual purchased S")
				t.check(is_instance_valid(p) and p.get_meta(&"peel_bead", false) == (polarity == "mirrored"), "route the correct physical contact only")
				tried = true
			break
		t.check(tried, "real input " + polarity)
		await Kit.steps(self, HZ)
	await Kit.close(self, m)


func _bearing(m: DuelMatch, at: Vector3, height: float, family: String) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.69, height, 0.71)
	var b := Breakable.make(m.court, "ac_low_wall", "iron", at, 0.0, box, UP * height * 0.5, [], {}, false)
	b.masonry = true
	b.family = family
	b.local_box = AABB(Vector3(-0.345,0,-0.355), box.size)
	b.litres_total = box.size.x * box.size.y * box.size.z * 1000.0
	return b


func test_bead_loosens_a_real_bracket_and_the_graph_drops_only_its_load() -> void:
	var m := await duel()
	await lane(m, 7.1, 5.0)
	var at := Vector3(0.0, 0.0, 5.0)
	var s := m.court.structure
	var support := _bearing(m, at, 2.12, "bracket")
	var load_ := _bearing(m, at + UP * 2.12, 0.58, "lintel")
	var separate := _bearing(m, at - Vector3.BACK * 2.24, 1.87, "bracket")
	var id := s.register(support, PackedInt32Array(), 0, -1, true)
	var roof := s.register(load_, PackedInt32Array([id]), 1)
	var keep := s.register(separate, PackedInt32Array(), 0, -1, true)
	s.finalize()
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", at + UP * 1.27)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("support")), "the hit landed on a real support"):
			t.check(notes.support == id and s.state[id] == Structure.GONE and s.state[roof] >= Structure.CREAK, "ordinary graph registered a lost support")
			t.check(await until(HZ * 2, func(): return s.state[roof] >= Structure.FALLING), "the unsupported piece really falls")
			t.check(s.state[keep] == Structure.SLEEP and not separate.broken, "adjacent independent bracket intact")
	await Kit.close(self, m)


func test_a_bare_robe_has_no_fake_plate_and_receives_a_descending_seam() -> void:
	var m := await duel()
	await lane(m, 5.81, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("weighted")), "a real contact band") and t.check(c.hot.size() == 1, "one wound"):
			var q: Dictionary = c.hot[0]
			var before: Vector3 = q.at
			await Kit.steps(self, roundi(HZ * 0.82))
			t.check(not notes.has("melted") and notes.has("seam") and q.steps >= 2, "heat flowed to real lower parts")
			t.check(q.at.y < before.y and q.steps <= 3, "descending, bounded stream")
			await Kit.steps(self, HZ)
			t.check(notes.has("slug") and is_instance_valid(notes.slug) and notes.slug.is_in_group(&"ammo") and notes.slug.get_meta(&"kind") == "bronze", "spent metal is ordinary loose ammunition")
	await Kit.close(self, m)
