extends "res://tests/measure_kit.gd"
const ID := "tailoring"
const ORDER := "blades+size"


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
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)



func _next_edge(f: Fighter, p: VoxelPart, school := "blades") -> Dictionary:
	var h := HitEvent.new()
	h.school = school
	h.kind = "cut"
	h.caster_id = 0 if f.slot != 0 else 1
	h.point = p.global_position
	h.velocity = Vector3.RIGHT * 13.7
	h.mass_kg = 0.29
	h.can_sever = false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"depth_k", 0.46)
	return SpellHits.hit_dict(h, p)


func test_only_a_later_edge_reads_the_affected_limb() -> void:
	for back in [false, true]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 6.37, 5.0)
		var f := m.wizard(1).f
		var mass := Knockback.body_mass(f)
		var hits := gravity_hits(m,f,ORDER)
		var at := f.torso.global_position
		var c := await small_cast(m,ID,at) if back else await cast_pair(m, BOOK[ID],"bolt",at)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func(): return notes.has("fitted")), "an actual cut sets the size"):
				var k := float(notes.fitted)
				t.check((k > 1.0) == back and (Knockback.body_mass(f) > mass) == back, "reverse changes both volume and mass")
				if t.check(hits.size() == 1, "a single initial cut"):
					var first := SpellHits.hit_dict(hits[0].h,hits[0].part)
					t.check(not first.has("tailor_depth"), "the setting edge and a sister tooth cannot use their own step")
				var later := _next_edge(f,f.torso)
				t.check(is_equal_approx(float(later.get("tailor_depth",0.0)) * k, 1.0), "the next cut tests real thickness")
				t.check(later.get("nosever",false) and later.get("bone_safe",false), "no new sever or fracture permission")
				t.check(not _next_edge(f,f.torso,"air").has("tailor_depth"), "only another blade")
				pairs_of(m).touch("size","bolt",f.torso.global_position)
				t.check(notes.has("undone") and not f.has_meta(&"tailor_coat") and not _next_edge(f,f.torso).has("tailor_depth"), "counter removes future depth")
				t.check(is_equal_approx(Knockback.body_mass(f), mass), "mass restored")
		await Kit.close(self,m)


func test_the_beam_shrinks_in_bounded_steps() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.61, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID],"beam", f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		var ledger: Dictionary = c._given
		var cap: float = c.budget
		if t.check(await until(HZ,func(): return notes.has("fitted")), "held edge landed"):
			if t.check(is_instance_valid(c), "live tape"):
				var first: float = notes.fitted
				var end: float = c.stitches[f.get_instance_id()].end
				if t.check(await until(HZ,func(): return float(notes.fitted) < first), "a later saw tooth tightened the ribbon"):
					t.check(float(notes.fitted) >= Tuning.f("size.min_scale") and c.stitches[f.get_instance_id()].end <= end + 0.001, "size floor and first deadline")
					t.check(not hits.is_empty() and float(ledger[f.get_instance_id()]) <= cap + 0.01, "real teeth draw from one budget")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_the_director_completes_a_cut_before_fitting_the_toad() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ * 2,func(): return notes.has("fitted")), "paid directed creature hit hands the ribbon back"):
			t.check(a.visual.cell_count() < cells and float(notes.fitted) < 1.0, "real lost matter before the shrink")
			t.check(float(_next_edge(a,a.torso).get("tailor_depth",1.0)) > 1.0, "another edge sees thinner tissue")
			pairs_in(d).touch("size","bolt",a.torso.global_position)
			t.check(not a.torso.has_meta(&"tailor_fit") and not a.has_meta(&"tailor_coat"), "size removes the creature mark")
	await shut(d)


