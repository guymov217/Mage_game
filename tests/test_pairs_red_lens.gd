extends "res://tests/aperture_kit.gd"
const ID := "red_lens"
const ORDER := "size+blood"


func test_eight_paid_endings() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER)
	await forms_on_a_man([ID])


func test_moving_trial() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_rival_and_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_live_coat() -> void:
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_choices() -> void:
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_screen_at_twelve_metres() -> void:
	await distinct_walls([ID, "spark_fork", "waxing", "hanging_lens"])


# The shared sweep supplies a queue fixture for Imbue. Have the second
# controller actually draw and release the incoming stone here.
func _form(id: String, form: String) -> void:
	if form != "imbue":
		await super(id, form)
		return
	var m := await lab_match(BOOK[id], {"foe":"still", "pairs_both_seats":true})
	await lane(m, 1.61, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var w := _watch_sweep(pairs_of(m), m.casters[0], f, id, form)
	var c := await cast_pair(m, BOOK[id], form, f.torso.global_position, 0.16)
	if t.check(not w.is_empty(), "mantle release witness") and _paid_sweep(w, m.casters[0], c, id + " mantle") \
			and t.check(_story_receipt(c, id, form) and c.source == me, "the wearer paid for this mantle"):
		var budget: float = c.budget
		var given: Dictionary = c._given
		var events := []
		var notes: Dictionary = c.told
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, _p: VoxelPart, res: Dictionary):
			if res.is_empty() or res.get("blocked", false):
				return
			if body == me and h.caster_id == f.slot and h.school == "earth":
				events.append("stone")
			elif body == f and h.get_meta(&"pair", "") == ORDER:
				events.append("lens"))
		var ok: bool = t.check(c.coat > 0.0 and c.struck.is_empty(), "waiting for the other pen")
		var previous: CastEvent = m.casters[1].last_event
		await rival_casts(m, ["square"])
		var ev: CastEvent = m.casters[1].last_event
		ok = t.check(ev != null and ev != previous and ev.stroke != null and ev.spec.subject == "earth"
			and ev.spec.form == "bolt" and ev.mana_before > ev.mana_after, "rival paid for a real stone") and ok
		await Kit.steps(self, HZ)
		ok = t.eq(events, ["stone", "lens"], "one paid response after the actual impact") and ok
		ok = t.check(w.affected and w.landed and w.struck.has(w.target) and notes.get("returned") == w.target
			and notes.get("paid_off") == f, "reply reached its attacker") and ok
		var spent := float(given.get(w.target, 0.0))
		ok = t.check(f.alive and me.alive and given.size() == 1 and is_finite(spent) and spent > 0.0
			and spent <= budget + 0.001, "a bounded response only on the stone thrower") and ok
		if ok:
			print("WAVE ", id, " ", form, " reply ", events, " impulse ", spent, " of ", budget, " N s ", notes.keys())
	await Kit.close(self, m)


func test_trial_changes_allegiance_before_receipt() -> void:
	for allied: bool in [false, true]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
		var landed := []
		var sound := d.yard.sound
		var first := sound.events_log.size()
		d.impact_landed.connect(func(_h: HitEvent, beast: Creature, part: VoxelPart, res: Dictionary, serial: int):
			if beast == a and w.trial == serial and not res.is_empty():
				landed.append(part)
				if allied:
					a.memory["summoner"] = d.caster.wizard.f.slot)
		var c := await cast_at(d, a, BOOK[ID])
		if _paid_sweep(w, d.caster, c, "real trial"):
			var notes: Dictionary = c.told
			t.check(await until(HZ * 2, func(): return not landed.is_empty()), "director acknowledged the actual strike")
			await Kit.steps(self, 8)
			var impacts := []
			for event: Dictionary in sound.events_log.slice(first):
				if String(event.who).begins_with("impact:") and String(event.who).ends_with(":" + str(w.target)) and String(event.ev).ends_with(".impact"):
					impacts.append(event.ev)
			t.eq(impacts, ["spell.blood.impact"], "single payload impact cue")
			t.check(landed.size() == 1 and a.last_spell_id == w.trial and a.visual.cell_count() < w.before, "one material hit")
			t.check(w.affected != allied and notes.has("pressure") != allied, "new ally gets no follow-up")
			if allied:
				t.check(not notes.has("flinch"), "no stale control")
				a.memory.erase("summoner")
		await shut(d)


func test_live_geometry_and_size_counter() -> void:
	for form: String in Pairs.forms_of(BOOK[ID]):
		var m := await lab_match(BOOK[ID], {"foe":"still"})
		await lane(m, 12.0, 5.0)
		var f := m.wizard(1).f
		var spot := foot_of(f) - Vector3.RIGHT * 3.0 if form in ["wall", "rune", "raise"] else f.torso.global_position
		var c := await cast_pair(m, BOOK[ID], form, spot, 0.16 if form == "imbue" else 0.23)
		if windy_paid(c, ID, form):
			var blocks := []
			if form in ["bolt", "burst"]:
				await Kit.steps(self, 16)
				t.eq(c.thrown.size(), 1 if form == "bolt" else 3, "real carriers")
				for piece: SolidPieces.Piece in c.thrown:
					t.check(piece.in_flight(), "lens still travelling")
					blocks.append_array(c._picture(c.age, piece.vel.length(), piece.get_meta(&"waxing_lens")))
				if form == "bolt":
					var piece: SolidPieces.Piece = c.thrown[0]
					var initial := piece.radius
					var notes: Dictionary = c.told
					pairs_of(m).touch("size", "bolt", piece.pos)
					t.check(piece.radius < initial and notes.has("contracted"), "counter contracts the live sweep")
					t.check(await until(HZ, func(): return notes.has("pressure")) and is_equal_approx(notes.scale_hit, Tuning.f("size.min_scale")), "contracted through contact")
			else:
				await Kit.steps(self, 90 if form in ["wall", "raise"] else 12)
				c.paint(blocks)
				t.check(c.glows().size() <= 3, "limited local lights")
			t.check(blocks.size() > 30 and blocks.all(func(v): return v[0].is_finite() and v[1] > 0.0), form + " has physical facets")
			print("RED GEOMETRY ", form, " ", blocks.size())
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self, m)
