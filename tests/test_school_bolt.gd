extends "res://tests/duel_a_kit.gd"
const SpellMix := preload("res://scripts/spells/spell_mix.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const LAB := {"mode": "bot", "party": true, "school_lab": true, "probe": true, "clear_lane": true,
	"round_s": 120.0, "final_test_at_s": 110.0, "school_symbols": ["omega", "Z"]}


func _spec(a: String, b := "", charged := false) -> SpellSpec:
	var r := RecognitionResult.new()
	for id in [a, b]:
		if id == "":
			continue
		var g := RecognitionResult.Glyph.new()
		g.symbol = Grammar.school(id).symbol
		g.school = id
		g.confidence = 0.86
		r.glyphs.append(g)
	r.ending = "bolt"
	r.size_class = 2 if charged else 1
	r.size_ratio = 0.45 if charged else 0.25
	r.speed_class = RecognitionResult.Speed.MEDIUM
	r.speed = 1.6
	r.charge_s = Tuning.f("casting.full_charge_s") if charged else 0.0
	r.duration_s = 0.6 + r.charge_s + (0.9 if b != "" else 0.0)
	r.quality = RecognitionResult.Quality.CLEAN
	r.accuracy = 0.86
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	return Grammar.compose(r, ctx)


func test_all_prices_and_shared_budgets() -> void:
	var cfg: Dictionary = Tuning.value("party.lab")
	var count := 0
	var native := 0
	var min_cost := INF
	var max_cost := 0.0
	var peak := 0.0
	for a: String in GlyphShapes.all_symbols():
		for b: String in GlyphShapes.all_symbols():
			var first := GlyphBank.school_of(a)
			var second := GlyphBank.school_of(b)
			var s := _spec(first, second)
			t.eq([s.subject, s.payload], [first, second], "ordered symbols")
			if not Trial.takes(s):
				t.check(not SpellMix.profile(s).is_empty(), "native profile " + a + b)
				native += 1
				continue
			count += 1
			for spec: SpellSpec in [s, _spec(first, second, true)]:
				var opts := Trial.recipe(spec, cfg)
				var cost := maxf(spec.mana_cost, spec.blood_debt)
				t.check(is_finite(cost) and cost > 0.0, "no free combinations " + a + b)
				t.check(opts.speed >= cfg.speed_min and opts.speed <= cfg.speed_max, "speed cap")
				t.check(opts.momentum > 0.0 and opts.momentum * spec.copies <= cfg.max_J, "shared momentum")
				var effects: Dictionary = opts.effects
				t.eq(effects.keys(), [first] if a == b else [first, second], "one reaction per stage")
				var total := 0.0
				for v in effects.values():
					total += float(v)
				t.check(total > 0.0 and total <= 1.00001, "one budget for both effects")
				min_cost = minf(min_cost, cost)
				max_cost = maxf(max_cost, cost)
				peak = maxf(peak, opts.momentum)
	t.eq([native, count], [49, 735], "seven native schools plus local lab")
	print("   lab prices incl debt ", min_cost, "..", max_cost, " peak momentum ", peak)


func test_each_school_has_a_sculpture_and_an_animated_impact_in_every_order() -> void:
	const Impact := preload("res://scripts/duel/school_impact.gd")
	const Missile := preload("res://scripts/duel/school_missile.gd")
	var fx := Impact.new()
	var ids := []
	for sym: String in GlyphShapes.all_symbols():
		var id := GlyphBank.school_of(sym)
		ids.append(id)
		t.check(Impact.PALETTE.has(id), "palette " + id)
		var sculpture := Missile._form(id).make()
		t.check(sculpture.count > 0, "3D silhouette " + id)
		sculpture.free()
	for a: String in ids:
		fx.primary = a
		fx.secondary = ""
		fx.render(0.42)
		t.check(fx.stroke_count > 70 and fx.pen.get_aabb().has_surface(), "unique signature beyond loose sparks " + a)
		for b: String in ids:
			fx.secondary = b
			fx.render(0.42)
			var span := fx.pen.get_aabb()
			t.check(fx.pen.get_surface_count() == 1 and span.is_finite() and span.size.length() < 5.2 \
				and fx.stroke_count > 140, "bounded single draw surface " + a + " " + b)
	fx.free()


