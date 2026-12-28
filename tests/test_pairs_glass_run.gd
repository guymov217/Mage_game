extends "res://tests/etch_kit.gd"
const ID := "glass_run"
const ORDER := "alchemy+ice"


func test_glass_panel_cleanup_only_tracks_a_crash_in_the_world() -> void:
	var m := await duel()
	await lane(m, 7.1, 5.0)
	var a := m.wizard(0).f.torso.global_position.lerp(m.wizard(1).f.torso.global_position, 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", a)
	if windy_paid(c, ID, "wall") and t.check(await until(HZ * 2, func(): return is_instance_valid(c) and c.panes.size() >= 2), "paid wall has two physical panels"):
		var sd: SoundDirector = m.court.sound
		sd._scan()
		var live: Breakable = c.panes[0].b
		var late: Breakable = c.panes[1].b
		if t.check(live.broke.is_connected(sd._on_prop_broke) and late.broke.is_connected(sd._on_prop_broke), "both panels have live sound listeners"):
			var at := live.global_position
			var count := sd._falling.size()
			live.away()
			t.check(sd._falling.size() == count + 1 and sd._falling.back().pid == live.pid and sd._falling.back().at == at, "a retiring in-tree prop still has an audible position")
			var delayed_id := late.pid
			# Child exit precedes parent exit. Recreate it while the same
			# sound listener is still active in this room.
			late.get_parent().remove_child(late)
			c.retire()
			t.check(late.broken and not Breakable.all.has(late) and not sd._falling.any(func(row: Dictionary): return row.pid == delayed_id), "detached glass is released without scheduling a phantom crash")
	await Kit.close(self, m)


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
	await transmute_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_sound_shatters_the_whole_piece_but_not_the_other_leg() -> void:
	await close_plate(ID, "undo")
	await close_plate(ID, "sound")


func test_lane_sets_again_then_ring_shatters_and_cuts_once() -> void:
	var m := await duel()
	await lane(m, 6.7, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var aim := foot_of(f) + Vector3.LEFT * 1.97
	var c := await cast_pair(m, BOOK[ID], "beam", aim)
	if windy_paid(c, ID, "beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("slick")), "lane lands"):
			m.court.caster.unpress(m.court.caster.wand_hand())
			t.check(c.ice == null and c.fields.size() >= 2, "linked glass without water")
			var q: Dictionary = c.fields[0]
			pairs_of(m).touch("fire", "bolt", q.at)
			t.check(float(q.warm) > c.age and notes.has("molten"), "warm glass")
			await Kit.steps(self, ceili(HZ * float(Tuning.value("lab.alchemy_floor").melt_s)) + 3)
			t.check(float(q.warm) <= c.age and not q.broken and c.fields.has(q), "sets hard on the same floor")
			pairs_of(m).touch("sound", "bolt", q.at)
			t.check(q.broken and notes.has("fracture"), "sound shatters the same patch")
			f.teleport(q.at, true)
			t.check(await until(HZ, func(): return notes.has("splinter")), "newcomer treads on the splinters")
			await Kit.steps(self, 38)
			t.check(hits.size() == 1 and hits[0].h.kind == "stab" and not hits[0].h.can_sever, "one bounded leg injury across the lane")
			t.check(f.alive and not f.has_meta(&"ord_glass_plate"), "no permanent wound effect")
	await Kit.close(self, m)


func test_rolling_back_the_floor_clears_only_its_own_slide() -> void:
	var m := await duel()
	await lane(m, 6.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "nova", f.torso.global_position)
	if windy_paid(c, ID, "nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("slick")), "actual floor"):
			var q: Dictionary = c.fields[0]
			var first_wave: Dictionary = c.struck
			# He missed the impact, then walks across the completed surface.
			# An empty dictionary cannot prove a slide was interrupted.
			f.teleport(q.at + Vector3.RIGHT * 2.05, true)
			await Kit.steps(self, 8)
			var ci: CasterInput = m.inputs[1]
			ci.human = false
			ci.move_axis = Vector2(1, 0)
			var id := f.get_instance_id()
			var moving := await until(HZ, func(): return c._skates.has(id) and notes.get("skid", 0) == id)
			ci.move_axis = Vector2.ZERO
			if t.check(moving, "actual moving foot acquired a slide"):
				t.check(is_same(c._skates[id].tile, q) and c._skates[id].to.length() > 0.1, "the paid floor owns this motion")
			pairs_of(m).alchemy_contact(q.at)
			t.check(notes.has("undone") and c.fields.is_empty() and c._skates.is_empty(), "reversal releases slide and floor")
			await Kit.steps(self, 4)
			t.check(not is_instance_valid(c) or c._skates.is_empty(), "a removed tile cannot reacquire the moving foot")
			t.check(not first_wave.has(f.get_instance_id()), "no distant target")
	await Kit.close(self, m)
