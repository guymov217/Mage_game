extends "res://tests/pair_robe_kit.gd"
const BATCH := ["snuffer"]
const Fixtures := preload("res://scripts/duel/pairs/snuffer_lamps.gd")


func test_all_shadows_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_all_shadows_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("snuffer")


func test_a_rival_can_blow_out_the_lights() -> void:
	await from_the_other_seat(BATCH)


func _lamp(m: DuelMatch, at: Vector3, title: String) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = title
	m.court.add_child(lamp)
	lamp.global_position = at
	lamp.light_energy = 1.71
	return lamp


func test_visible_fire_goes_out_and_the_rival_can_draw_under_cover() -> void:
	var m := await duel()
	await lane(m, 6.4)
	var f := m.wizard(1).f
	var goal := f.torso.global_position
	var candle := _lamp(m, goal + UP * 0.32, "Candle")
	var fx := _lamp(m, goal, "FxLight31")
	var key := _lamp(m, goal, "WizardKey")
	var distant := _lamp(m, goal + UP * 5.1, "Lantern")
	var c := await cast_pair(m, BOOK.snuffer, "bolt", goal)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid snuffing bolt"):
		var events: Dictionary = c.told
		Fire.add_spot(f.torso, "fire", 2.0, goal)
		ClothLayer.ignite(f, f.torso, goal, 1.0)
		t.check(Fire.is_burning(f) and ClothLayer.burning(f), "flesh and cloth are burning before contact")
		if t.check(await until(HZ, func(): return events.has("lamp")), "the real contact darkens a candle"):
			t.check(events.has("paid_off") and events.has("quenched") and not ClothLayer.on_fire(f), "one gust snuffs the robe and flesh")
			t.check(not candle.visible and key.visible and fx.visible and distant.visible, "only the local environmental light")
			t.check(c.hides_trace(m.wizard(0), m.wizard(1)), "the struck wizard can hide the next drawing")
			t.check(not c.hides_trace(m.wizard(1), m.wizard(0)), "no blindfold on that wizard")
			var spent := float(c.left_for(f))
			var eye: Vector3 = c.pockets[0].at
			pairs_of(m).touch("fire", "flame", eye)
			t.check(candle.visible and events.has("relit") and c.pockets.is_empty(), "a flame brings back the corner")
			t.check(not c.hides_trace(m.wizard(0), m.wizard(1)) and c.left_for(f) == spent, "relighting cannot replay the shove")
	await Kit.close(self, m)


func test_solid_cover_snuffs_on_the_near_side_only() -> void:
	var m := await duel()
	await lane(m, 6.1)
	var f := m.wizard(1).f
	var pos := foot_of(f) - Vector3.RIGHT * 1.67
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.5, 0.29)
	var b := Breakable.make(m.court, "ac_low_wall", "wood", pos, PI * 0.5, shape, UP * 1.25, [], {}, false)
	var near_light := _lamp(m, pos + UP * 1.2 - Vector3.RIGHT * 0.34, "Torch")
	var far_light := _lamp(m, pos + UP * 1.2 + Vector3.RIGHT * 0.39, "Sconce")
	await Kit.steps(self, 3)
	var c := await cast_pair(m, BOOK.snuffer, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "paid shot into cover"):
		var events: Dictionary = c.told
		Matter.current.surface.contact(Matter.current, b, pos + UP * 1.23 - Vector3.RIGHT * 0.149, 1.0, 0.0)
		t.check(Matter.current.surface.fires.has(b.pid), "the front board burns")
		if t.check(await until(HZ, func(): return events.has("snuff")), "the wisp hits the board"):
			t.check(events.has("timber") and not Matter.current.prop_state(b).burning and not Matter.current.surface.fires.has(b.pid), "the wood stops burning")
			t.check(not near_light.visible and far_light.visible and c.struck.is_empty(), "the gust never crosses the obstacle")
			pairs_of(m).touch("light", "flash", near_light.global_position)
			t.check(near_light.visible and not near_light.has_meta(Fixtures.KEY), "a Light cast also relights a torch")
	await Kit.close(self, m)


func test_ward_leaves_the_lantern_lit() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var lamp := _lamp(m, m.wizard(0).f.torso.global_position, "Candle")
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.snuffer)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "the rival paid"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("snuff") and lamp.visible, "Ward stops the gust and the blackout")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)

func test_a_flash_bends_the_wisp_once() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.snuffer, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and not c.thrown.is_empty(), "one live projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		t.check(c.release_look().light == Color.BLACK and c.glows().is_empty(), "no lamp on the dark body")
		pairs_of(m).touch("light", "flash", p.pos)
		var after := p.vel
		t.check(c.told.has("turned") and c.look.bright and before.angle_to(after) > 0.45 and after.length() < before.length(), "a revealed wisp loses its line")
		pairs_of(m).touch("light", "flash", p.pos)
		t.check(p.vel.is_equal_approx(after), "the same wisp cannot be steered again")
	await Kit.close(self, m)


func test_lights_recover_after_overlapping_gusts_and_expiry() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var pos := m.wizard(0).f.torso.global_position
	var lit := _lamp(m, pos, "Lantern")
	var off := _lamp(m, pos, "ColdSconce")
	off.visible = false
	var c := await cast_pair(m, BOOK.snuffer, "nova", pos)
	if t.check(is_instance_valid(c) and await until(20, func(): return not lit.visible), "the nova darkens a real light"):
		# A separate owner holds the same fixture while the first cast
		# retires. The map's flicker must keep its latest energy.
		t.check(Fixtures.claim(lit, get_instance_id(), m.court), "another pocket covers it")
		lit.light_energy = 0.73
		c.retire()
		t.check(not lit.visible, "the older cast cannot undo its neighbour")
		Fixtures.release(lit, get_instance_id())
		t.check(lit.visible and is_equal_approx(lit.light_energy, 0.73) and not lit.has_meta(Fixtures.KEY), "latest energy and no lingering owner")
		t.check(not off.visible and not off.has_meta(Fixtures.KEY), "never relight an unlit lamp")
		await Kit.steps(self, HZ)
		var last := await cast_pair(m, BOOK.snuffer, "nova", pos)
		if t.check(is_instance_valid(last) and await until(20, func(): return not lit.visible), "a fresh pocket"):
			t.check(await until(4 * HZ, func(): return lit.visible), "the shadow fades by itself")
			t.check(not lit.has_meta(Fixtures.KEY) and not off.visible, "automatic expiry leaves no state")
	await Kit.close(self, m)


func test_imbue_snuffs_a_real_burn_but_does_not_wash_off_acid() -> void:
	var m := await lab_match(BOOK.snuffer)
	await lane(m, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.snuffer, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if t.check(is_instance_valid(c) and c.coat > 0.0, "a live dark mantle"):
		var p := f.torso
		var acid := Fire.add_spot(p, "acid", 2.0, p.global_position)
		Fire.add_spot(p, "fire", 2.0, p.global_position)
		t.check(not acid.is_empty() and Fire.is_burning(f), "two different active reactions")
		t.check(await until(30, func(): return not Fire.is_burning(f)), "the mantle dispels the flame")
		t.check(p.spots.has(acid) and acid.t > 0.0, "the dry gust cannot dissolve acid")
	await Kit.close(self, m)
