extends "res://tests/duel_a_kit.gd"
const Takeover := preload("res://tests/lab_pair_kit.gd")
const Flight := preload("res://scripts/duel/paper_birds.gd")


func test_only_two_orders_have_a_paper_flight() -> void:
	var keys := []
	for one: String in GlyphShapes.all_symbols():
		for two: String in GlyphShapes.all_symbols():
			if Flight.accepts(GlyphBank.school_of(one), GlyphBank.school_of(two), 1.0):
				keys.append(one + "+" + two)
	keys.sort()
	t.eq(keys, ["claws+spiral", "spiral+claws"], "only two physical studies")
	t.check(not Flight.accepts("beasts", "air", NAN) and not Flight.accepts("air", "beasts", 0.0), "finite paid power")


func test_warning_and_model_are_a_single_paper_mesh() -> void:
	var counts := []
	for dive: bool in [true, false]:
		var art := Flight.Art.new()
		art.setup(dive, Vector3.FORWARD, 1.1, 0.48, dive)
		art.pose(Vector3.UP * 1.4, 0.75, 0.0, 0.0)
		counts.append(art.facets)
		t.check(art.visible and art.facets > 30 and art.facets < 64, "bounded folded warning")
		t.eq(art.mesh.get_surface_count(), 1, "one surface")
		art.pose(Vector3.UP, 1.0, 1.0, 1.0)
		t.check(not art.visible, "fades out")
		art.free()
	t.check(counts[0] != counts[1], "different wings and footprints")


## A drawn pair of these two schools is the crane's Stoop or the Gull now (scripts/duel/pairs): the paper birds never answer it.
func test_live_raises_and_bolts_are_the_crane_and_the_gull() -> void:
	var lab: Node = Takeover.with(self, t)
	for form: String in ["raise", "bolt"]:
		var crane: Dictionary = await lab.owned("stoop", form, func(told: Dictionary) -> bool: return told.has("beak") and told.has("downwind"), 6.2, Vector3.ZERO, 5.0)     # (open sky: beside the column the crane has no dive)
		if t.check(not crane.is_empty() and crane.told.has("downwind"), "the crane strikes from above"):
			t.check((crane.told.downwind as Vector3).y < 0.0 and crane.hits == 1, "one blow, downwards")
		var gull: Dictionary = await lab.owned("gull", form, func(told: Dictionary) -> bool: return told.has("front") and told.has("pressure"))
		if not gull.is_empty():
			t.check(gull.side > 0.02 and gull.hits > 0, "the gull's gust moves him")
	lab.queue_free()
