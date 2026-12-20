extends Node
## Mixed bolts drawn at 12 m. Replay the physical sweep, Ward and hit pipeline,
## including a defender just inside a cone and the optical effect of steam.

const Strokes := preload("res://tests/test_spell_look_wired.gd")
var t


func _yard() -> Dictionary:
	var kit := Strokes.new()
	add_child(kit)
	kit.t = t
	var c := kit._duel_yard()
	DuelSpells.attach(c)
	await kit._steps(60)
	return {"kit":kit, "court":c, "foe":c.wizards[1]}


func _done(yard: Dictionary) -> void:
	DuelWard.remove_hooks()
	yard.court.queue_free()
	Physique.forced = ""
	await yard.kit._steps(4)
	yard.kit.queue_free()


func _raise(yard: Dictionary) -> DuelWard:
	var ward := DuelWard.attach(yard.foe, null, null)
	ward.fx_on = false
	ward.press(true)
	await yard.kit._steps(2)
	t.check(ward.up, "raised the Ward")
	return ward


func _bolt(yard: Dictionary, recipe: Array, offset := 0.0) -> Variant:
	var label := "%s + %s" % recipe
	var c: Courtyard = yard.court
	var kit: Strokes = yard.kit
	var aim: Vector3 = yard.foe.f.torso.global_position + Vector3.RIGHT * offset
	var drawn := StrokeSynth.new(2).draw({"symbols": [Strokes.SYMBOL[recipe[0]], Strokes.SYMBOL[recipe[1]]],
		"ending": "bolt", "noise": 0.25, "size": 0.23, "speed": 1.2, "comma_s": 0.55,
		"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var n0 := Strokes._fresh_log()
	var spec := await kit._play_stroke(c.caster, c.casting, drawn, aim, c.wizards[0])
	t.check(spec != null and [spec.subject, spec.payload] == recipe, label + " recognized")
	await kit._steps(4)
	var played := Strokes._since(n0, "bolt")
	if t.check(played.size() == 1 and is_instance_valid(played[0].fx), label + " one Bolt"):
		return played[0].fx.get_meta("mixed_cast", null)
	return null


func test_mixed_bolt_breaks_the_pane_without_leaking_the_reaction() -> void:
	for recipe: Array in [["fire", "water"], ["water", "earth"]]:
		var label := "%s + %s" % recipe
		var yard := await _yard()
		var foe: Wizard = yard.foe
		var ward := await _raise(yard)
		# Leave one point on a cracked pane before drawing the mixed Bolt.
		DuelWard.take(foe.f, ward.hp - 1.0, foe.f.torso.global_position, "earth")
		var hits := []
		foe.f.hit_taken.connect(func(_f: Fighter, res: Dictionary): hits.append(res))
		var mix: Variant = await _bolt(yard, recipe)
		await yard.kit._steps(144)
		t.check(ward.strikes.size() == 2 and ward.strikes.back().broke and not ward.up,
			label + " charged one physical interception and broke the pane")
		t.check(hits.is_empty(), label + " no body hit behind a breaking pane")
		if t.check(is_instance_valid(mix), label + " real reaction"):
			var id := foe.f.get_instance_id()
			t.check(mix.blocked.has(id) and not mix.touched.has(id) and not mix.controlled.has(id),
				label + " Ward stopped the reaction and any control")
			t.check(mix.record.is_empty(), label + " no second impact")
		await _done(yard)


func test_cone_edge_uses_the_emitter_for_ward_coverage() -> void:
	var yard := await _yard()
	var ward := await _raise(yard)
	var f: Fighter = yard.foe.f
	var mix: Variant = await _bolt(yard, ["air", "ice"], 2.0)
	await yard.kit._steps(144)
	if t.check(is_instance_valid(mix) and mix.kind == "snow_gust", "a physical cone"):
		t.check(mix.blocked.has(f.get_instance_id()) and ward.strikes.size() == 1,
			"the Ward faces the caster while the centre of the cone passes beside the defender")
		t.check(mix.controlled.is_empty() and f.slow_timer <= 0.0, "the blocked cone cannot slow")
	await _done(yard)


func test_control_immunity_covers_both_the_tip_and_edge_of_a_cold_gust() -> void:
	for offset: float in [0.0, 2.0]:
		var yard := await _yard()
		var f: Fighter = yard.foe.f
		var hits: Array[HitEvent] = []
		yard.court.hits.landed.connect(func(ev: HitEvent, target: Fighter, _p: VoxelPart, _res: Dictionary):
			if target == f:
				hits.append(ev))
		var mix: Variant = await _bolt(yard, ["air", "ice"], offset)
		t.check(RuneTrap.claim_control(f, 2.0), "reserved control before contact")
		await yard.kit._steps(144)
		if t.check(is_instance_valid(mix) and mix.kind == "snow_gust", "a physical cold cone"):
			t.check(mix.controlled.is_empty() and hits.size() == 1, "the physical hit survives immunity")
			if hits.size() == 1:
				t.eq(hits[0].has_meta("mix"), offset == 0.0, "tip and edge take distinct hit paths")
				t.check(mix.heat < 0.0 and hits[0].heat == 0.0, "no default cold hit bypasses immunity")
				t.check(f.slow_timer <= 0.0, "the defender remains mobile")
		await _done(yard)


# Capture the actual raster even with the headless rendering driver.
class SteamRaster extends VoxelShape:
	var cubes := []

	func set_cubes(cells: Array) -> void:
		cubes = cells


func test_steam_lane_sight_and_picture_lift_together() -> void:
	var yard := await _yard()
	var mix: Variant = await _bolt(yard, ["water", "fire"])
	await yard.kit._steps(115)
	if t.check(is_instance_valid(mix) and mix.kind == "steam_lane", "water then fire draws steam"):
		var lanes: Array = mix.active.filter(func(v): return v.shape == "corridor")
		if t.check(lanes.size() == 1, "one airborne strip"):
			var lane: Dictionary = lanes[0]
			var raster := SteamRaster.new()
			lane.look = raster
			mix._process(1.0 / 120.0)
			var mid: Vector3 = (lane.at + lane.to) * 0.5
			var side := Vector3.RIGHT * 2.0
			var cfg: Dictionary = mix.cfg
			var rise := (float(mix.age) - float(lane.born) - float(cfg.steam_rise_delay_s)) * float(cfg.steam_bottom_mps)
			var fog := mid + Vector3.UP * rise
			t.check(not mix.obscures(mid - side, mid + side), "the original lane has cleared")
			t.check(mix.obscures(fog - side, fog + side), "the raised strip still blocks vision")
			if t.check(not raster.cubes.is_empty(), "visible billows"):
				var first: Vector3 = raster.cubes[0][0]
				t.check(absf(first.y - rise) < float(lane.radius) * 0.3,
					"the first visible billow uses the same height as the sight test")
			raster.free()
			lane.erase("look")
	await _done(yard)
