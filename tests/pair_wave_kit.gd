extends "res://tests/pair_beast_kit.gd"
## ONE HARNESS FOR EVERY BATCH of docs/tech/pairs_plan.md. A batch's suite extends this, names its pairs, calls the three sweeps below and
## then tests only what each pair does of its own. ONLY=<id> runs the sweeps for one pair, by hand.
const COAT_ANSWERS := ["burst_coat", "blew", "shed"]          # (what an Imbue notes when it answers a blow)
const COMES_NEAR := ["mud_pool"]                              # (their Raise works on whoever comes close to it)
var ONLY := OS.get_environment("ONLY")


func plain(o := {}) -> DuelMatch:
	var opts := {"book": []}
	opts.merge(o, true)
	return await duel(opts)


func _pair_match(id: String) -> DuelMatch:
	var base := GlyphBank.mvp_symbols()
	if BOOK[id].all(func(sym): return sym in base):
		return await plain()
	return await duel()


## The rival's plain stone at `at`, through the same flight and contact as a drawn Bolt.
func stone_at(m: DuelMatch, at: Vector3, school := "earth") -> SolidPieces.Piece:
	var from := m.wizard(1).f.torso.global_position + (at - m.wizard(1).f.torso.global_position).slide(UP).normalized() * 0.7
	return SpellPhysics.bolt({"cast": 991, "school": school, "from": from, "to": at, "size": "medium", "charge": 1.0,
		"caster": m.wizard(1).f, "draw": false, "speed": 14.0, "J": 24.0})


func foot_of(f: Fighter) -> Vector3:
	return Vector3(f.torso.global_position.x, 0.0, f.torso.global_position.z)


# Direct cloth events (e.g. a growing scorch) can open a real hole
# between impacts. Count changed cells independently of the event log.
func _open_cells(f: Fighter) -> int:
	var total := 0
	for surf: ClothSurface in ClothLayer.surfaces_of(f):
		total += surf.gone_count()
	return total


