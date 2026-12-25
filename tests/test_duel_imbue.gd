extends "res://tests/duel_a_kit.gd"
## Release timing and ink go through the live hand and Caster. Body, wand
## and off-hand item use the same visible rim in the trial and courtyard.
const Mantle := preload("res://scripts/ordan/vfx/imbue_fx.gd")


func _cast(c: Courtyard, symbol: String = "M", seed_v := -1) -> SpellSpec:
	var p := stroke(symbol, "imbue", 0.25, 0.12, seed_v)
	var ci := c.caster
	ci.press(ci.wand_hand())
	for i in range(1, p.size()):
		while ci.drawing and ci.stroke_time() < p.times[i]:
			await get_tree().physics_frame
		ci.look(p.points[i] - p.points[i - 1])
	while ci.drawing and ci.stroke_time() < p.released_at:
		await get_tree().physics_frame
	ci.unpress(ci.wand_hand())
	if c.casting.events.is_empty():
		return null
	var spec: SpellSpec = c.casting.events.back().spec
	if not t.check(spec != null and spec.form == "imbue" and not spec.backfire, "returned hook was read on release"):
		return null
	return spec


func _start(c: Courtyard, spec: SpellSpec, mode: String, duration: float = 0.5, look := false) -> Variant:
	var w: Wizard = c.wizards[0]
	var o := SpellPresenter.opts_of(spec, w.tip(), w.tip() + Vector3.FORWARD, {"wizard": w,
		"hold_s": duration, "imbue_spec": spec, "imbue_target": mode, "draw_only": look})
	var fx := Mantle.play(SpellPresenter.director(c), o)
	if is_instance_valid(fx):
		fx.at_release()
	return fx


func test_mantle_collapses_onto_the_robe_and_expires() -> void:
	var c := court()
	await frames(60)
	var spec := await _cast(c)
	if not t.check(spec != null and spec.subject == "fire" and c.casting.charge == null, "fire on release, no second click"):
		done(c)
		return
	var fx: Variant = _start(c, spec, "body", 0.75)
	await frames(30)
	if t.check(is_instance_valid(fx), "body effect alive"):
		t.eq(fx.form, "imbue", "its own form")
		t.check(fx.shape.count > 0 and not fx.glyph.is_empty() and not fx.body_rim.is_empty(), "visible coating attached")
		t.check(fx.contact_origin().distance_to(c.wizards[0].f.torso.global_position) < 0.1, "centred on the body")
		t.check(fx.get_meta("coating").contacts == 0, "no invented ranged hit")
	await frames(85)
	t.check(not c.wizards[0].has_meta(Mantle.OWNER), "time limit removes the layer")
	t.check(not is_instance_valid(fx) or fx.done, "visual lifetime ended")
	done(c)


func test_wand_transfers_heat_once_and_loses_coating_on_drop() -> void:
	var c := court()
	await frames(60)
	var spec := await _cast(c)
	if spec == null:
		done(c)
		return
	var fx: Variant = _start(c, spec, "wand", 1.0)
	await frames(30)
	var w: Wizard = c.wizards[0]
	var foe: Fighter = c.wizards[1].f
	if t.check(is_instance_valid(fx) and fx.item == w.held_wand(), "same actual wand"):
		t.check(fx.body_rim.is_empty() and not fx.item_rim.is_empty(), "wand rim only")
		t.check(fx.contact_origin().distance_to(w.tip()) < 0.01, "reaches live tip")
		var layer: Variant = fx.get_meta("coating")
		var hit := {"attacker": w.f, "char": foe, "p": foe.torso.global_position, "part": foe.torso,
			"att_part": w.f.torso, "dir": Vector3.FORWARD, "J": 8.0}
		Combat.current.hit.emit(hit)
		t.eq(layer.contacts, 0, "an unrelated punch is bare")
		hit.weapon = w.held_wand()
		Combat.current.hit.emit(hit)
		Combat.current.hit.emit(hit)
		t.eq(layer.contacts, 1, "one transfer per contact")
		t.check(float(c.matter.read(foe.torso).heat) > 0.0, "the wand deposits heat on the actual torso")
		var released := w.f.release(w.wand_side())
		t.check(released != null and not fx.attached(), "the released carrier stops glowing")
		await frames(3)
		t.check(not w.has_meta(Mantle.OWNER), "no invisible wand coating")
	done(c)


func test_auto_selects_a_held_item_and_recast_replaces_it() -> void:
	var c := court()
	await frames(60)
	var spec := await _cast(c)
	if spec == null:
		done(c)
		return
	var w: Wizard = c.wizards[0]
	t.check(_start(c, spec, "item") == null, "no held object to charge")
	var rod := Weapon.new()
	c.add_child(rod)
	rod.setup(Wizard.wand_design())
	t.check(w.f.pick_up("L", rod), "left hand takes an ordinary weapon")
	var fx: Variant = _start(c, spec, "auto", 1.0)
	await frames(18)
	if t.check(is_instance_valid(fx) and fx.item == rod and fx.carrier == "item", "offhand object gets the coat"):
		t.check(fx.contact_origin().distance_to(rod.tip_world()) < 0.01, "coating follows object tip")
		var replacement: Variant = _start(c, spec, "body", 1.0)
		t.check(fx.done and not fx.get_meta("coating").active(), "old physical charge stopped immediately")
		t.check(w.get_meta(Mantle.OWNER) == replacement, "recast owns one coat")
	done(c)


