extends Node
## Injuries change the casting, the rows package B adds (docs/DESIGN.md "פציעות משנות את ההטלה"; docs/tech/duel_core.md
## package B), each through real blows on a real wizard body (Fighter.apply_hit, Wrecksmith's damage) in the courtyard:
##   a medium cut on the casting arm (muscle and tendon)  -> a light tremor in the line, like a cracked bone, until it clots
##   a medium cut on a leg                                -> a limp: walk at injury.leg_cut_walk until it clots
##   a leg off (thigh, shin or foot)                      -> he falls and does not rise; he goes on casting from the ground
## (The bone rows - cracked, broken, J to the other hand -, the cut-off hand, both hands, the head blow, bleeding and burning
## are test_ordan_mana's, on the same Caster.) Strokes are DRAWN through CasterInput's virtual controller (press / look /
## unpress) from StrokeSynth's hand model and read by the Recognizer: never a SpellSpec built by hand.

var t

const FRAME := 1.0 / 120.0


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _steps(int(round(s / FRAME)))


func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.casting.show_placeholder = false
	return c


func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DuelWard.remove_hooks()
	c.queue_free()
	Physique.forced = ""
	await _steps(2)


func _gear(c: Courtyard) -> DuelDodge:
	var w := DuelWard.attach(c.wizards[0], c.caster, c.casting.pool)
	w.fx_on = false
	return DuelDodge.attach(c.wizards[0], c.caster)


