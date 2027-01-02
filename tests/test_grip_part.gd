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


## By the wand arm: straight up before his own face it was a long neck with a small head. His hands are beside his head, the elbows bent.
func test_by_an_arm_his_hands_stay_beside_his_head() -> void:
	for part: String in ["forearmR", "forearmL"]:
		var side := part.right(1)
		var m := await Grip.open(self)
		var seen := {"n": 0, "near": INF, "bend": INF, "other": INF, "drop": INF, "high": -INF}
		await Grip.toss(self, m, part, ME, HIM, 0.0, func(f: Fighter, i: int, k: Knockback) -> void:
			if k.grips.is_empty() or i < 42:
				return
			seen.n += 1
			for s: String in [side, CastBody.other(side)]:
				var w := (f.hand_world(s) - f.head.global_position)
				var key := "near" if s == side else "other"
				seen[key] = minf(seen[key], w.slide(Vector3.UP).length())
				if s == side:
					seen.drop = minf(seen.drop, w.y)
					seen.high = maxf(seen.high, w.y)
			seen.bend = minf(seen.bend, rad_to_deg(f.elbow_bend(side)) if f.has_method("elbow_bend") else rad_to_deg((PD.quat_of(f.arm[side].upper) * Vector3.DOWN).angle_to(PD.quat_of(f.arm[side].fore) * Vector3.DOWN))))
		print("   ", part, " ", seen)
		t.check(seen.n > 30, part + ": held")
		t.check(seen.near > 0.2 and seen.other > 0.2, "%s: neither hand over his head: %.2f and %.2f m beside it" % [part, seen.near, seen.other])
		t.check(seen.bend > 20.0, "%s: the elbow bent, %.0f degrees at least" % [part, seen.bend])
		t.check(seen.drop > -0.35 and seen.high < 0.5, "%s: and it is up, no neck over his head: %.2f to %.2f m from its middle" % [part, seen.drop, seen.high])
		await Kit.close(self, m)


## A bruise is in the flesh: the robe over it keeps its own colour, and only blood darkens it.
func test_a_bruise_does_not_dye_his_sleeve() -> void:
	var skin := Color(0.54, 0.35, 0.24)
	var bruised := skin.lerp(VoxelPart.BRUISE, 0.4)
	t.check(absf(FineBody._bruised(skin, bruised)) < 0.001, "a bruise: no blood in it")
	var both := FineBody._bruised(skin, bruised.lerp(VoxelPart.SMEAR, 0.5))
	t.check(absf(both - 0.5) < 0.01, "bruise and blood: that much blood, %.2f" % both)
	t.eq(FineBody._bruised(skin, Color(0.1, 0.8, 0.9)), -1.0, "another paint stays what it is")
	var m := await Grip.open(self)
	var fo: VoxelPart = m.wizard(1).f.by_name.forearmR
	var n := 0
	var dyed := 0
	for j in fo.colors.size():
		fo.colors[j] = fo.colors[j].lerp(VoxelPart.BRUISE, 0.5)
		for c in FineBody.hanging(fo, j):
			n += 1
			if not FineBody._near(FineBody._color(fo, c, j), fo.fine.own[c]):
				dyed += 1
	t.check(n > 500, "his sleeve hangs about him: %d cells" % n)
	t.eq(dyed, 0, "none of it takes the bruise")
	await Kit.close(self, m)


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
	smash.on = true
	Grip.gag("lie_there", true)
	if lay.size() == 2:
		t.check(lay[0] > 1.0 and lay[0] <= float(lie[0]) + 0.5 and lay[1] < lay[0] - 0.4, "he lies there with the switch only")