func test_seven_idle_patterns_are_bounded_and_draw_only() -> void:
	var c := court()
	await frames(60)
	var spec := await _cast(c)
	if spec == null:
		done(c)
		return
	var w: Wizard = c.wizards[0]
	for school: String in VfxData.arr("vfx.bolt_schools"):
		var fx: Variant = Mantle.play(SpellPresenter.director(c), {"wizard": w,
			"school": school, "from": w.tip(), "to": w.tip() + Vector3.FORWARD, "draw_only": true})
		fx.at_release()
		await frames(36)
		t.check(not fx.has_meta("coating"), school + " leaves trial damage with the executor")
		t.check(fx.peak_shape > 0 and fx.peak_shape <= 300, school + " bounded live rim (%d)" % fx.peak_shape)
		t.check(not fx.item_rim.is_empty() and not fx.body_rim.is_empty(), school + " wand and body both readable")
		fx.finish_now()
	done(c)


func test_unrestricted_draw_enters_the_live_executor_once() -> void:
	var c := court()
	var spells := DuelSpells.attach(c)
	await frames(60)
	var w: Wizard = c.wizards[0]
	var before := c.casting.pool.mana
	var spec := await _cast(c)
	await frames(8)
	if t.check(spec != null and w.has_meta(Mantle.OWNER), "practice accepts the hook"):
		var fx := w.get_meta(Mantle.OWNER) as SpellFx
		t.check(fx != null and fx.has_meta("coating") and not fx.draw_only, "a physical layer and its visual")
		t.eq(spells.casts, 1, "one execution by DuelSpells")
		t.eq(fx.get("carrier"), "body", "default follows both wizard and wand")
		t.eq(fx.get("hold_s"), spec.duration_s, "real grammar duration")
		t.check(before > c.casting.pool.mana, "mana paid at release")
		t.check(c.casting.charge == null and c.solid.live().is_empty(), "no charge, projectile or repeated shot")
	done(c)


func test_ice_cools_and_sheds_one_physical_shard_on_contact() -> void:
	var c := court()
	await frames(60)
	var spec := await _cast(c, "triangle", 1037)   # (a hook the reader knows: about one in five is still read as a Rune, glyph_reading.md)
	if not t.check(spec != null and spec.subject == "ice", "frost hook"):
		done(c)
		return
	var fx: Variant = _start(c, spec, "body", 1.0)
	await frames(22)
	var w: Wizard = c.wizards[0]
	var foe: Fighter = c.wizards[1].f
	var arm: VoxelPart = w.f.by_name.get("forearmL")
	var hit := {"attacker": w.f, "char": foe, "p": foe.torso.global_position, "part": foe.torso,
		"att_part": arm, "dir": Vector3.FORWARD, "J": 8.0}
	Combat.current.hit.emit(hit)
	Combat.current.hit.emit(hit)
	t.check(foe.torso.frozen_until > VoxelPart.clock(), "frost transfers onto the struck part")
	var shards := c.solid.of_cast(fx.id)
	if t.check(shards.size() == 1, "a single shard on physical contact"):
		var shard: Variant = shards.front()
		t.check(shard.mat == "ice_shard" and not shard.can_sever, "physical, non-severing ice")
		t.check(shard.vel.length() > 0.0 and is_zero_approx(shard.vel.dot(hit.dir)), "lateral chip")
	done(c)


func test_practice_item_uses_the_off_hand_and_returns_to_idle_on_drop() -> void:
	var c := Courtyard.open(self, true, true)
	c.caster.frame_clock = true
	var kit: Variant = preload("res://scripts/ordan/spell_practice.gd").attach(c)
	DuelSpells.attach(c)
	await frames(60)
	var w: Wizard = c.wizards[0]
	kit._set_target(2)
	await frames(24)
	t.eq(w._stance.off.y, Tuning.f("wizard.stance_main_y"), "loaded hand held clear of the floor")
	var spec := await _cast(c)
	await frames(8)
	if t.check(spec != null and w.has_meta(Mantle.OWNER), "practice accepted the item hook"):
		var fx: Variant = w.get_meta(Mantle.OWNER)
		t.check(fx.carrier == "item" and fx.item == kit.club, "left-hand club has the live coating")
		t.check(w.f.release("L") == kit.club, "release the actual carrier")
		await frames(5)
		t.check(not w.has_meta(Mantle.OWNER), "coating gone after release")
		t.eq(w._stance.off.y, Tuning.f("wizard.stance_off_y"), "relaxed empty hand")
	done(c)
