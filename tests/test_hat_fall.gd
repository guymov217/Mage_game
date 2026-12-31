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
		t.check(int(r.hat) > 0, "%d: it comes to rest" % sd)
	t.check(places.size() >= 17 and after >= 17, "his hat lands after him in %d of %d (%d hats off)" % [after, SEEDS, places.size()])
	t.check(worst <= 2.5, "never later than %.2f s after the throw" % worst)
	t.check(turns >= places.size() * 0.8, "it swings back on its way in %d" % turns)
	var same := 0
	for i in places.size():
		for j in i:
			same += int((places[i] as Vector3).distance_to(places[j]) < 0.02)
	t.eq(same, 0, "no two come to rest in the same place")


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


## Same throw, same seed: his body, his wounds and the log, with the air on his hat and without it.
func test_it_weighs_nothing_on_the_fight() -> void:
	var got := []
	var brim: float = Tuning.value("party.hat_air").brim
	for air: float in [0.0, brim]:
		Tuning.value("party.hat_air").brim = air
		var m := await Grip.open(self, {"seed": 11})
		var r := await Grip.toss(self, m, "torso", Grip.ME, Grip.HIM, 0.6)
		got.append({"log": var_to_str(m.round_log), "lost": m.court.rules.losses(), "stand": r.stand, "at": m.wizard(1).f.torso.global_position, "airy": m.wizard(1).hat.airy, "hat": m.wizard(1).hat.body_.global_position})
		await Kit.close(self, m)
	Tuning.value("party.hat_air").brim = brim
	t.check(got[1].airy and got[1].hat.distance_to(got[0].hat) > 0.2, "two falls of the hat")
	for k: String in ["log", "lost", "stand", "at"]:
		t.eq(got[0][k], got[1][k], "the same " + k)
	var m := await Grip.open(self, {"party": false, "ranked": true})
	m.wizard(1).hat.fly()
	t.check(not m.wizard(1).hat.airy, "a ranked hat falls as it fell")
	await Kit.close(self, m)