## Every form of `ids` on a man: it moves him, takes matter, and leaves him alive.
func forms_on_a_man(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		for form: String in Pairs.forms_of(BOOK[id]):
			await _form(id, form)


func _form(id: String, form: String) -> void:
	var story: bool = form in ["raise", "imbue"]
	var m: DuelMatch = await lab_match(BOOK[id]) if story else await _pair_match(id)
	# Feet settle outwards by about 0.6 m per fighter after the spawn warp.
	# Keep short-range spells near the intended 2.6 m at the actual release.
	var close_gap := 1.5 if id in ["fire_grasp", "undertow", "ricochet_volley", "whiplash", "rivet", "hook",
		"flint", "shear", "cinder", "jetcut", "glass_cut", "thaw_splash", "thaw_runoff",
		"pulse", "grove", "hoarfrost", "burning_glass", "nightglass", "icicle", "leech",
		"redwater", "drizzle", "clot", "sunmote", "blind_spot", "ossuary", "open_grave",
		"fire_shock", "shock_fire", "ground_stake", "fulgurite", "charged", "tempest",
		"scatter", "insulator", "shiver", "sting", "sling", "arc_gap", "fernmark",
		"sky_lantern", "lantern", "floating_screen", "water_globe", "raft", "deadweight",
		"tumble", "clean_air", "frost_weld", "ice_step", "ceiling_press", "catcher",
		"pendulum", "spinning_top", "iron_slip", "drip_trail", "dent", "ore", "weld",
		"cold_short", "shackle", "iron_leash", "hammer_throw", "iron_edge", "disc_saw"] else 2.6
	await lane(m, close_gap if form in ["burst", "nova"] else 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	var whole := _voxels(f)
	var open_before := _open_cells(f)
	var spot := foot if form in ["rune", "raise"] else (foot - Vector3(1.0, 0, 0) if form == "wall" else f.torso.global_position)
	if form == "rune":
		# The water rune alone can reach beyond 2.4 m. Start in the opposite lane.
		f.teleport(foot + Vector3(0, 0, -4.4), true)
	if form == "raise":
		spot = foot - Vector3(1.6, 0, 0.8)
	var c := await cast_pair(m, BOOK[id], form, spot, 0.16 if form == "imbue" else 0.23)
	if t.check(c != null and c.spec.form == form, "%s %s is a live cast" % [id, form]):
		var told: Dictionary = c.told
		var J: float = c.budget
		if form == "rune":
			if not c.trap.is_empty():
				t.check(c.flat_gap(f,c.trap.at)>c.trap.r,"%s: the target starts outside the rune" % id)
			await Kit.steps(self, HZ)
			if not t.check(is_instance_valid(c), "%s: the rune must survive arming without a target. Events %s"%[id,told.keys()]):
				await Kit.close(self,m)
				return
			t.check(c.struck.is_empty(), "%s: the trap waits" % id)
			f.teleport(foot, true)
		if form == "imbue":
			await Kit.steps(self, 30)
			var h := HitEvent.new()
			h.caster_id = 1
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3(-9, 0, 0)
			h.mass_kg = 1.0
			HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3(0.1, 0, 0), 77, Vector3(-1, 0, 0))
		if form == "raise" and id in COMES_NEAR:
			await Kit.steps(self, HZ)
			f.teleport(spot + Vector3(1.0, 0, 0), true)       # (he comes near the heap)
		if form == "wall":
			await Kit.steps(self, HZ / 2)
			if id == "cold_short":
				t.check(not told.has("stab"), "no puncture while the rival is clear of the ice")
			f.teleport(spot + Vector3(0.25, 0, 0), true)
		var fast := 0.0
		var most := 0
		var torn := {}
		m.court.hits.landed.connect(func(_h: HitEvent, who: Fighter, _p: VoxelPart, res: Dictionary) -> void:
			if who == f:
				for op: String in (res.get("cloth", {}) as Dictionary).get("ops", []):
					torn[op] = true)
		var t0 := Time.get_ticks_usec()
		var n := 0
		for i in roundi((4.5 if form == "raise" else 2.5) * HZ):
			await get_tree().physics_frame
			n += 1
			if not f.alive:
				break
			fast = maxf(fast, f.torso.linear_velocity.length())
			most = maxi(most, whole - _voxels(f))
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		var spent: float = c._given.get(f.get_instance_id(), 0.0) if is_instance_valid(c) else -1.0
		var opened := _open_cells(f) - open_before
		if opened > 0:
			torn["opened cells %d" % opened] = true
		print("WAVE %-12s %-6s  %.1f of %.0f N s, %.1f m/s, voxels %d, robe %s, blood %.0f, %.2f ms/step, %s" % [id, form, spent, J, fast, most, torn.keys(), f.blood, (Time.get_ticks_usec() - t0) / 1000.0 / n, told.keys()])
		t.check(f.alive, "%s %s: he lives" % [id, form])
		if form != "imbue":
			t.check(fast > 0.7, "%s %s moves him: %.1f m/s" % [id, form, fast])
			# (a light blow on a whole robe is the robe's to take: then it is the robe that must show it)
			t.check(most > 0 or not torn.is_empty(), "%s %s takes matter: %d voxels, robe %s" % [id, form, most, torn.keys()])
		else:
			t.check(told.keys().any(func(k): return k in COAT_ANSWERS), "%s: the coat answers the blow" % id)
	await Kit.close(self, m)


## The same on a beast that walks. What is laid on the floor is laid where it stands.
func forms_on_a_beast(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		for form: String in Pairs.forms_of(BOOK[id]):
			if form in ["bolt", "imbue"]:      # (the Bolt has its own tests; a Mantle answers whoever strikes its owner)
				continue
			var d := await room("alchemy_toad")
			var a: Creature = d.active[0]
			var way := (d.player() - a.pos()).slide(UP).normalized()
			var gap := 2.4 if form in ["nova", "burst"] else 5.0
			d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * gap, true)
			await Kit.steps(self, 20)
			# These two forms fire on release. Keep any misread Bolt at
			# the tip for draw_until to discard, as in the Academy.
			if form in ["nova", "burst"]:
				d.caster.draw_then_aim = true
			var cells: int = a.visual.cell_count()
			var target := a.get_instance_id()
			var c := await cast_at(d, a, BOOK[id], form)
			if t.check(is_instance_valid(c) and c.spec.form == form and c.ev.stroke != null
					and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1]),
					"%s %s in a creature's room" % [id, form]):
				var told: Dictionary = c.told
				# A killing blow can free the toad before the first poll.
				# Never close over a freed Node or credit an unrelated death.
				var struck: Dictionary = c.struck
				var lost := await until(5 * HZ, func() -> bool:
					var body := instance_from_id(target) as Creature
					if not is_instance_valid(body) or not body.alive:
						return struck.has(target)
					return body.visual.cell_count() < cells)
				t.check(lost, "%s %s takes matter off the toad: %s" % [id, form, told.keys()])
				print("BEAST-FORM %-12s %-6s cells %d, %s" % [id, form, cells - (a.visual.cell_count() if is_instance_valid(a) and a.alive else 0), told.keys()])
			if form == "beam":
				d.yard.caster.unpress(d.yard.caster.wand_hand())
			await shut(d)


