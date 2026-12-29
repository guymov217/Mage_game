extends "res://tests/measure_kit.gd"
const SEAM := "ar_seam"


func test_caliper_silhouette() -> void:
	await distinct_walls([SEAM, "wring", "tailoring"])


func _cut(p: VoxelPart, rate: float) -> void:
	var normal := (p.global_basis.inverse() * Vector3.LEFT).normalized()
	var row: Variant = HitChips._entry(p, normal * p.half_ext, -normal)
	if t.check(row != null, "fixture reaches real skin"):
		p.bleed = rate
		p.open_wound(row[0], normal, false, 0.0, rate)


func test_fresh_and_neighbour() -> void:
	for wounded: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		var old: VoxelPart = f.by_name.head
		var mass := Knockback.body_mass(f)
		var c := await cast_pair(m, BOOK[SEAM], "bolt", f.torso.global_position)
		if t.check(is_instance_valid(c) and _story_receipt(c, SEAM, "bolt") and c.struck.is_empty(), "paid dart still in flight"):
			if wounded:
				_cut(old, 1.2)
			var cells := old.alive_count
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("opened")), "a real opening on impact"):
				var p: VoxelPart = notes.opened
				print("SEAM contact ",p.name," nearby ",old.name," distance ",p.global_position.distance_to(old.global_position)," gain ",c.lips.values()[0].gain)
				t.eq(c.lips.size(), 2 if wounded else 1, "only existing sites")
				t.check((notes.get("neighbour") == old and old.alive_count < cells) if wounded else old.alive_count == cells, "only an old edge can lose matter")
				t.check(is_equal_approx(mass, Knockback.body_mass(f)), "no mass scaling")
				var extra := 0.0
				for q: Dictionary in c.lips.values():
					var limb: VoxelPart = q.p
					var base := limb.bleed + limb.artery
					var flow := limb.bleed_step(0, 0, 0, 0, 0)
					t.check(flow > base and flow <= Tuning.f("blades.wound_bleed_cap") and q.cells > 0, "a bounded real drain and chips")
					extra += flow - base
				t.check(extra <= float(c.cfg.bleed_max) * c._step_size() + 0.00001, "one allowance")
				var art := []
				c.paint(art)
				t.check(art.size() > 70, "teeth and membrane")
				if wounded:
					t.check(notes.has("tug") and f.slow_timer > 0.0 and not RuneTrap.claim_control(f,0.1), "one bounded tug owns the shared immunity")
					_cut(old, 0.8)
					t.check(is_zero_approx(c.vein_flow(old, old.bleed, 0, 0)), "a new cut inherits nothing")
					await Kit.steps(self, 2)
					t.check(not old.has_meta(&"blood_finger") and f.slow_timer <= 0.0, "stale site released")
				c.retire()
				t.check(not p.has_meta(&"blood_finger") and c.lips.is_empty(), "retirement removes ownership")
		await Kit.close(self, m)


func test_plate() -> void:
	var m := await duel()
	await lane(m, 4.77, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica", "greaves"])
	var foot := foot_of(f)
	f.teleport(foot + Vector3.FORWARD * 3.83, true)
	var reports := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, res: Dictionary):
		if who == f and h.get_meta(&"pair","") == "blood+size":
			reports.append([res.get("armor",false),res.get("stopped",false)]))
	var c := await cast_pair(m, BOOK[SEAM], "rune", foot)
	if t.check(_story_receipt(c, SEAM, "rune"), "paid vs armour"):
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.eq(reports, [[true,true]], "metal stopped the edge")
		t.check(not notes.has("opened") and not notes.has("paid_off"), "plate takes the blow")
	await Kit.close(self,m)


func test_reverse_ally_only() -> void:
	for ally: bool in [false,true]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		if ally:
			f.set_meta(&"duel_side", 0)
			f.set_meta(&"duel_players", 4)
		var c := await small_cast(m, SEAM, f.torso.global_position)
		if t.check(_story_receipt(c, SEAM, "bolt") and c.reverse, "paid reversed Size"):
			var notes: Dictionary = c.told
			var hits: Dictionary = c.struck
			var before := _voxels(f)
			f.torso.artery = 0.35
			f.by_name.shinL.artery = 2.0
			await Kit.steps(self, HZ / 2)
			t.check(hits.is_empty() and before == _voxels(f) and not notes.has("paid_off"), "no damage")
			t.check(is_equal_approx(f.torso.artery, 0.35 - VoxelPart.ARTERY_CLOSE * 0.5), "lesser wound untouched")
			var after: float = f.by_name.shinL.artery
			t.check(after > 0.0 and (after < 2.0 - VoxelPart.ARTERY_CLOSE * 0.5 if ally else is_equal_approx(after,2.0 - VoxelPart.ARTERY_CLOSE * 0.5)) and notes.has("closed")==ally, "worst friendly wound partially closed")
		await Kit.close(self,m)


