extends "res://tests/measure_kit.gd"
const ID := "waterline"
const ORDER := "water+size"


func _small_to_adversary(d: CreatureDirector, a: Creature) -> Node:
	var cs := d.caster
	var ci := d.yard.caster
	var symbols: Array = BOOK[ID]
	cs.pool.mana = Tuning.f("mana.max")
	look(d, a.pos())
	var sheet := func(first: int) -> Stroke:
		var st: Stroke
		for i in 12:
			var pen := Smaller.new(12 + i + first)
			pen.direction = Picker.flick(symbols[-1])
			st = pen.draw({"symbols":symbols, "ending":"bolt", "noise":0.0, "size":0.23, "speed":1.2,
				"comma_s":0.55, "events":true, "hz":HZ, "screen":get_viewport().get_visible_rect().size})
			var read := cs.recognizer.recognize(st, cs.read_opts())
			if read.quality == RecognitionResult.Quality.CLEAN and read.ending == "bolt" and read.glyphs.map(func(g): return g.symbol) == symbols and read.glyphs[symbols.find("less_than")].polarity == RecognitionResult.Polarity.REVERSED:
				break
		return st
	await draw_until(d.yard, cs, symbols, "bolt", sheet)
	if ci.charged():
		await Kit.steps(self, 4)
		look(d, a.pos())
		await tap(d.yard, ci.wand_hand())
	await Kit.steps(self, 1)
	return pairs_in(d).last


func test_a_creature_only_wades_on_wet_ground_and_only_while_hostile() -> void:
	await _size_drive(true)


func test_fuelwood_changes_an_actual_creature_drive() -> void:
	await _size_drive(false)


func _size_drive(wet: bool) -> void:
	var id := ID if wet else "fuelwood"
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await _small_to_adversary(d, a) if wet else await cast_at(d, a, BOOK[id])
	if not windy_paid(c, id, "bolt"):
		await shut(d)
		return
	var who := a.get_instance_id()
	var ready := await until(2 * HZ, func():
		return is_instance_valid(c) and c.told.get("pressure") == who and c.changes.has(who) and c.mobile(a) and (not wet or c._under(a)))
	if t.check(ready, id + " actual accepted contact owns the drive lease"):
		var rate := Tuning.f("combo.water_size.wade_mult") if wet else 0.83
		var speed := 2.0
		t.check(c.reverse == wet and a.get_meta(&"measure_owner", 0) == c.get_instance_id(), "exact order and current owner")
		t.check(is_equal_approx(a._measured_speed(speed), speed * rate), "paid receiver limits voluntary drive")
		if wet:
			# Raise the same whole body directly over the same real puddle
			# without allowing a second physics tick to move the water.
			var old := {}
			for part: VoxelPart in a.parts:
				if is_instance_valid(part):
					old[part] = part.global_position
					part.global_position += UP * 1.61
			t.check(not c._under(a) and is_equal_approx(a._measured_speed(speed), speed), "no aerial wading or slippery footprint")
			for part: VoxelPart in old:
				part.global_position = old[part]
			t.check(is_equal_approx(a._measured_speed(speed), speed * rate), "landing back on this puddle restores wading")
		a.memory["summoner"] = c.source.slot
		t.check(is_equal_approx(a._measured_speed(speed), speed), "a new ally is free before the next cast tick")
		await Kit.steps(self, 6)
		t.check(not a.has_meta(&"measure_owner") and is_equal_approx(a._measured_speed(speed), speed), "the old speed effect really expired")
		a.memory.erase("summoner")
	await shut(d)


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
	await measure_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_depth_from_a_drawn_size_step() -> void:
	await volume(ID, false)


func test_slick_only_breaks_a_sharp_fast_turn_and_only_once() -> void:
	var m := await duel()
	await lane(m, 6.78, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("measured") and notes.has("pool")), "standing on a real pool"):
			t.check(not c.sharp_turn(Vector3.RIGHT, Vector3.BACK) and not c.sharp_turn(Vector3.RIGHT * 2, Vector3.RIGHT * 4), "walking and running straight are safe")
			t.check(c.sharp_turn(Vector3.RIGHT * 2, Vector3.BACK * 2), "a sharp run turns into a skid")
			var q: Dictionary = c.changes[f.get_instance_id()]
			# Hold the movement key through recovery. Start the turn only
			# after the wizard has a real stride on the pool, not on impact.
			var ci: CasterInput = m.inputs[1]
			var ahead := -ci.cam.flat_forward()
			ci.move_axis = Vector2.UP
			await Kit.steps(self, 102)
			var running := await until(31, func():
				return q.get("foam",false) and q.vel.dot(ahead) >= 1.22 and f.torso.linear_velocity.dot(ahead) >= 1.22)
			t.check(running and not q.has("used"), "a straight run on the wet patch keeps its footing")
			ci.move_axis = Vector2.RIGHT
			var slid := await until(40, func(): return notes.has("skid"))
			t.check(slid and q.vel.dot(ahead) > 1.0, "carry the old heading when the runner turns")
			var start := f.torso.global_position
			await Kit.steps(self, 22)
			ci.move_axis = Vector2.ZERO
			t.check((f.torso.global_position-start).dot(ahead)>0.015, "the slide changes the real path")
			t.check(is_instance_valid(c) and c.used.size() == 1 and q.get("used",false), "no repeated skid lease")
	await Kit.close(self, m)


func test_wading_ends_on_a_new_alliance_without_removing_another_load() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.93, 5.0)
	var f := m.wizard(1).f
	var original := f.torso.mass
	var c := await small_cast(m, ID, f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("wade")), "the lower waterline made the smaller target wade"):
			var extra := 0.19
			f.torso.mass += extra
			f.set_meta(&"duel_players", 4)
			f.set_meta(&"duel_side", 0)
			await Kit.steps(self, 12)
			t.check(notes.has("restored") and not f.has_meta(&"measure_owner") and not f.torso.has_meta(&"measure_bulk"), "alliance ends this spell's size lease")
			t.check(is_equal_approx(f.torso.mass, original + extra) and f.slow_timer <= 0.0, "unrelated mass remains and the old wading delay expires")
			f.torso.mass -= extra
			f.remove_meta(&"duel_side")
			f.remove_meta(&"duel_players")
	await Kit.close(self, m)
