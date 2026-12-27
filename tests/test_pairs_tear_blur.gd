extends "res://tests/pair_robe_kit.gd"
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const BATCH := ["tear_blur"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("tear_blur")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.tear_blur)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_turning_away_and_a_light_deflection_both_leave_the_face_dry() -> void:
	for light: bool in [false,true]:
		var m := await duel()
		await lane(m,6.2)
		var f := m.wizard(1).f
		if not light:
			aim_at(m,f.torso.global_position + Vector3.RIGHT * 3.5,1)
		var c := await cast_pair(m,BOOK.tear_blur,"bolt",f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "a paid eye ripple"):
			var events: Dictionary = c.told
			if light:
				var p: SolidPieces.Piece = c.thrown[0]
				var before := p.vel
				pairs_of(m).touch("light","flash",p.pos)
				t.check(p.vel.angle_to(before) > 0.1, "light changes the course of the moving ripple")
			await Kit.steps(self,HZ)
			t.check(events.has("deflected" if light else "passed"), "the counter reached the gaze")
			t.check(not events.has("brow") and not events.has("tears") and not f.has_meta(&"tear_brow"), "no brow strike, no watering eyes")
			t.check(float(Matter.current.read(f.head).wet) <= 0.05, "dry head after the dodge")
		await Kit.close(self,m)


func test_the_face_is_wet_the_torso_is_dry_and_an_arc_seeks_the_brow() -> void:
	var m := await duel()
	await lane(m,6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.tear_blur,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid gaze"):
		var events: Dictionary = c.told
		Fire.add_spot(f.head,"fire",1.53,f.head.global_position)
		t.check(Fire.is_burning(f), "a real fire on the victim")
		if t.check(await until(HZ,func(): return events.has("tears")), "gaze reached the brow"):
			t.check(events.brow == f.head and events.tears == f.head and events.has("smear"), "moisture follows the real head")
			t.check(not Fire.is_burning(f) and float(Matter.current.read(f.head).wet) > 0.05, "tears put out the burning brow")
			t.check(float(Matter.current.read(f.torso).wet) <= 0.05, "no wet chest")
			var origin := f.head.global_position + UP * 1.3 + Vector3.LEFT * 0.2
			t.check(c.arc_part(f,origin,2.0) == f.head and c.arc_part(f,origin,0.5) == null,"the ordinary electric jump's brow respects its reach")
			var candidates := Arc.conductors(c,origin).filter(func(opt): return opt.get("f") == f)
			if t.check(candidates.size() == 1 and candidates[0].kind == "wet", "the face is an arc conductor"):
				var entry: Vector3 = candidates[0].at
				t.check(entry.distance_to(f.head.global_position) < 0.1, "the arc selects the brow instead of the torso")
				var h: Dictionary = Arc.shoot(c,origin,origin.direction_to(entry),2.0,false)[0]
				t.check(h.f == f and h.part == f.head, "unobstructed real sweep finds that same head")
			pairs_of(m).touch("ice","cold",f.head.global_position)
			t.check(events.has("frost") and not f.has_meta(&"tear_view") and not f.has_meta(&"tear_brow"), "ice clears both the image and the arc lure")
			t.check(float(Matter.current.read(f.head).cold) > 0.0 and f.state == "stand", "ice leaves local frost without a stun")
	await Kit.close(self,m)


func test_raise_ward_to_wipe_the_eyes_once_without_removing_the_wet_head() -> void:
	var m := await plain({"book": wide()})
	await lane(m,6.0)
	var f := m.wizard(0).f
	var ci := m.court.caster
	var c := await rival_casts(m,BOOK.tear_blur)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid gaze against the local player"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("smear")), "the local player is the affected viewer"):
			var e: Dictionary = c.tears[f.get_instance_id()]
			var original := float(e.end)
			t.check(float(e.top) > 0.0 and float(e.top) <= 0.35, "the world remains visible at maximum smear")
			t.check(not pairs_of(m).blinded(f) and not f.has_meta(&"psychic_step"), "never a blind or a movement effect")
			ci.press(1 - ci.wand_hand())
			if t.check(await until(HZ,func(): return events.has("wiped")), "the player's actual Ward hand wipes the eyes"):
				var wiped := float(e.end)
				var remaining := original - float(c.age)
				t.check(absf(wiped - float(c.age) - remaining * 0.5) < 0.035, "a wipe halves the remaining time")
				await Kit.steps(self,16)
				t.check(is_equal_approx(wiped,float(e.end)), "holding Ward cannot repeatedly halve the timer")
			ci.unpress(1 - ci.wand_hand())
			t.check(await until(2 * HZ,func(): return not f.has_meta(&"tear_view")), "vision returns")
			t.check(f.has_meta(&"tear_brow") and float(Matter.current.read(f.head).wet) > 0.05, "the wet brow remains until separately dried")
	await Kit.close(self,m)


func test_the_blur_keeps_close_contacts_visible_and_releases_at_teardown() -> void:
	var m := await duel()
	await lane(m,5.6)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.tear_blur,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "a fresh paid lens"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("smear")), "the other seat is blurred"):
			var cam: Variant = m.inputs[1].cam
			t.check(not c.obscures(cam.global_position,m.wizard(0).f.torso.global_position), "near body still visible")
			t.check(not pairs_of(m).blinded(f), "the vision system never reports blind")
			c.retire()
			t.check(not f.has_meta(&"tear_brow") and not f.has_meta(&"tear_view"), "no lingering conductor or view token")
	await Kit.close(self,m)