func test_swept_contacts_for_every_experimental_school_in_both_roles() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "match entered")
	await Kit.steps(self, 40)
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var seen := []
	lab.reacted.connect(func(id, _point, weight): seen.append([id, weight]))
	# A fixed stone test surface keeps earlier hits from digging under the next.
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(4, 0.2, 4)
	shape.shape = slab
	block.add_child(shape)
	block.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(block)
	block.global_position = Vector3(6, 1.0, -1.5)
	await Kit.steps(self, 2)
	var count := 0
	for sym: String in GlyphShapes.all_symbols():
		var school := GlyphBank.school_of(sym)
		for second: String in [""] + GlyphShapes.all_symbols():
			var payload := GlyphBank.school_of(second) if second != "" else ""
			var pair := [school, payload]
			if Grammar.school(school).mvp and (payload == "" or Grammar.school(payload).mvp):
				continue
			count += 1
			var ev := CastEvent.new()
			ev.slot = 0
			ev.caster = m.wizard(0)
			ev.spec = _spec(pair[0], pair[1])
			ev.tip = Vector3(6, 1.51, -1.5)
			ev.aim_dir = Vector3(0, -1, -0.4).normalized()
			ev.lock_point = ev.tip + ev.aim_dir
			seen.clear()
			spells.execute(ev)
			var body := lab.last_body
			t.check(body != null and body.school == pair[0], "real physics class " + str(pair))
			await Kit.steps(self, 6)
			var stages := 1 if pair[1] == "" or pair[0] == pair[1] else 2
			t.eq(seen.size(), stages, "first contact " + str(pair))
			for i in mini(seen.size(), stages):
				if pair[i] != "chaos":
					t.eq(seen[i][0], pair[i], "ordered reaction")
	t.eq(count, 756, "all 21 single and 735 composite trial impacts")
	await Kit.close(self, m)


func test_ward_takes_the_entire_trial_and_no_grab_or_charge_escapes() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "trial fight")
	await Kit.steps(self, 48)
	var spells := m.court.get_node("DuelSpells") as DuelSpells
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var victim := m.wizard(1)
	var ward := DuelWard.of(victim)
	var input: CasterInput = m.inputs[1]
	input.press(1 - input.wand_hand())
	await Kit.steps(self, 3)
	t.check(ward.up, "defender raised the pane")
	var seen := []
	lab.reacted.connect(func(id, _point, _weight): seen.append(id))
	var ev := CastEvent.new()
	ev.slot = 0
	ev.caster = m.wizard(0)
	ev.spec = _spec("telekinesis", "lightning")
	ev.lock_point = victim.f.torso.global_position
	ev.tip = ev.lock_point + ward.facing() * 2.1
	ev.aim_dir = ev.tip.direction_to(ev.lock_point)
	spells.execute(ev)
	await Kit.steps(self, 50)
	t.check(not ward.strikes.is_empty() and lab.last_body.ward_hit, "real interception")
	t.check(seen.is_empty() and not m.court.knock.gripped(victim.f), "no secondary effect or throw")
	input.unpress(1 - input.wand_hand())
	await Kit.close(self, m)