## And from the other seat, at a player.
func from_the_other_seat(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		var m := await plain({"book": wide()})
		await lane(m, 6.0)
		var me := m.wizard(0).f
		var c := await rival_casts(m, BOOK[id])
		if t.check(c != null, "%s from the other seat" % id):
			var told: Dictionary = c.told
			t.check(await until(2 * HZ, func(): return told.has("paid_off")), "%s reaches me: %s" % [id, told.keys()])
			t.check(me.alive, "and I live")
		await Kit.close(self, m)


func noisy_bolts(batch: Array) -> void:
	# The form sweeps use practised hands. These are independent first
	# attempts in fresh duels, without reading ahead or replacing a stroke.
	for id: String in batch:
		var symbols: Array = BOOK[id]
		var payload := GlyphBank.school_of(symbols[-1])
		for i in 3:
			var m := await _pair_match(id)
			await lane(m, 6.0)
			var seed_id := 12 + i * 12
			var pen := Guide.GuidePen.new(seed_id)
			var tilt: float = [0.0, -4.0, 7.0][i]
			pen.direction = Picker.flick(symbols[-1]).rotated(deg_to_rad(tilt))
			var noise := 0.16 + 0.12 * i
			var path := pen.draw({"symbols": symbols, "ending": "bolt", "size": 0.21 + 0.02 * i,
				"speed": 1.12 + 0.12 * i, "noise": noise, "comma_s": 0.55, "events": true, "hz": HZ,
				"screen": get_viewport().get_visible_rect().size})
			var ci := m.court.caster
			await draw(m.court, path, ci.wand_hand())
			if ci.charged():
				await tap(m.court, ci.wand_hand())
			var ev: CastEvent = m.casters[0].last_event
			var u := pairs_of(m)
			var cast: Variant = u.last if is_instance_valid(u) else null
			var got := "none"
			if ev != null and ev.spec != null:
				got = "%s+%s/%s" % [ev.spec.subject, ev.spec.payload, ev.spec.form]
			var ok: bool = ev != null and ev.stroke != null and ev.spec != null and ev.spec.subject == GlyphBank.school_of(symbols[0]) \
				and ev.spec.payload == payload and ev.spec.form == "bolt" and (ev.mana_before > ev.mana_after or ev.blood_debt > 0.0) \
				and is_instance_valid(cast) and cast.ev == ev
			var trial := "%s seed=%d noise=%.2f tilt=%.0f got=%s" % [id, seed_id, noise, tilt, got]
			print("PAIR_FIRST_TRY %s launched=%s" % [trial, ok])
			t.check(ok, "first pass must release the paid pair, " + trial)
			await Kit.close(self, m)


## Drop all colours and project the actual voxels against the same image
## plane. Equal silhouettes cannot pass merely by using different palettes.
func distinct_walls(batch: Array) -> void:
	var masks := {}
	for id: String in batch:
		var m := await _pair_match(id)
		await lane(m, 7.0)
		var centre := m.wizard(1).f.torso.global_position.slide(UP) - Vector3.RIGHT * 2.0
		var c := await cast_pair(m, BOOK[id], "wall", centre)
		await Kit.steps(self, 42)
		if not t.check(is_instance_valid(c) and c.spec.form == "wall", id + " wall is standing"):
			await Kit.close(self, m)
			continue
		var cubes := []
		c.paint(cubes)
		var mask := {}
		var forward: Vector3 = c.flat_aim()
		var right := forward.cross(UP)
		for block: Array in cubes:
			var d: Vector3 = block[0] - centre
			var scale_px := 180.0 / maxf(1.0, 12.0 + d.dot(forward))
			var at := Vector2(d.dot(right), d.y - 1.0) * scale_px
			var r := maxf(0.5, float(block[1]) * 0.5 * scale_px)
			for x in range(floori(at.x - r), ceili(at.x + r)):
				for y in range(floori(at.y - r), ceili(at.y + r)):
					mask[Vector2i(x, y)] = true
		t.check(mask.size() > 10, id + " has a visible silhouette")
		for other: String in masks:
			var prior: Dictionary = masks[other]
			var common := 0
			for cell: Vector2i in mask:
				common += int(prior.has(cell))
			var ratio := float(common) / maxi(1, mask.size() + prior.size() - common)
			print("WALL MASK ", id, " ", other, " ", ratio)
			t.check(ratio < 0.80, "%s and %s should differ without colour" % [id, other])
		masks[id] = mask
		await Kit.close(self, m)
