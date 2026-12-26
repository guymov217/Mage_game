extends "res://tests/duel_a_kit.gd"
## Drive the normal draw/aim path without a hit or placeholder. Then check
## the guest's authoritative notice after both players' seats have been bound.


func test_readout_follows_the_local_wand_before_contact() -> void:
	var c := court()
	await frames(60)
	var hud := c.hud
	var line := hud.readout
	t.check(not line.visible and not hud.visible_elements().has("cast"), "nothing at rest")
	for ending: String in ["bolt", "beam"]:
		await charge_bolt(c, ending)
		if not t.check(c.casting.charge != null, "drawn %s is ready" % ending):
			done(c)
			return
		var ev: CastEvent = c.casting.charge.ev
		t.check(line.visible and line.stage == "ready" and line.form == ending, "ready is not fired")
		t.check(line.title == Loc.t("Fire"), "shows the school while aiming")
		var label := "Ray" if ending == "beam" and Loc.code() == "en" else Loc.t(ending.capitalize())
		t.check(line._prefix.contains(label), "explicit ending " + label)
		c.caster.press(R)
		await frames(1)
		t.check(line.stage == "fired" and line.form == ending, "released " + ending)
		t.check(not ev.name_local.is_empty() and line.title == ev.name_local, "real name without waiting for contact")
		t.check(hud.visible_elements().has("cast") and not line.get_rect().intersects(hud.rects().mana), "above mana")
		if ending == "beam":
			line.tick(5.0)
			t.check(line.visible, "held Ray remains legible")
		c.caster.unpress(R)
		await frames(40)
	await charge_bolt(c, "burst")
	t.check(line.stage == "fired" and line.form == "burst" and c.casting.charge == null, "instant Burst")
	line.tick(5.0)
	t.check(not line.visible and not hud.rects().has("cast"), "expires without a new stroke")
	await frames(40)
	await charge_bolt(c)
	c.casting.drop_charge("fizzled")
	t.check(line.visible and line.stage == "failed" and line.title.is_empty(), "a lost charge cannot look fired")
	await frames(40)
	c.caster.press(R)
	c.caster.cancel("button")
	t.eq(line.stage, "cancelled", "no stale attack on cancel")
	done(c)


func test_guest_sees_every_confirmed_cast_and_only_its_own() -> void:
	var m := DuelMatch.start(self, {"mode": "net", "foe": "dummy", "headless": true, "seed": 441, "local_slot": 1})
	m.inputs[0].frame_clock = true
	m._fight()
	await frames(36)
	var hud := m.court.hud
	var line := hud.readout
	var guest: Caster = m.casters[1]
	var mana := guest.pool.mana
	await charge_bolt(m.court)
	if not t.check(m.casters[0].charge != null, "opposing wand charged"):
		m.queue_free()
		await frames(3)
		return
	t.check(not line.visible, "slot zero charge stays private")
	var ev: CastEvent = m.casters[0].charge.ev
	var wire := OrdanHud.duel_notice(ev)
	await tap(m.court)
	t.check(not line.visible, "slot zero cast stays private")
	hud.apply_notice({"school": "fire"})
	t.check(not line.visible, "malformed data ignored")
	guest.language = "de"
	for i in Tuning.i("hud.name_teach_casts") + 2:
		hud.apply_notice(wire)
		t.check(line.visible and line.stage == "fired" and line.form == "bolt", "confirmed Bolt %d" % i)
		t.eq(line.title, SpellNames.of(ev.spec, "de"), "guest's localized name")
		hud.tick(float(Tuning.arr("hud.caption_s")[0])+0.02)
		t.check(not hud.caption.visible or hud.caption_text()!=line.title,"only one copy of the spell name")
		line.tick(5.0)
	t.check(hud._pending_caption.is_empty(), "teaching cap still respected")
	# Composition can stabilize an Arcane backfire into a weak spell.
	var stabilized := CastEvent.new()
	stabilized.spec = SpellSpec.new()
	stabilized.spec.subject = "fire"
	stabilized.spec.payload = "arcane"
	stabilized.spec.form = "bolt"
	stabilized.spec.quality = RecognitionResult.Quality.CRUMBLE
	stabilized.result = RecognitionResult.new()
	stabilized.result.quality = RecognitionResult.Quality.BACKFIRE
	wire = OrdanHud.duel_notice(stabilized)
	hud.apply_notice(wire)
	t.check(line.stage == "weak" and line.form == "bolt", "a weak release is identified")
	wire.form = "burst"
	wire.quality = RecognitionResult.Quality.BACKFIRE
	hud.apply_notice(wire)
	t.check(line.stage == "backfire" and line.form == "burst", "backfire differs from a clean Burst")
	hud.apply_notice({"refused": true})
	t.check(line.stage == "failed" and line.form.is_empty() and hud.caption_kind == "refused", "refusal supersedes previous name")
	t.check(hud._pending_caption.is_empty(), "a delayed name cannot overwrite a refusal")
	t.check(guest.events.is_empty() and guest.pool.mana == mana, "a label cannot fire or spend again")
	hud._on_phase("over", 1)
	t.check(not line.visible, "cleared at round end")
	m.queue_free()
	await frames(3)
