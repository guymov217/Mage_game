extends "res://tests/pair_robe_kit.gd"
const BATCH := ["mirror_rink"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("mirror_rink")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.mirror_rink)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_facing_up_still_skates_and_jump_releases_only_the_step() -> void:
	var m := await duel()
	await lane(m,5.75)
	var f := m.wizard(1).f
	var w := m.wizard(1)
	var c := await cast_pair(m,BOOK.mirror_rink,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before,"a real paid mirror blade"):
		var events: Dictionary = c.told
		aim_at(m,m.wizard(0).f.head.global_position + UP*1.1,1)
		if t.check(await until(HZ,func(): return events.has("skating")), "ground contact alone starts the reverse glide"):
			t.check(events.has("stab") and not c.ice.under(f).is_empty() and f.has_meta(&"pair_ice"), "the cold plug and the actual soles")
			t.check(float(f.mods.accel) < 0.6 and float(f.mods.accel) > 0.1, "low grip, no root")
			var wish := Vector3(0.31,0.0,0.62)
			w.move_world = wish
			var wrong := w.drive_input()
			w.move_world = Vector3.ZERO
			t.check(w.jump(), "jump is still available on the rink")
			if t.check(await until(HZ/2,func(): return f.in_air()), "a real jump broke contact"):
				await Kit.steps(self,2)
				t.check(not f.has_meta(&"psychic_step") and not f.has_meta(&"pair_ice") and c.echoes.is_empty(),"ice and mind end on leaving")
				w.move_world = wish
				var right := w.drive_input()
				w.move_world = Vector3.ZERO
				var a := Vector2(wrong.mx,wrong.mz)
				t.check(a.length() > 0.4 and a.is_equal_approx(-Vector2(right.mx,right.mz)), "the same movement request reversed only on contact")
				await Kit.steps(self,HZ)
				t.check(not f.has_meta(&"psychic_step") and c._used.size() == 1, "one claim despite returning to the ice")
	await Kit.close(self,m)


func test_light_leaves_real_slick_ice_and_fire_removes_it() -> void:
	var m := await duel()
	await lane(m,5.7)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.mirror_rink,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"a paid skating shot"):
		var events: Dictionary = c.told
		if t.check(await until(HZ,func(): return events.has("skating")), "on the rink"):
			pairs_of(m).touch("light","flash",f.head.global_position)
			t.check(not f.has_meta(&"psychic_step") and events.has("clarity") and f.has_meta(&"pair_ice"), "light clears the mind while ice stays slippery")
			pairs_of(m).touch("fire","burn",foot_of(f))
			await Kit.steps(self,4)
			t.check(events.has("melted") and not f.has_meta(&"pair_ice") and is_equal_approx(float(f.mods.accel),1.0), "heat gives the soles their grip back")
			await Kit.steps(self,18)
			t.check(not f.has_meta(&"psychic_step") and not f.has_meta(&"pair_ice"), "pending growth cannot refill a melted hole")
	await Kit.close(self,m)


func test_fire_intercepts_a_real_ice_dart() -> void:
	var m := await duel()
	await lane(m,6.9)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK.mirror_rink,"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(),"one moving dart"):
		var events: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(p.g == 0.0 and p.kind == "stab" and p.heat < 0.0 and is_equal_approx(p.mass_kg,0.4),"fast straight cold shard")
		pairs_of(m).touch("fire","burn",p.pos)
		t.check(events.has("melted_shot") and not p.in_flight(), "heat takes the actual dart")
		await Kit.steps(self,HZ)
		t.check(not events.has("patch") and not events.has("paid_off"), "no invisible impact")
	await Kit.close(self,m)


func test_a_real_wall_loses_its_solid_middle_and_local_strip_to_fire() -> void:
	var m := await duel()
	await lane(m,7.0)
	var centre := foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.0
	var c := await cast_pair(m,BOOK.mirror_rink,"wall",centre)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before,"a paid skating wall"):
		await Kit.steps(self,HZ/2)
		if t.check(is_instance_valid(c) and c.bank.panels.size() >= 4,"a physical multi-panel bank"):
			var n: int = c.bank.panels.size()
			var pane: Dictionary = c.bank.panels[n/2]
			var edge: Vector3 = pane.base + c.flat_aim()*0.43
			t.check(c.ice.has(edge) and pane.body.collision_layer != 0,"real footing and a solid barrier")
			pairs_of(m).touch("fire","burn",pane.base + UP * 0.21)
			t.check(c.bank.panels.size() < n and pane.body.collision_layer == 0 and c.told.has("gap"), "the wall loses real collision through the gap")
			t.check(not c.ice.has(edge) and not c.ice.cells.is_empty(), "just the heated patch melts")
	await Kit.close(self,m)
