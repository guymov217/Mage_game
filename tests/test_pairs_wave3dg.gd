extends "res://tests/vein_draw_kit.gd"
## Paid first drawings and in-world wall silhouettes, DG.
const BATCH_DG := ["wound_draw", "blood_bid", "heavy_gourd", "vine_curtain", "light_hide", "rawhide"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DG)


func test_wall_outlines_at_twelve_metres() -> void:
	_wall_deal = true
	await distinct_walls(BATCH_DG)
	_wall_deal = false


var _wall_deal := false


func _pair_match(id: String) -> DuelMatch:
	if _wall_deal and id in ["wound_draw","blood_bid"]:
		var key: String = "blood+chaos" if id=="wound_draw" else "chaos+blood"
		return await duel({"seed":vein_seed(key,"metal","wall")})
	return await super(id)
