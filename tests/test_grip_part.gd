extends "res://tests/duel_a_kit.gd"
## Held by what you hit (docs/plans/fun_plan_he.md J9; Knockback._by_part, party.fun held_part): the struck part rises first
## and the rest of him hangs after it. The throw is the plain one's: as fast, no limb worse for it, and he is
## back on his feet as soon. Nobody outside a social room is held so.
const Grip := preload("res://tests/grip_part_kit.gd")
const Kit := Grip.Kit
const ME := Grip.ME
const HIM := Grip.HIM


func _toss(part: String, on: bool, o := {}) -> Dictionary:
	Grip.gag("held_part", on)
	var m := await Grip.open(self, o)
	var r := await Grip.toss(self, m, part, ME, HIM)
	r.torn = m.wizard(1).f.parts.map(func(p): return int(p.fracture) if is_instance_valid(p) else 9)
	await Kit.close(self, m)
	Grip.gag("held_part", true)
	return r


func test_the_struck_part_leads_and_the_throw_is_the_same() -> void:
	var stood := [0.0, 0.0]
	var hurt := [0, 0]
	for part: String in Grip.PARTS:
		var plain := await _toss(part, false)
		var held := await _toss(part, true)
		if not t.check(plain.has("v") and held.has("v"), part + ": both are gripped and thrown"):
			continue
		var v0 := (plain.v as Vector3).length()
		var v1 := (held.v as Vector3).length()
		print("   %s: %.2f and %.2f m/s, held %d and %d steps, up %.2f and %.2f s, %s -> %s" % [part, v0, v1, plain.hold, held.hold, plain.stand / 120.0, held.stand / 120.0, plain.pose, held.pose])
		t.eq(held.struck, part, "held by the part the bolt met")
		t.eq(plain.struck, "", "the plain grip remembers no part")
		t.check(absf(v1 - v0) <= 0.05 * v0, part + ": as fast")   # (he hangs still when he goes: only the last of the lift is missing)
		t.check(absi(held.hold - plain.hold - roundi(Tuning.value("party.held_part").hold_s * 120.0)) <= 1, part + ": held that little longer")
		t.check(held.alive and held.lost == 0, part + ": whole")
		var bones := func(torn: Array) -> int: return torn.reduce(func(a: int, b: int) -> int: return a + b, 0)
		hurt[0] += bones.call(plain.torn)
		hurt[1] += bones.call(held.torn)
		if part == "head":
			t.check(held.pose.up > 0.9 and held.pose.head > held.pose.shinR + 1.3, "by the head he hangs straight down from it")
		elif part == "torso":
			t.check(held.pose.torso > plain.pose.torso + 0.05 and held.pose.up < 0.8, "by the chest he folds back over it")
		else:
			t.check(held.pose[part] > plain.pose[part] + 0.2, part + ": it is the part that is up")
		stood[0] += plain.stand / 120.0 / Grip.PARTS.size()
		stood[1] += held.stand / 120.0 / Grip.PARTS.size()
	print("   on his feet after %.2f and %.2f s, on average" % stood)
	print("   bones cracked, over the six throws: %d and %d" % hurt)
	t.check(stood[1] <= stood[0] + 0.2 + Tuning.value("party.held_part").hold_s, "and he stands as soon after the throw")
	t.check(hurt[1] <= hurt[0] + 1, "and no bone is the worse for it")


func test_only_the_aimed_throw_of_a_social_room() -> void:
	for o: Dictionary in [{"party": false}, {"ranked": true, "party": false}, {"cup": true}]:
		var m := await Grip.open(self, o)
		var knock: Knockback = m.court.knock
		var seen := []
		knock.pushed.connect(func(_f: Fighter, info: Dictionary) -> void:
			if info.get("grip", false):
				seen.append(knock.grips.back().has("part")))
		var r := await Grip.toss(self, m, "shinR", ME, HIM)
		t.check(not true in seen and r.struck == "", "no grip by the boot: %s" % str(o))
		await Kit.close(self, m)


## He lies in what he broke for a moment before he climbs out, counted from where he came down, and the whole of it is capped.
## (The throw that smashes has its own, shorter time on the floor, party.smash lie_s: test_party_smash. This is the plain throw's.)
func test_he_lies_there_a_moment() -> void:
	var smash: Dictionary = Tuning.value("party.smash")
	smash.on = false
	var lie := Tuning.arr("party.lie_there")
	var lay := []
	for on: bool in [true, false]:
		Grip.gag("lie_there", on)
		var m := await Grip.open(self)
		var r := await Grip.toss(self, m, "torso", ME, HIM)
		await Kit.close(self, m)
		if t.check(r.has("down") and r.has("rise"), "he comes down and gets up again"):
			lay.append((int(r.rise) - int(r.hold) - int(r.down)) / 120.0)
			print("   switch %s: down for %.2f s, %.2f s from the grip to the rise" % [on, lay[-1], r.rise / 120.0])
			t.check(r.rise / 120.0 <= float(lie[1]) + 0.1, "never helpless for longer than the cap")
	Grip.gag("lie_there", true)
	smash.on = true
	if lay.size() == 2:
		t.check(lay[0] > 1.0 and lay[0] <= float(lie[0]) + 0.5 and lay[1] < lay[0] - 0.4, "he lies there with the switch only")
