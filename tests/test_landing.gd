extends Node
## What landing does to a man (user, #433: "the Hand of Jupiter makes enemies bleed to death within a second although they were not cut or bleeding at all"). A man hurled or slammed by the Hand of Jupiter,
## thrown by a giant or beaten on the sand by an ape comes down with a blunt blow on his trunk and, less, his skull (Social.landing_blow: 19 m/s is J 36, a slam 42, the most 52). It was dealt at the MIDDLE of
## the part, where the liver, the stomach, the lungs and the spine are: a crater as wide as a mace's dug them out and the organs bled as a stab through them does, a trunk bleeding at 28 to 38 and the man
## dead five seconds after, sooner where a foe bleeds faster, with no cut on him. Now it is dealt at the face of the part that meets the sand (Social.landing_point): flesh broken there, the ribs, the breath
## and what lies under bruised, and he goes on bleeding as slowly as a club's blow to the belly does.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _match() -> Match:
	Save.reset()
	seed(7)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0, -14))
	return m

func _man(m: Match, pos := Vector3(0, 0, 0), team := 1) -> Fighter:
	var e = m.spawn_fighter({"kind": "bot", "name": "V", "loadout": {}, "team": team, "pos": pos, "yaw": PI})
	e.erase("bot")
	e.drive = func(_e): return {}
	return e.f

func _lost(f: Fighter) -> int:
	return f.parts.reduce(func(a, p): return a + p.fx.size() - p.alive_count, 0)

## What of the inside of the trunk was torn out: the heart, the liver, the stomach, the lungs and the spine, in voxels and as a share of what he had.
func _inside(f: Fighter) -> Dictionary:
	var out := {}
	for o in [Anatomy.HEART, Anatomy.LIVER, Anatomy.STOMACH, Anatomy.LUNG_R, Anatomy.LUNG_L, Anatomy.SPINE]:
		var n: int = int(f.organ_total.get(o, 0))
		out[Anatomy.organ_name(o)] = float(f.organ_lost.get(o, 0)) / float(maxi(1, n))
	return out

## The point a landing is dealt at is on the face of the part, on the side the blow came in at, and not in its middle.
func test_a_landing_is_dealt_at_the_face_of_the_part_not_its_middle() -> void:
	var m := _match()
	var v := _man(m)
	await _steps(30)
	var p: VoxelPart = v.torso
	for dir in [Vector3.DOWN, Vector3(0, -1, 1).normalized(), Vector3(1, 0, 0), Vector3(0, 0.5, -1).normalized()]:
		var at: Vector3 = Social.landing_point(p, dir)
		var from_middle: Vector3 = at - p.global_position
		var inside: Vector3 = p.global_transform.affine_inverse() * at
		# (On the box of the part: one coordinate at its half extent, none beyond it.)
		var on_face := false
		for k in 3:
			if absf(absf(inside[k]) - p.half_ext[k]) < 0.004:
				on_face = true
			t.check(absf(inside[k]) <= p.half_ext[k] + 0.004, "%s: inside the box on axis %d (%.3f of %.3f)" % [str(dir), k, inside[k], p.half_ext[k]])
		t.check(on_face, "%s: at a face of the part's box (%s of %s)" % [str(dir), str(inside), str(p.half_ext)])
		t.check(from_middle.length() > 0.05, "%s: not the middle (%.3f m off it)" % [str(dir), from_middle.length()])
		t.check(from_middle.dot(dir) < 0.0, "%s: on the side the blow came in at, against the way it goes" % str(dir))
	m.queue_free()