func test_charge_distributes_once_and_illusion_cannot_refresh_itself() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "trial fight")
	await Kit.steps(self, 40)
	var f := m.wizard(1).f
	var caster := m.wizard(0).f
	var lab: Trial = m.court.get_node("PartyMagic").lab
	var pt := f.torso.global_position
	for limb: VoxelPart in f.parts:
		m.court.matter.wet_part(limb, 1.0)
	lab._reaction("lightning", caster, f, f.torso, pt, Vector3.FORWARD, 0.62, {})
	var total := 0.0
	for limb: VoxelPart in f.parts:
		total += float(m.court.matter.read(limb).charge)
	t.check(is_equal_approx(total, 0.62), "wet neighbours divide the charge")
	var state := {"slot": 0, "pos": caster.torso.global_position, "head": caster.torso.global_position,
		"arm": caster.torso.global_position, "orb": {"tip": pt}}
	lab._perception("shadow", caster, caster.torso.global_position, Vector3.RIGHT, 1.0)
	t.check(lab.mirrors.is_empty(), "no invisibility from shooting one's feet")
	lab._perception("illusion", caster, pt, Vector3.RIGHT, 0.5)
	var copy := lab.perceived(state)
	t.check(copy.pos != state.pos and copy.orb.is_empty() and not state.orb.is_empty(), "decoy hides the real tip")
	lab._perception("shadow", caster, pt, Vector3.RIGHT, 1.0)
	t.check(not lab.perceived(state).is_empty(), "a second trick cannot refresh the first")
	await Kit.steps(self, 95)
	t.eq(lab.perceived(state), state, "original target visible again")
	await Kit.close(self, m)


## A drawn pair flies as its own spell (Levitation, then Lightning: the Sprite). The Lab's mixed bolt still carries a single drawn
## school and what no pair took (the tests above throw every mix through it).
func test_drawing_pays_for_one_launch_and_moves_a_real_target() -> void:
	var lab: Node = Takeover.with(self, t)
	var ball: Dictionary = await lab.owned("sprite", "bolt", func(told: Dictionary) -> bool: return told.has("pressure"))
	t.check(not ball.is_empty() and ball.hits > 0 and ball.side > 0.01, "the paid ball touches and moves him")
	lab.queue_free()
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "duel started")
	var f := m.wizard(1).f
	f.teleport(Vector3(6, 0, -1.5), true)
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	await Kit.steps(self, 48)
	var trial: Trial = m.court.get_node("PartyMagic").lab
	var cs: Caster = m.casters[0]
	var seen := []
	var touches := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary):
		if info.get("fighter") == f and info.first and p.caster == m.wizard(0).f:
			touches.append(info.at))
	trial.reacted.connect(func(id, point, k): seen.append([id, k, point]))
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await draw(m.court, stroke("omega", "bolt", 0.25, 0.08, 54))
	if t.check(cs.charge != null, "prepared a single levitation glyph"):
		var before := cs.charge.ev.mana_before as float
		t.check(cs.fire({"point": f.torso.global_position}) and cs.pool.mana < before, "aimed, fired and paid")
		var y := f.torso.global_position.y
		var peak := y
		for i in 110:
			await Kit.steps(self, 1)
			peak = maxf(peak, f.torso.global_position.y)
		print("   lab target rise ",peak - y," reactions ",seen)
		t.check(seen.size() == 1 and seen[0][0] == "levitation", "one school, one reaction")
		t.check(peak > y + 0.04 and peak < y + 1.6, "finite lift")
		t.check(not touches.is_empty() and seen.size() == 1 and seen[0][2].distance_to(touches[0]) < 0.001, "the reaction is at the real skin contact")
	await Kit.close(self, m)


func test_protection_and_lab_boundaries() -> void:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "live local trial")
	await Kit.steps(self, 40)
	var f := m.wizard(1).f
	var lab: Trial = m.court.get_node("PartyMagic").lab
	f.untouchable = true
	t.check(not lab._move(f, Vector3.UP), "invulnerability")
	f.untouchable = false
	t.check(lab._move(f, Vector3.UP * 50), "first bounded lift")
	t.check(not lab._move(f, Vector3.UP * 50), "no immediate second impulse")
	await Kit.close(self, m)
	for o in [{"mode": "net", "dedicated": true}, {"mode": "bot", "ranked": true}, {"mode": "bot", "party": false}]:
		var opts := LAB.duplicate()
		opts.merge(o, true)
		m = Kit.start(self, opts)
		var magic := m.court.get_node_or_null("PartyMagic")
		t.check(not m.opts.school_lab and (magic == null or magic.lab == null), "no lab in " + str(o))
		await Kit.close(self, m)
