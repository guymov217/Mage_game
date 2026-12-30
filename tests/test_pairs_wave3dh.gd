extends "res://tests/bloom_draw_kit.gd"
## Paid first drawings and in-world wall silhouettes, DH.
const BATCH_DH := ["wicker", "green_wood", "late_bloom", "growing_lot", "plumb_drop", "plumb_well"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DH)


func test_wall_outlines_at_twelve_metres() -> void:
	_wall_deal = true
	await distinct_walls(BATCH_DH)
	_wall_deal = false


var _wall_deal := false
var _wall_id := ""


func _pair_match(id: String) -> DuelMatch:
	_wall_id = id
	if _wall_deal:
		if id=="late_bloom":
			return await duel({"seed":bloom_seed("life+chaos","arcane","wall")})
		if id=="growing_lot":
			return await duel({"seed":bloom_seed("chaos+life","water","wall")})

	return await super(id)


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	var furnishing := _wall_deal and _wall_id in ["wicker", "green_wood"]
	await super(m,gap,5.93 if furnishing else z)
	if furnishing:
		for seat in 2:
			var pos := foot_of(m.wizard(seat).f)+Vector3.BACK*1.17
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.43,0.62,0.46)
			var bench := Breakable.make(m.court,"ac_low_wall","wood",pos,0.0,shape,UP*0.36,[],{},false,0.31)
			bench.has_chunk_model = false
			t.check(is_instance_valid(bench) and not bench.broken,"a real wooden bench in the clear lane")
		await Kit.steps(self,2)