## A plain man comes down at 19, 22 and 27 m/s (J 36 and 42, 52 the most): he is hurt, the flesh at the place is broken, but the heart, the liver, the lungs and the stomach are not dug out of him, he
## does not bleed as a man stabbed through the liver does, and he is alive eight seconds after with most of his blood.
func test_a_man_who_lands_hard_is_hurt_and_does_not_bleed_to_death() -> void:
	var bad := []
	var n := 0
	for drop in [14.0, 19.0, 22.0, 27.0]:
		for how in ["thrown", "hand"]:
			var m := _match()
			var v := _man(m)
			var a := _man(m, Vector3(0, 0, -3), 2)
			await _steps(30)
			var blood0 := v.blood
			var hp0 := v.total_hp()
			if how == "thrown":
				v.thrown_by = a
				m.social._throw_land(v, drop, Vector3(0, -1, 0))
			else:
				m.social._mind_land({"t": v, "e": m.me, "peak": drop / 1.9 * 1.0, "prev_v": Vector3(0, -1, 0), "slam": false})
			var hp1 := v.total_hp()
			await _steps(60)
			var rate := float(v.torso.bleed)
			await _steps(60 * 7)
			var inside := _inside(v)
			var worst := 0.0
			for k in inside:
				worst = maxf(worst, float(inside[k]))
			n += 1
			var hurt := hp0 - hp1
			# (He is hurt: some of him is gone. Not killed, not bleeding out: the trunk bleeds at a few, a stab through the liver at thirty, and most of his blood is left in eight seconds.)
			if not v.alive or rate > 8.0 or v.blood < blood0 - 30.0 or worst > 0.35 or hurt < 5.0:
				bad.append("%s %.0f m/s: alive %s, bleeding %.1f, blood %.0f -> %.0f, most of an organ torn %.2f (%s), hp lost %.0f" % [how, drop, str(v.alive), rate, blood0, v.blood, worst, str(inside), hurt])
			m.queue_free()
			await _steps(2)
	t.check(bad.is_empty(), "%d landings: hurt, with no organ dug out and no bleeding to death %s" % [n, str(bad)])

## The Hand of Jupiter end to end: seized, hurled at the sand, and a slam: a man with no cut on him is alive ten seconds after and has most of his blood.
func test_a_man_hurled_or_slammed_by_the_hand_of_jupiter_lives_to_get_up() -> void:
	var bad := []
	for how in ["hurl", "slam"]:
		var m := _match()
		m.me.inventory = {"telekinesis": 1}
		m.me.f.teleport(Vector3(0, 0, -4))
		var v := _man(m)
		await _steps(20)
		var me: Dictionary = m.me
		var ph := {"n": 0, "throw": false}
		me.drive = func(_e):
			ph.n += 1
			var out := {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position}
			if ph.n == 1:
				out["useItem"] = 0
			if ph.throw:
				out["throw"] = true
				ph.throw = false
			return out
		await _steps(60)
		var blood0 := v.blood
		var lost0 := _lost(v)
		ph.throw = true
		if how == "slam":
			ph.n = 1000
			me.drive = func(_e):
				return {"look": {"yaw": 0.0, "pitch": 0.0}, "aimFrom": Vector3(0, 1.4, -4), "aimAt": v.torso.global_position, "charging": 0.9, "throw": ph.throw}
		await _steps(60 * 11)
		var inside := _inside(v)
		var worst := 0.0
		for k in inside:
			worst = maxf(worst, float(inside[k]))
		if not v.alive or v.blood < blood0 - 30.0 or worst > 0.35:
			bad.append("%s: alive %s, blood %.0f -> %.0f, an organ torn up to %.2f (%s)" % [how, str(v.alive), blood0, v.blood, worst, str(inside)])
		t.check(_lost(v) - lost0 > 5, "%s: and it did hurt him (%d voxels gone)" % [how, _lost(v) - lost0])
		m.queue_free()
		await _steps(2)
	t.check(bad.is_empty(), "hurled and slammed: he is alive ten seconds after with most of his blood %s" % str(bad))

## The ape's beating on the sand is the same law (Beast._rag_land): a man beaten on the sand is hurt and is not bled to death in a few seconds by his landing alone.
func test_a_man_landed_on_by_an_apes_beating_is_not_dug_out_either() -> void:
	var m := _match()
	var v := _man(m)
	var e = m.spawn_beast({"beast": "gorilla", "team": Match.ENEMY_TEAM, "pos": Vector3(3, 0.1, 3), "yaw": PI, "harmless": true})
	await _steps(40)
	var ape = e.f
	var blood0 := v.blood
	ape._rag_land(v, 19.0, true)
	await _steps(60)
	var rate := float(v.torso.bleed)
	await _steps(60 * 7)
	var inside := _inside(v)
	var worst := 0.0
	for k in inside:
		worst = maxf(worst, float(inside[k]))
	t.check(v.alive and rate < 8.0 and worst < 0.35 and v.blood > blood0 - 30.0, "alive %s, bleeding %.1f, blood %.0f -> %.0f, an organ torn up to %.2f (%s)" % [str(v.alive), rate, blood0, v.blood, worst, str(inside)])
	m.queue_free()