## An edge across `p` from its outer side, J N s (a blade's cut: Wrecksmith's edge blow).
func _edge(f: Fighter, p: VoxelPart, J: float) -> Dictionary:
	var gt := p.global_transform
	var bx := gt.basis.orthonormalized()
	return f.apply_hit(p, {"impulse": J, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": gt * Vector3(p.half_ext.x, 0.0, 0.0), "dir": -bx.x, "axis": bx.z, "edge": -bx.x, "weapon": true})


## Edge cuts of rising J on `p` until it carries a medium cut (CastBody.medium_cut), short of breaking its bone.
func _medium_cut(w: Wizard, p: VoxelPart) -> bool:
	for J in [8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 22.0]:
		_edge(w.f, p, J)
		await _steps(2)
		if CastBody.medium_cut(w, p.part_name) or p.fractured or p.severed:
			break
		p.hp = 1000.0
	print("   %s: depth %.2f, bleed %.2f, fracture %d" % [p.part_name, float(w.cuts.get(p.part_name, {}).get("depth", 0.0)), p.bleed, p.fracture])
	return CastBody.medium_cut(w, p.part_name)


## Waits up to `max_s` for `cond` to turn true; returns the seconds it took (-1: never).
func _until(cond: Callable, max_s: float) -> float:
	var n := 0
	while not bool(cond.call()) and n < int(max_s / FRAME):
		await get_tree().physics_frame
		n += 1
	return n * FRAME if bool(cond.call()) else -1.0


## A clean player's stroke for `symbol` (StrokeSynth's hand model), drawn through the virtual controller on the physics clock.
func _draw(c: Courtyard, symbol: String, ending: String, seed_v: int) -> void:
	var syn := StrokeSynth.new(seed_v)
	var st := syn.draw({"symbol": symbol, "ending": ending, "noise": 0.4, "size": 0.25, "events": true, "hz": 120,
		"screen": get_viewport().get_visible_rect().size})
	var ci := c.caster
	var h := ci.wand_hand()
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) * FRAME
		while i < st.size() and st.times[i] <= tt:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
		if tt >= end_t and i >= st.size():
			break
	ci.unpress(h)
	await _steps(2)


func test_a_medium_cut_on_the_casting_arm_shakes_the_line_until_it_clots() -> void:
	var c := _court()
	await _steps(60)
	_gear(c)
	var w: Wizard = c.wizards[0]
	var side := w.wand_side()
	var up: VoxelPart = w.f.arm[side].upper
	t.check(CastBody.injury_tremor(w, side) == 0.0, "a sound arm does not shake")
	var cut := await _medium_cut(w, up)
	t.check(cut and not up.fractured and not up.severed, "an edge's medium cut on the casting arm (short of the bone)")
	t.check(CastBody.arm_cut(w, side) and is_equal_approx(CastBody.injury_tremor(w, side), Tuning.f("injury.cracked_tremor_frac")), "it shakes like a cracked bone (%.4f)" % CastBody.injury_tremor(w, side))
	c.casting.pool.focus = Tuning.f("focus.max")
	await _steps(2)
	var want := Tuning.f("injury.cracked_tremor_frac") * (1.0 - Tuning.f("injury.tremor_filter"))
	t.check(c.caster.tremor_frac >= want - 1e-5, "the Caster shakes his line by it (%.4f of the screen, after the filter)" % c.caster.tremor_frac)
	var other := CastBody.other(side)
	t.check(CastBody.injury_tremor(w, other) == 0.0, "the other arm does not shake")
	var clot := await _until(func() -> bool: return not CastBody.arm_cut(w, side), 20.0)
	t.check(clot > 0.5, "until the cut clots (%.1f s)" % clot)
	c.casting.pool.focus = Tuning.f("focus.max")
	await _steps(2)
	t.check(CastBody.injury_tremor(w, side) == 0.0 and c.caster.tremor_frac < want * 0.5, "clotted, the line is steady again (%.4f)" % c.caster.tremor_frac)
	await _done(c)


func test_a_medium_cut_on_a_leg_limps_until_it_clots() -> void:
	var c := _court()
	await _steps(60)
	_gear(c)
	var w: Wizard = c.wizards[0]
	var ci := c.caster
	ci.keys.w = true
	await _steps(4)
	var pace0 := w.move_world.length()
	t.check(is_equal_approx(CastBody.walk_k(w), 1.0) and not ci.walk_mods.has("limp"), "whole legs: no limp (pace %.2f)" % pace0)
	var thigh: VoxelPart = w.f.by_name.thighL
	var cut := await _medium_cut(w, thigh)
	t.check(cut and not thigh.fractured and not thigh.severed, "an edge's medium cut on his thigh")
	await _steps(2)
	t.check(is_equal_approx(CastBody.walk_k(w), Tuning.f("injury.leg_cut_walk")) and is_equal_approx(float(ci.walk_mods.get("limp", 1.0)), Tuning.f("injury.leg_cut_walk")), "he limps: walk x %.2f" % float(ci.walk_mods.get("limp", 1.0)))
	t.check(absf(w.move_world.length() - pace0 * Tuning.f("injury.leg_cut_walk")) < 0.02, "his walk is %.2f of what it was" % (w.move_world.length() / maxf(pace0, 1e-6)))
	var clot := await _until(func() -> bool: return not ci.walk_mods.has("limp"), 25.0)
	t.check(clot > 0.5, "until the cut clots (%.1f s)" % clot)
	await _steps(2)
	t.check(absf(w.move_world.length() - pace0) < 0.02, "then he walks at his pace again")
	ci.keys.w = false
	await _done(c)


func test_a_leg_off_he_falls_for_good_and_casts_from_the_ground() -> void:
	var c := _court()
	await _steps(60)
	_gear(c)
	var w: Wizard = c.wizards[0]
	var f := w.f
	var shin: VoxelPart = f.by_name.shinL
	# two stages: the bone broken first, then the cut through (DESIGN: "כריתה דורשת שני שלבים")
	var k := 0
	while not shin.fractured and k < 10:
		shin.hp = 1000.0
		var gt := shin.global_transform
		var bz := gt.basis.orthonormalized() * Vector3(0, 0, 1)
		f.apply_hit(shin, {"impulse": 34.0, "type": "blunt", "hardness": 0.9, "heavy": 1.0, "point": gt * Vector3(0, 0, shin.half_ext.z), "dir": -bz})
		k += 1
		await _steps(4)
	var j := 0
	while not f.leg_off() and j < 20:
		shin.hp = 1000.0
		_edge(f, shin, 70.0)
		j += 1
		await _steps(4)
	t.check(f.leg_off(), "his leg is off (%d blunt, %d edge blows)" % [k, j])
	t.check(not f.can_stand(), "he cannot stand (sever_rules.legs_drop)")
	var down := await _until(func() -> bool: return f.state == "down", 3.0)
	t.check(down >= 0.0, "he falls (%.2f s)" % down)
	var stayed := true
	for i in int(6.0 / FRAME):
		await get_tree().physics_frame
		if f.state == "stand" or f.state == "rising":
			stayed = false
	t.check(stayed and f.alive, "and does not rise (6 s on the ground, alive)")
	# he goes on casting from the ground: a clean fire glyph drawn through the virtual controller
	c.casting.pool.mana = Tuning.f("mana.max")
	c.casting.pool.focus = Tuning.f("focus.max")
	var n := c.casting.events.size()
	await _draw(c, "M", "burst", 77)
	t.check(c.casting.events.size() == n + 1, "a glyph drawn from the floor still casts")
	if c.casting.events.size() == n + 1:
		var ev: CastEvent = c.casting.last_event
		t.check(ev.spec.subject == "fire", "the fire it drew (%s)" % ev.spec.name)
	# a dash and the Ward need his feet / his stance: no dash on the floor
	t.check(not DuelDodge.of(w).dodge(Vector3.RIGHT), "no dash from the floor")
	await _done(c)
