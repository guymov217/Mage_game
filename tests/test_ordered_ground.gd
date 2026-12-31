extends "res://tests/duel_a_kit.gd"
## Aligned with test_school_floor: paid, recognized gestures, live player bodies.
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Ground := preload("res://scripts/duel/ordered_ground.gd")


func test_order_scope_and_bounded_budget() -> void:
	var keys := []
	for a: String in GlyphShapes.all_symbols():
		for b: String in GlyphShapes.all_symbols():
			var k := Ground.pattern(GlyphBank.school_of(a), GlyphBank.school_of(b))
			if k != "":
				keys.append(a + "+" + b + "=" + k)
	keys.sort()
	t.eq(keys, ["X+omega=counterweight", "omega+X=carousel"], "only the deliberate pair")
	var cfg: Dictionary = Tuning.value("lab.ordered_ground")
	var arc := deg_to_rad(float(cfg.arc_deg))
	t.check(cfg.budget_k * (1.0 + cfg.tangent_k * arc) <= 1.0, "integrated orbit fits one budget")
	t.check(cfg.torque_k + cfg.press_k <= 1.0, "maximal limb impulse fits one budget")
	t.check(cfg.turn_s < Tuning.f("defense.cc_immunity_s"), "shorter than immunity")


func test_readable_shapes_and_bounded_pool() -> void:
	var counts := []
	for orbit: bool in [true, false]:
		var art := Ground.Art.new()
		art.setup(orbit, 0.7, Vector3.FORWARD, false)
		art.draw_beat(0.8, -0.1, 0.34)
		counts.append(art.used)
		t.check(art.visible and art.used > 0 and art.used < Ground.Art.CAP, "no clipping in the warning")
		t.eq(art.multimesh.visible_instance_count, art.used, "one batch")
		art.draw_beat(1.0, 0.5, 0.34)
		t.check(not art.visible, "spent field disappears")
		art.free()
	t.check(counts[0] != counts[1], "opposite orders have different sculptures")


## A drawn pair of these two schools is the Flip Drop or the Carousel now (scripts/duel/pairs): the ordered ground never answers it.
func test_live_floor_forms_are_the_flip_drop_and_the_carousel() -> void:
	var lab: Node = Takeover.with(self, t)
	for form: String in ["raise", "rune"]:
		var press: Dictionary = await lab.owned("flip_drop", form, func(told: Dictionary) -> bool: return told.has("pressed"))
		t.check(not press.is_empty() and press.hits == 1, "one press from above, " + form)
		var ride: Dictionary = await lab.owned("carousel", form, func(told: Dictionary) -> bool: return told.has("orbit"))
		t.check(not ride.is_empty() and ride.side > 0.05, "the well swings him round, " + form)
	lab.queue_free()
