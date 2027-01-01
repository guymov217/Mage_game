extends "res://tests/travel_kit.gd"

var _bench_wave_id := ""


func _bench_needed() -> bool:
	return _bench_wave_id in ["giant_prop","marching_prop"]


func _pair_match(id: String) -> DuelMatch:
	_bench_wave_id=id
	return await super(id)


func lane(m: DuelMatch, gap := 10.0, z := 2.6) -> void:
	await super(m,gap,z)
	if _bench_needed():
		await _bench_stock(m.court,m.wizard(0).f,m.wizard(1).f.torso.global_position)


func rival_casts(m: DuelMatch, symbols: Array, form := "bolt", limb := "", size := 0.23) -> Node:
	if _bench_needed():
		await _bench_stock(m.court,m.wizard(1).f,m.wizard(0).f.torso.global_position)
	return await super(m,symbols,form,limb,size)


func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	if _bench_needed():
		await _bench_stock(d.yard,d.wizard.f,a.pos())
	return await super(d,a,symbols,form)


func coat_in_room(d: CreatureDirector, a: Creature, symbols: Array, first_tick := false) -> Node:
	if _bench_needed():
		await _bench_stock(d.yard,d.wizard.f,a.pos())
	return await super(d,a,symbols,first_tick)