func test_rune_fits_the_legs_only() -> void:
	var m := await duel()
	await lane(m,5.81,5.0)
	var f := m.wizard(1).f
	var spot := foot_of(f)
	f.teleport(spot + Vector3.BACK * 4.23,true)
	var c := await cast_pair(m,BOOK[ID],"rune",spot)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not notes.has("fitted"), "no remote step")
		f.teleport(spot,true)
		if t.check(await until(HZ,func(): return notes.has("fitted")), "a real stepper"):
			var p := RuneTrap.shins_of(f)
			t.check(not p.is_empty() and _next_edge(f,p[0]).has("tailor_depth"), "shins narrowed")
			t.check(not _next_edge(f,f.torso).has("tailor_depth"), "torso unchanged")
			await Kit.steps(self,4 * HZ)
			t.check(not f.has_meta(&"tailor_coat") and not p[0].has_meta(&"tailor_fit"), "legs return without a lasting tag")
	await Kit.close(self,m)


func test_imbue_thickens_the_wearer_and_never_the_sender() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.65,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		t.check(float(_next_edge(me,me.torso).get("tailor_depth",1.0)) < 1.0, "the wearer is thicker before impact")
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "blades"
		h.kind = "cut"
		h.mass_kg = 0.27
		h.velocity = Vector3.LEFT * 12.0
		h.can_sever = false
		HitQueue.current.push(h,me,me.torso,h.momentum(),me.torso.global_position,901,Vector3.LEFT)
		m.court.hits.drain()
		t.check(await until(HZ,func(): return notes.has("returned")), "the sleeve answers its sender")
		t.check(not me.has_meta(&"tailor_coat") and not f.has_meta(&"tailor_coat"), "both ordinary after the return cut")
	await Kit.close(self,m)


func test_wall_ribbon_precedes_its_paid_cut() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, "blades+size")
	var c := await cast_pair(m, BOOK.tailoring, "wall", foot_of(f))
	if windy_paid(c, "tailoring", "wall") and t.check(not c.posts.is_empty(), "measuring ribbon is rising"):
		var notes: Dictionary = c.told
		var wait := floori(float(HZ) * (float(c.cfg.arm_s) - float(c.age)) * 0.5)
		if t.check(wait > 2, "a warning before the jaws open"):
			await Kit.steps(self, wait)
			var art := []
			c.paint(art)
			t.check(c.flat_gap(f, c.posts[c.posts.size() >> 1]) <= float(c.cfg.wall_half_m), "the target already stands in the row")
			t.check(not art.is_empty() and c.age < float(c.cfg.arm_s), "visible warning before the cut")
			t.check(c.struck.is_empty() and c.stitches.is_empty() and hits.is_empty() and not notes.has("cut"), "no early hit or fitting")
			if t.check(await until(HZ, func(): return not hits.is_empty()), "one real edge once the ribbon opens"):
				t.check(notes.get("pressure") == f.get_instance_id() and c.age >= float(c.cfg.arm_s), "a paid edge on the intended body")
				await Kit.steps(self, 6)
				t.check(hits.size() == 1, "no repeated cuts while the target remains in reach")
	await Kit.close(self, m)


func test_sizing_protects_the_casters_summons_and_allied_ones() -> void:
	for id: String in ["crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring"]:
		var d := await room("alchemy_toad")
		var beast: Creature = d.active[0]
		var wizard := d.wizard.f
		wizard.set_meta(&"duel_side", 0)
		wizard.set_meta(&"duel_players", 4)
		beast.memory["summoner"] = 1
		var cells: int = beast.visual.cell_count()
		var c := await cast_at(d, beast, BOOK[id])
		if t.check(_story_receipt(c, id, "bolt"), id + " paid moving creature shot"):
			var marks: Dictionary = c.told
			var strikes: Dictionary = c.struck
			var accepts := func() -> bool:
				return c._enemy(beast) if id == "tailoring" else c.eligible(beast)
			t.check(not accepts.call(), id + " recognizes an ally's summon")
			beast.memory["summoner"] = wizard.slot
			t.check(not accepts.call(), id + " recognizes the caster's summon")
			beast.memory["summoner"] = 2
			t.check(accepts.call(), id + " can target the opposing summon")
			beast.memory["summoner"] = 1
			await Kit.steps(self, HZ)
			t.check(is_instance_valid(beast) and beast.alive and beast.visual.cell_count() == cells and not strikes.has(beast.get_instance_id()) and not marks.has("paid_off"), id + " cannot spend pressure or remove allied material")
		await shut(d)
