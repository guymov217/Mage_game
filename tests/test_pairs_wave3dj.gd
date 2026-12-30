extends "res://tests/brass_draw_kit.gd"
## Paid first drawings and in-world wall silhouettes, DJ.
const BATCH_DJ := ["volatile", "patchwork", "lucky_prop", "spinning_prop", "carousel", "flip_drop"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DJ)


func test_wall_outlines_at_twelve_metres() -> void:
	_wall_deal = true
	await distinct_walls(BATCH_DJ)
	_wall_deal = false


var _wall_deal := false
var _wall_id := ""


func _pair_match(id: String) -> DuelMatch:
	_wall_id = id
	if _wall_deal:
		if id=="volatile":
			return await duel({"seed":brass_seed("alchemy+chaos","water","wall")})
		if id=="patchwork":
			return await duel({"seed":brass_seed("chaos+alchemy","water","wall")})

	return await super(id)


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	var furnishing := _wall_deal and _wall_id in ["lucky_prop", "spinning_prop"]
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
		prop_draw_seed(m,"animation+chaos" if _wall_id=="lucky_prop" else "chaos+animation","arcane" if _wall_id=="lucky_prop" else "fire","wall")


const Draw := preload("res://scripts/duel/pairs/prop_draw_lots.gd")


func prop_draw_seed(m: DuelMatch,key: String,id: String,form := "bolt",seat := 0,wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var f := m.wizard(seat).f
	var mask := Draw.availability(home,f)
	var deck := Draw.pool(Pairs.table(),form,first,mask,Draw.RoomSeats.summon_space(home,f),false,Draw.can_pay(f))
	if not t.check(id in deck,"fixture supports "+id):
		return
	for seed_value in range(1,55001):
		var card := Draw.draw(deck,cfg,home.serial+1,seed_value,first)
		if card.id==id and (not wrong or card.hint!=id):
			m.opts["seed"] = seed_value
			return
	t.check(false,"a deterministic room seed selects the registered order")
