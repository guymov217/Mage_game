extends "res://tests/duel_a_kit.gd"
## The hat takes its time (docs/plans/fun_plan_he.md J8; WizardHat._air, party.fun slow_hat): in a social room a thrown
## man's hat rocks down through the air and settles after he does, never for long, never twice the same way; a blast takes
## a lying hat up again. It weighs nothing on the fight: his body and the log are the same with it on and off.
const Grip := preload("res://tests/grip_part_kit.gd")
const Kit := Grip.Kit
const SEEDS := 20


func test_the_hat_is_the_last_to_land() -> void:
	var after := 0
	var places := []
	var ways := []
	var turns := 0
	var worst := 0.0
	for sd in range(1, SEEDS + 1):
		var r: Dictionary = await Grip.hat_fall(self, sd)
		print("   ", sd, ": ", r.row)
		if int(r.flown) < 0:
			continue
		after += int(int(r.hat) > int(r.body))
		turns += int(int(r.turns) > 0)
		worst = maxf(worst, r.hat / 120.0)
		places.append(r.at - r.from)
		ways.append(r.path)
		t.check(int(r.hat) > 0, "%d: it comes to rest" % sd)
		t.check(float(r.getting_up) > 0.0 and float(r.getting_up) <= Grip.UP_S, "%d: and he is on his feet %.2f s after he began to rise" % [sd, r.getting_up])
	t.check(places.size() >= 17 and after >= places.size() - 3, "his hat lands after him in %d of %d (%d hats off)" % [after, SEEDS, places.size()])
	t.check(worst <= 2.5, "never later than %.2f s after the throw" % worst)
	t.check(turns >= places.size() * 0.8, "it swings back on its way in %d" % turns)
	# (Two of twenty may well come to rest in one spot by chance: some 190 pairs. A way down of its own is what is asked: the
	# height, the drift and the tilt it had at the same moments.)
	var same := 0
	for i in ways.size():
		for j in i:
			same += int(_alike(ways[i], ways[j]))
	t.eq(same, 0, "no two come down the same way")


## Whether two hats fell alike: within 3 cm of each other's height and tilted alike the whole way.
func _alike(a: Array, b: Array) -> bool:
	for k in mini(a.size(), b.size()):
		if absf((a[k][1] as Vector3).y - (b[k][1] as Vector3).y) > 0.03 or absf(float(a[k][2]) - float(b[k][2])) > 0.05:
			return false
	return true


func test_a_blast_takes_a_lying_hat_up_again() -> void:
	for on: bool in [true, false]:
		Grip.gag("slow_hat", on)
		var m := await Grip.open(self)
		var hat := m.wizard(1).hat
		hat.fly()
		await Kit.steps(self, 300)
		var from := hat.body_.global_position.y
		var ev := HitEvent.new()
		ev.school = "earth"
		ev.spell_name = "burst"
		ev.caster_id = 0
		ev.point = hat.body_.global_transform * hat._middle + Vector3(0.4, -0.05, 0.2)
		ev.radius_m = 3.0
		ev.mass_kg = 8.0
		ev.velocity = Vector3.RIGHT * 12.0
		var n := Knockback.blast_loose(ev)
		var top := from
		for i in 60:
			await Kit.steps(self, 1)
			top = maxf(top, hat.body_.global_position.y)
		print("   switch %s: %d loose, the hat up %.2f m" % [on, n, top - from])
		t.check((top - from > 0.15) == on, "up it goes, with the switch only")
		await Kit.close(self, m)
	Grip.gag("slow_hat", true)


## The engine gives no throw twice bit for bit, hat or no hat; so what is asked is that it cannot touch him, and that it is
## in no log and no wound.
func test_it_weighs_nothing_on_the_fight() -> void:
	var m := await Grip.open(self, {"seed": 11})
	var w := m.wizard(1)
	w.hat.fly()
	var clear: Array = w.hat.body_.get_collision_exceptions()
	t.check(w.hat.airy and w.f.parts.all(func(p: VoxelPart) -> bool: return p in clear), "the slow hat never touches the man it fell from")
	var log := var_to_str(m.round_log)
	await Kit.steps(self, 300)
	t.eq(var_to_str(m.round_log), log, "not a word in the log")
	t.eq(m.court.rules.losses(), [0, 0], "not a voxel")
	t.check(w.hat.still_t > 0.1, "and it lies there")
	await Kit.close(self, m)
	m = await Grip.open(self, {"party": false, "ranked": true})
	m.wizard(1).hat.fly()
	t.check(not m.wizard(1).hat.airy, "a ranked hat falls as it fell")
	await Kit.close(self, m)
