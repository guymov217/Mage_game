extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DF.
const BATCH_DF := ["blood_wells", "pooling", "ruby", "bloodstone", "red_springs", "risen_pool"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DF)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DF)


var _needs_implement := false


func _pair_match(id: String) -> DuelMatch:
	_needs_implement = id in ["red_springs","risen_pool"]
	return await super(id)


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	await super(m,gap,z)
	if _needs_implement:
		var body := _approach_stock(m.court,foot_of(m.wizard(0).f),Vector3.RIGHT)
		await Kit.steps(self,2)
		t.check(is_instance_valid(body) and not body.broken,"real loose wood before the first stroke")
