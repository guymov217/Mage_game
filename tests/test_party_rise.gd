extends "res://tests/duel_a_kit.gd"
## A man an aimed throw put down is never caught half risen (PartyRise): thrown against the courtyard's back wall and its
## benches, by either boot, he stood leant over for 3 to 6 s in one throw of four: his own forearm behind his back, or the
## bench over him, held him there. The throws are the ones that did it.
const Grip := preload("res://tests/grip_part_kit.gd")
const Kit := Grip.Kit
const Rise := preload("res://scripts/duel/party_rise.gd")
const COURT := {"mode": "bot", "dedicated": false, "clear_lane": false, "foe": "dummy", "arena": "courtyard", "headless": true, "round_s": 90.0, "final_test_at_s": 89.0, "first_matches": false}


func test_thrown_at_the_wall_he_is_soon_on_his_feet() -> void:
	var late := []
	var met := 0
	for th: Array in [[1, "shinR"], [2, "shinR"], [4, "shinL"], [5, "shinR"], [6, "shinR"], [7, "shinL"], [7, "shinR"], [8, "shinR"]]:
		var r := await _wall(th[0], th[1])
		print("   ", th, " ", r)
		if r.struck == "":
			continue   # (the bolt went by him)
		met += 1
		if not t.check(float(r.rise) > 0.0 and float(r.stand) > 0.0, "%s: he gets up" % [th]):
			continue
		t.check(float(r.stand) <= 5.4, "%s: from the grip to his feet %.2f s" % [th, r.stand])
		if float(r.stand) - float(r.rise) > Grip.UP_S:
			late.append("%s %.2f" % [th, float(r.stand) - float(r.rise)])
		t.check(int(r.apart) == 0, "%s: standing, his arms meet his trunk again" % [th])
	t.check(met >= 6, "%d of 8 throws took him" % met)
	t.check(late.size() <= 1, "from the first move to rise to his feet within %.1f s, but for %s" % [Grip.UP_S, late])


func _wall(sd: int, part: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 31 + part.hash() % 1000
	var m := await Grip.open(self, COURT.merged({"seed": sd}))
	m.inputs[0].human = false
	for i in 2:
		rng.randf()   # (the same places as the probe that found them)
	var him := Vector3(rng.randf_range(-3.0, 3.0), 0, -6.6)
	var f := m.wizard(1).f
	var before: int = _apart(f)
	var goal := him + Vector3(rng.randf_range(-1, 1), 0.8, -3)
	var out := {"rise": -1.0, "stand": -1.0, "apart": -1}
	var way := goal - (him + Vector3(0.6, 1.5, 3.4))
	var turn := atan2(way.x, way.z) - atan2(-0.6, -3.4)
	var r: Dictionary = await Grip.toss(self, m, part, him + Vector3(0.6, 0, 3.4), him, turn)
	out.struck = r.struck
	if r.has("rise") and int(r.stand) > 0:
		out.rise = int(r.rise) / 120.0
		out.stand = int(r.stand) / 120.0
		await Kit.steps(self, 60)
		for k in 90:   # (a hand that is behind his back now passes his trunk for 0.6 s at the most: Fighter._unwedge)
			if _apart(f) == before:
				break
			await Kit.steps(self, 1)
		out.apart = _apart(f) - before if f.state == "stand" else -1
	await Kit.close(self, m)
	return out


## How many pairs of an arm and his own trunk or head do not touch.
func _apart(f: Fighter) -> int:
	var n := 0
	for a: String in ["forearmL", "forearmR"]:
		for b: String in ["torso", "head"]:
			n += int(f.by_name[b] in f.by_name[a].get_collision_exceptions())
	return n


func test_under_a_bench_he_creeps_out_first() -> void:
	var m := await Grip.open(self, COURT)
	var f := m.wizard(1).f
	var shelf := StaticBody3D.new()
	shelf.collision_layer = VoxelPart.LAYER_WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.2, 0.9)
	cs.shape = box
	shelf.add_child(cs)
	m.court.add_child(shelf)
	f.teleport(Vector3(1.4, 0, -4.75), true)
	f.fall(0.7, true)
	await Kit.steps(self, 70)
	var at := f.torso.global_position
	shelf.global_position = Vector3(at.x, 0.95, at.z)
	var rise := Rise.new(f)
	m.court.knock.risers[f.get_instance_id()] = rise
	var n := 0
	while f.state != "stand" and n < 600:
		await Kit.steps(self, 1)
		n += 1
	t.check(rise.crept > 0.05, "he crept %.2f s" % rise.crept)
	t.check(f.state == "stand" and n <= 330, "and stands after %.2f s" % (n / 120.0))
	t.check(f.torso.global_position.slide(Vector3.UP).distance_to(at.slide(Vector3.UP)) > 0.3, "clear of it")
	await Kit.close(self, m)


func test_only_an_aimed_throw_of_a_social_room_is_followed() -> void:
	var m := await Grip.open(self, {"party": false, "ranked": true})
	var seen := [0]
	var r: Dictionary = await Grip.toss(self, m, "torso", Grip.ME, Grip.HIM, 0.0, func(_f: Fighter, _i: int, k: Knockback) -> void: seen[0] += k.risers.size())
	t.check(int(r.hold) > 0 and seen[0] == 0, "a ranked grip threw him (%s) and he got up as he always did" % [r.stand])
	await Kit.close(self, m)