func test_held_jet_once() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _r: Dictionary):
		if who == f and h.get_meta(&"pair","") == "blood+size":
			hits.append(h))
	var c := await cast_pair(m, BOOK[SEAM], "beam", f.torso.global_position)
	if t.check(_story_receipt(c, SEAM, "beam") and c.held >= 0, "held controller"):
		var debt: float = m.casters[0].pool.blood_debt_total
		for i in 60:
			aim_at(m, f.torso.global_position)
			await get_tree().physics_frame
		t.check(c.held > 0.45 and not c.jet.is_empty() and m.casters[0].pool.blood_debt_total > debt, "live drain")
		t.check(hits.size() == 1 and c.lips.size() == 1 and c.left_for(f) >= 0, "one paid opening")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.steps(self,4)
		t.check(c.held < 0 and c.jet.is_empty(), "jet released")
		await Kit.steps(self,3 * HZ)
		t.check(not is_instance_valid(c) and f.parts.all(func(p): return not p.has_meta(&"blood_finger")), "natural expiry")
	await Kit.close(self,m)


func test_inward_size_nova_folds_a_live_seam() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var c := await rival_casts(m, BOOK[SEAM])
	if t.check(_story_receipt(c, SEAM, "bolt"), "paid attack"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("opened")), "an actual fresh edge"):
			var p: VoxelPart = notes.opened
			var ci := m.court.caster
			var st := StrokeSynth.new(12).draw({"symbols":["less_than"], "polarity":"reversed","ending":"nova",
				"size":0.23,"noise":0.0,"speed":1.2,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size})
			await draw(m.court,st,ci.wand_hand())
			if ci.charged():
				await tap(m.court,ci.wand_hand())
			await Kit.steps(self,3)
			var ev: CastEvent = m.casters[0].last_event
			t.check(ev != null and ev.spec.subject == "size" and ev.spec.form == "nova" and ev.spec.polarity == RecognitionResult.Polarity.REVERSED and ev.mana_after < ev.mana_before, "paid inverse Nova")
			t.check(notes.get("undone") == p and not p.has_meta(&"blood_finger"), "the victim closed the calipers")
	await Kit.close(self,m)


func test_no_payload_on_friend_or_refusal() -> void:
	for ally: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[SEAM], "bolt", f.torso.global_position)
		if t.check(_story_receipt(c, SEAM, "bolt") and not c.thrown.is_empty(), "paid before eligibility changed"):
			var dart: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			var hits: Dictionary = c.struck
			var cells := _voxels(f)
			if ally:
				f.set_meta(&"duel_side", 0)
				f.set_meta(&"duel_players", 4)
			else:
				f.untouchable = true
			await Kit.steps(self,HZ)
			t.check(not dart.in_flight() and hits.is_empty() and _voxels(f) == cells and not notes.has("paid_off") and not notes.has("tug"), "no opening or control after refusal")
		await Kit.close(self,m)


class InwardHook extends HookPen:
	func glyph_path(symbol: String, size_frac: float, noise: float, polarity: String, h: float) -> Dictionary:
		return super(symbol, size_frac, noise, "reversed" if symbol == "less_than" else polarity, h)


func test_reversed_mantle_tightens_just_one_step() -> void:
	var m := await lab_match(BOOK[SEAM], {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var f := m.wizard(0).f
	var p: VoxelPart = f.by_name.shinL
	p.artery = 3.0
	var ci := m.court.caster
	var pen := InwardHook.new(12)
	pen.body = m.inputs[0].cam.unproject_position(f.torso.global_position)
	var st := pen.draw({"symbols":BOOK[SEAM],"ending":"imbue","size":0.16,"noise":0.0,"speed":1.2,
		"comma_s":0.55,"events":true,"hz":HZ,"screen":get_viewport().get_visible_rect().size})
	await draw(m.court,st,ci.wand_hand())
	if ci.charged():
		await tap(m.court,ci.wand_hand())
	await Kit.steps(self,3)
	var c: Node = pairs_of(m).last
	if t.check(_story_receipt(c,SEAM,"imbue") and c.reverse and c.told.get("closed") == p,"the paid inward hook fits the worst cut"):
		var before := p.artery
		var bill: float = m.casters[0].pool.blood_debt_total
		await Kit.steps(self,HZ)
		t.check(p.artery < before - VoxelPart.ARTERY_CLOSE and p.artery >= before - VoxelPart.ARTERY_CLOSE - c.cfg.close_max, "gradual partial closure")
		t.check(is_equal_approx(bill,m.casters[0].pool.blood_debt_total) and c.struck.is_empty(), "no refund or attack")
	await Kit.close(self,m)


func test_boss_keeps_its_stride_and_puzzle() -> void:
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, SEAM, "bolt")
	var c := await cast_at(d, a, BOOK[SEAM])
	if t.check(a.boss and _story_receipt(c,SEAM,"bolt"), "guardian and paid dart") and _paid_sweep(w,d.caster,c,"guardian"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return _sweep_loss(w,a) and notes.has("section")), "director accepted one real section loss"):
			t.check(not notes.has("tug") and not a.has_meta(&"wrung_wound") and not notes.has("opened"), "no artificial flow or slow on the boss")
			var cubes := []
			c.paint(cubes)
			t.check(cubes.size() > 70, "calipers on live cells")
	await shut(d)
