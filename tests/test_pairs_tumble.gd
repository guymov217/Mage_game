extends "res://tests/pair_robe_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const BATCH := ["tumble"]


func test_tumble_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.tumble), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air then levitation")
	await forms_on_a_man(BATCH)


func test_tumble_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("tumble")


func test_tumble_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "air" and c.spec.payload == "levitation" and c.spec.form == form, "paid " + form)


func test_tumble_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.tumble)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_tumble_real_body_and_release() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("leaf")), "the pressure front picks up the opposing body"):
			t.eq(f.state, "down", "the articulated rig is loose")
			t.check(await until(3 * HZ, func(): return marks.has("dropped")), "the roll ends on its own")
			t.check(float(marks.get("distance", 0.0)) > 0.34, "real centre of mass travels")
			t.check(float(marks.get("spin", 0.0)) > 0.33, "the torso itself rotates")
			t.check(float(marks.get("dropped", INF)) < 7.6, "one limited sweep")
	await Kit.close(self, m)


func test_tumble_gravity_stops_carry() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("leaf")), "a real paid gust has picked him up"):
			pairs_of(m).touch("gravity", "blunt", Knockback.com(f))
			t.check(marks.has("gravity") and c.rides.is_empty(), "gravity immediately ends all carry impulses")
			t.check(not RuneTrap.claim_control(f, 0.1), "a second control cannot catch him immediately")
	await Kit.close(self, m)


func test_tumble_earth_cancels_wind() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth", "blunt", c.ev.tip)
		await Kit.steps(self, HZ)
		t.check(marks.has("blocked_front") and not marks.has("pressure"), "earth at the mouth of the cone catches its pressure")
	await Kit.close(self, m)


## Over the bench he hid behind, head over heels, and down on his seat on its far side.
func test_he_goes_over_a_bench_and_sits_down_behind_it() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var from := foot_of(f)
	var bench := Stuff.thing(m, from + Vector3(1.7, 0, 0), Vector3(0.45, 0.75, 1.8))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("leaf")), "the wind takes him"):
			var last := f.torso.global_basis.y
			var turned := 0.0
			var top := 0.0
			var axis := Vector3.ZERO
			for i in 2 * HZ:
				await get_tree().physics_frame
				var now := f.torso.global_basis.y
				var turn := last.angle_to(now)
				turned += turn
				last = now
				top = maxf(top, f.torso.global_position.y)
				if marks.has("seat") or marks.has("dropped"):
					break
			var gone := (f.torso.global_position - from).slide(UP)
			print("   TUMBLE: %.2f m away, %.2f to the side, turned %.0f degrees, top %.2f m, notes %s, bench broken %s" % [gone.length(), gone.z, rad_to_deg(turned), top, marks.keys(), bench.broken])
			t.check(gone.length() > 3.8 and gone.length() < 7.6, "he is carried far (%.2f m)" % gone.length())
			t.check(turned > TAU * 1.4, "and turns over about twice (%.0f degrees)" % rad_to_deg(turned))
			t.check(marks.has("seat"), "and comes down on his seat")
			t.check(not bench.broken and foot_of(f).x > bench.global_position.x, "beyond a bench that still stands")
	await Kit.close(self, m)


## A tall thing in the way stops him flat: nobody is carried up over a cupboard, whatever stands behind it.
func test_no_row_of_tall_things_lifts_him_higher_than_asked() -> void:
	for form: String in ["bolt", "nova"]:
		for tall: float in [1.5, 2.0, 2.6]:
			var m := await duel()
			await lane(m, 5.0 if form == "bolt" else 3.2, 5.0)
			var f := m.wizard(1).f
			var from := foot_of(f)
			for i in 3:
				Stuff.thing(m, from + Vector3(1.3 + 0.9 * i, 0, 0), Vector3(0.6, tall + 0.3 * i, 3.0), "stone")
			await Kit.steps(self, 4)
			var c := await cast_pair(m, BOOK.tumble, form, f.torso.global_position)
			if _paid(c, form):
				var marks: Dictionary = c.told
				var most := float((c.cfg.flights[form] as Array)[2]) + float(c.cfg.over_m)
				var top := 0.0
				if t.check(await until(2 * HZ, func(): return marks.has("leaf")), "the wind takes him"):
					for i in 2 * HZ:
						await get_tree().physics_frame
						top = maxf(top, Knockback.com(f).y - from.y)
				print("   TUMBLE %s against %.1f m: top %.2f m, notes %s" % [form, tall, top, marks.keys()])
				t.check(top < most + 0.35, "never higher than asked (%.2f m, asked %.2f)" % [top, most])
				t.check(not marks.has("ledge") and f.alive, "and he is not left up there")
			await Kit.close(self, m)
