extends "res://tests/duel_a_kit.gd"
## Let him land (docs/plans/fun_plan_he.md item 2; scripts/duel/landing_beat.gd): in a party room (its guests: test_landing_guests) what follows the
## half-second beat waits until the loser has come down and lies still, or for duel.landing_max_s. The result is in before
## any of it, the next round keeps its step, a lethal throw is seen to hit its wall, and everybody else keeps today's clock.
const Kit := preload("res://tests/duel_c_kit.gd")
const Beat := preload("res://scripts/duel/landing_beat.gd")
const PARTY := {"party": true, "land_wait": true, "drive_time_scale": true, "probe": true, "clear_lane": true, "between_s": 5.0, "round_s": 60.0, "final_test_at_s": 50.0}


func _start(o := {}) -> DuelMatch:
	var m := Kit.start(self, PARTY.merged(o, true))
	t.check(await Kit.fight(self, m), "the fight is on")
	await Kit.steps(self, 40)
	return m


## A push that carries him off his feet, his death `after` steps into the flight.
func _fling(f: Fighter, v: Vector3, after: int) -> void:
	f.fall(2.0, true)
	for p: VoxelPart in f.parts:
		p.apply_central_impulse(v * p.mass)
	await Kit.steps(self, after)
	f.die("heart")


func _lethal_bolt(m: DuelMatch, at: Vector3, way: Vector3) -> Fighter:
	var f := m.wizard(1).f
	f.teleport(at)
	await Kit.steps(self, 32)
	f.hit_taken.connect(func(_f: Fighter, _res: Dictionary) -> void: f.die("heart"), CONNECT_ONE_SHOT)
	var chest := f.torso.global_position
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": chest - way * 1.8, "to": chest, "size": 2,
		"charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800007})
	return f


## Steps from the round's end until what follows the beat happened, and until the next round is built (-1: never).
func _follow(m: DuelMatch, n := 900) -> Dictionary:
	var out := {"cut": -1, "next": -1, "slow": -1, "floor": false}
	var f := m.wizard(1).f
	for i in range(1, n):
		await Kit.steps(self, 1)
		if out.slow < 0 and not m._slowmo:
			out.slow = i
		if out.cut < 0 and not m._slowmo and m._beat_over:
			out.cut = i
			out.floor = Beat.on_floor(f)
		if m.phase == "match_over":
			break
		if m._building or m.phase != "over":
			out.next = i
			break
	return out


func test_he_lands_first_and_the_next_round_keeps_its_step() -> void:
	var got := []
	for wait: bool in [false, true]:
		var m := await _start({"land_wait": wait})
		await _fling(m.wizard(1).f, Vector3(-3.4, 3.4, 0.0), 14)
		t.check(await Kit.wait_phase(self, m, "over", 10), "knocked out in the air")
		got.append(await _follow(m))
		got[-1].how = m.beat.falls[1].how
		await Kit.close(self, m)
	print("   without the wait ", got[0], "\n   with it ", got[1])
	t.check(not got[0].floor and got[1].floor, "he was in the air when the beat ended, and lies on the floor now")
	t.check(got[1].how in ["landed", "rest"], "he lies still (%s)" % got[1].how)
	t.check(got[1].cut > got[0].cut and got[1].cut - got[0].cut <= int((Tuning.f("duel.landing_max_s") + Tuning.f("duel.landing_hat_more_s")) * 120.0), "within the cap")
	t.check(got[0].next > 0 and got[0].next == got[1].next, "the next round is built on the same step")
	t.eq(got[0].slow, got[1].slow, "and the slow motion ends on the same step")


func test_a_man_who_never_settles_and_both_at_once() -> void:
	var m := await _start({"max_rounds": 1})
	var f := m.wizard(1).f
	f.die("heart")
	t.check(await Kit.wait_phase(self, m, "over", 10) and m.decided, "the last round is over")
	var sim := 0.0
	var n := 0
	while m.phase == "over" and n < 600:
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed:
				p.linear_velocity = Vector3(2.5 if (n / 20) % 2 == 0 else -2.5, 0.0, 0.0)
		await Kit.steps(self, 1)
		n += 1
		sim += Engine.time_scale / 120.0
	print("   tossed about for %.2f s (%d steps), %s" % [m.beat.falls[1].t, n, m.beat.falls[1].how])
	t.check(m.phase == "match_over" and m.beat.falls[1].how == "cap", "the match goes on without him")
	t.check(absf(float(m.beat.falls[1].t) - Tuning.f("duel.landing_max_s")) < 0.03 and n < 260, "after duel.landing_max_s of the fight's time")
	await Kit.close(self, m)
	m = await _start({"max_rounds": 1})
	var ended := []
	m.match_ended.connect(func(w: int, s: Array) -> void: ended.append([w, s]))
	for s in 2:
		m.wizard(s).f.die("heart")
	t.check(await Kit.wait_phase(self, m, "over", 10), "both out in one step")
	t.check(m.last.winner_slot == -1 and m.beat.falls.size() == 2, "a drawn round, two men coming down")
	var got := await _follow(m)
	t.check(got.cut > 60 and m.beat.falls.values().all(func(e: Dictionary) -> bool: return e.done), "it waits for both")
	t.eq(ended, [[-1, [0, 0]]], "and the match is drawn as it was")
	await Kit.close(self, m)


func test_leaving_a_wound_and_the_clock_wait_for_nobody() -> void:
	var m := await _start()
	await _fling(m.wizard(1).f, Vector3(-3.4, 3.4, 0.0), 14)
	await Kit.wait_phase(self, m, "over", 10)
	await Kit.steps(self, 5)
	var ended := []
	m.match_ended.connect(func(w: int, s: Array) -> void: ended.append([w, s]))
	m.forfeit(0)
	t.check(m.phase == "match_over" and ended == [[1, [1, 0]]], "he leaves while the other is still falling: over at once (%s)" % str(ended))
	await Kit.steps(self, 200)
	t.eq(ended.size(), 1, "and once")
	await Kit.close(self, m)
	m = await _start()
	Kit.both_hands_off(m.wizard(1).f)
	t.check(await Kit.wait_phase(self, m, "over", 20), "no hands left")
	var stood: bool = m.wizard(1).f.state == "stand"
	var got := await _follow(m, 200)
	print("   hands: ", got, " ", m.beat.falls[1].how)
	t.check(not stood or (m.beat.falls[1].how == "stood" and got.cut <= got.slow), "a man on his feet has nothing to land from")
	await Kit.close(self, m)
	m = await _start({"round_s": 1.5, "final_test_at_s": 1.0})
	t.check(await Kit.wait_phase(self, m, "over", 300), "time")
	got = await _follow(m, 120)
	t.check(m.beat.falls.is_empty() and got.cut == got.slow, "nobody fell: nobody is waited for")
	await Kit.close(self, m)


func test_a_lethal_throw_is_seen_to_hit_the_wall() -> void:
	# (Without the pieces that stand in the court for PartyHeave: this lane moves the seat, and a cabinet with it, beside him.)
	var fun: Dictionary = Tuning.entry("party.fun").value
	fun.heave = false
	var m := await _start({"max_rounds": 1})
	fun.heave = true
	var f: Fighter = await _lethal_bolt(m, Vector3(8.0, 0.0, -4.75), Vector3.RIGHT)
	t.check(await Kit.wait_phase(self, m, "over", 60), "the bolt itself is the end of him")
	t.check(m.wizard(1).hat != null and not f.alive, "dead, his hat on")
	var info := JSON.stringify(m.rounds)
	var lost: Array = m.court.rules.losses()
	var hits := m.court.knock.hits.size()
	var top := -INF
	var back := 0.0
	for i in 420:
		await Kit.steps(self, 1)
		top = maxf(top, f.torso.global_position.x)
		if not m.beat.slams.is_empty():
			back = maxf(back, top - f.torso.global_position.x)
		if m.phase == "match_over" and i > 300:
			break
	print("   walls ", m.beat.slams, " recoil %.2f m, %s after %.2f s" % [back, m.beat.falls[1].how, m.beat.falls[1].t])
	if t.eq(m.beat.slams.size(), 1, "one wall, once"):
		t.check(m.beat.slams[0].normal.x < -0.9 and m.beat.slams[0].at.x > 9.5, "the courtyard's outer wall")
	t.check(m.wizard(1).hat.flown and back > 0.05, "his hat goes, he comes back off the stone")
	t.eq(JSON.stringify(m.rounds), info, "the result is what it was")
	t.eq(m.court.rules.losses(), lost, "not a voxel more")
	t.eq(m.court.knock.hits.size(), hits, "and no blow")
	await Kit.close(self, m)
	m = await _start({"max_rounds": 1})
	await _fling(m.wizard(1).f, Vector3(-3.4, 3.0, 0.0), 4)
	await Kit.wait_phase(self, m, "over", 10)
	await _follow(m)
	t.check(m.beat.slams.is_empty(), "no wall where there is none")
	await Kit.close(self, m)


func test_everybody_else_keeps_todays_clock() -> void:
	var m := Kit.start(self, PARTY)
	t.check(m.beat != null and Beat.social(m), "a party duel for two, offline")
	for key: String in ["ranked", "cup", "teams", "coop", "open_arena", "replica", "public"]:
		m.opts[key] = true
		t.check(not Beat.social(m), "not " + key)
		m.opts[key] = false
	m.opts.dedicated = true
	t.check(not Beat.social(m), "not a server with no network")
	m.opts.dedicated = false
	m.opts.erase("land_wait")
	t.check(not m.beat.waits(), "a headless run does not wait unless it asks")
	await Kit.close(self, m)
	# The same knockout in the air: at once after the beat, whatever the room was asked for.
	for o: Dictionary in [{"party": false}, {"party": false, "ranked": true}, {"mode": "net", "ranked": true, "party": false, "dedicated": true}, {"mode": "net", "dedicated": true, "public": true}]:
		m = await _start(o)
		var fs := m._feel()
		t.check(m.beat == null, "no landing beat: %s" % str(o))
		await _fling(m.wizard(1).f, Vector3(-3.4, 3.4, 0.0), 14)
		await Kit.wait_phase(self, m, "over", 10)
		t.check(absf(fs.base_time_scale - (1.0 if m.networked else Tuning.f("duel.round_end_slowmo_scale"))) < 1e-4, "its slow motion is today's")
		var got := await _follow(m, 100)
		t.check(got.cut == got.slow and got.cut in [60, 61], "the beat, then on (%s)" % str(got))
		await Kit.close(self, m)


func test_the_slow_beat_respects_reduced_motion() -> void:
	for still: bool in [false, true]:
		var m := await _start({"headless": false, "land_wait": true})
		if not t.check(m.court.hud != null, "a windowed duel has its HUD"):
			await Kit.close(self, m)
			return
		m.court.hud.reduce_motion = still
		m.court.hud.set_process(false)
		m.wizard(1).f.die("heart")
		t.check(await Kit.wait_phase(self, m, "over", 10), "over")
		t.eq(m._feel().base_time_scale, 1.0 if still else Tuning.f("duel.round_end_slowmo_scale"), "reduced motion %s" % still)
		# His eyes follow the man only when they may.
		var cam: MagisterCam = m.cams[0]
		cam.current = true
		cam.yaw += 0.9
		var was := cam.yaw
		await Kit.steps(self, 50)
		if not t.check(m.beat.waiting(), "still coming down"):
			print("   ", m.beat.falls)
		t.check((absf(cam.yaw - was) < 1e-4) if still else (cam.yaw < was - 0.05), "the camera turned %.3f" % (cam.yaw - was))
		await Kit.close(self, m)


## Three in the library: the first man out keeps his own eyes until he lies there, then the roster moves on as before.
func test_a_larger_room_keeps_its_eyes_on_the_man_who_fell() -> void:
	var m := Kit.start(self, {"seed": 9, "mode": "bot", "party": true, "training": true, "players": 3, "foe": "bot", "arena": "library", "headless": false,
		"land_wait": true, "probe": true, "bot_tier": 1})
	m.inputs[0].press(m.inputs[0].wand_hand())
	m.inputs[0].unpress(m.inputs[0].wand_hand())
	for i in 800:
		if m.phase == "fight":
			break
		await Kit.steps(self, 1)
	var roster: Variant = m.court.hud.roster
	if t.check(m.phase == "fight" and roster != null and m.beat != null, "three seats, offline (%s, %s)" % [m.phase, roster]):
		await _fling(m.wizard(0).f, Vector3(0.0, 3.4, 0.0), 10)
		await Kit.steps(self, 3)
		await get_tree().process_frame
		t.check(roster.watching == -1 and m.beat.holds(0), "the view stays with him")
		for i in 360:   # (the cap, and his slow hat after it)
			await Kit.steps(self, 1)
			if not m.beat.holds(0):
				break
		for i in 3:
			await get_tree().process_frame
		t.check(Beat.on_floor(m.wizard(0).f) and roster.watching > 0, "and moves on when he is down (%d, %s)" % [roster.watching, m.beat.falls[0].how])
	await Kit.close(self, m)


## Nothing plays over the live court after a round, so his own eyes are what he sees when he is the one who fell: from over
## him, never from inside his sleeve, wherever he was thrown (magister_cam.gd _step_aside).
func test_his_own_eyes_stay_out_of_his_robe() -> void:
	for spot: Dictionary in [{"at": Vector3(0.6, 0.0, -3.0), "v": Vector3(-1.3, 2.8, 4.2), "into": "the fountain"}, {"at": Vector3(7.0, 0.0, -5.0), "v": Vector3(-3.0, 3.0, 0.0), "into": "the open floor"}]:
		var m := await _start()
		var f: Fighter = m.wizard(0).f
		f.teleport(spot.at)
		await Kit.steps(self, 40)
		var eyes: MagisterCam = m.cams[0]
		eyes.yaw = PI
		await _fling(f, spot.v, 14)
		t.check(await Kit.wait_phase(self, m, "over", 10), "he is out")
		var near := INF
		var leap := 0.0
		var was := eyes.global_position
		for i in 380:
			await Kit.steps(self, 1)
			leap = maxf(leap, was.distance_to(eyes.global_position) * 120.0)
			was = eyes.global_position
			for p: VoxelPart in f.parts:
				if is_instance_valid(p):     # (what came off him too)
					near = minf(near, eyes.global_position.distance_to(p.global_position))
		var to := eyes.global_transform.affine_inverse() * f.torso.global_position
		print("   %s: he lies at %s, the eyes %.2f m from the nearest part, aside %s, arm %.2f" % [spot.into, f.torso.global_position, near, eyes._aside, eyes.arm_k])
		t.check(near > 0.9, "%s: the eyes stand off him" % spot.into)
		t.check(leap < 20.0, "%s: and never leap (%.1f m/s at most)" % [spot.into, leap])
		t.check(to.z < 0.0 and absf(to.y / to.z) < tan(deg_to_rad(eyes.fov * 0.5)), "%s: and he is in the picture" % spot.into)
		t.check(spot.into == "the fountain" or eyes._aside == Vector2.ZERO, "%s: and at their own place where nothing is in the way" % spot.into)
		await Kit.close(self, m)


## The one who won sees where his foe went, past his own back and hat; he bleeds no more and may walk about.
func test_the_winner_sees_him_lie_and_bleeds_no_more() -> void:
	var m := await _start()
	var me: Fighter = m.wizard(0).f
	var f: Fighter = m.wizard(1).f
	me.teleport(Vector3(-2.0, 0.0, -5.4))
	f.teleport(Vector3(0.6, 0.0, -5.3))
	await Kit.steps(self, 40)
	var eyes: MagisterCam = m.cams[0]
	eyes.current = true
	eyes.yaw = PI / 2
	me.torso.bleed = 6.0
	me.torso.artery = 0.5
	await _fling(f, Vector3(4.0, 3.2, 0.0), 14)
	t.check(await Kit.wait_phase(self, m, "over", 10), "his foe is out")
	var bled := me.blood
	await Kit.steps(self, 60)
	me.torso.bleed = 6.0     # (something still in the air hits him)
	await Kit.steps(self, 270)
	var space := eyes.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eyes.global_position, f.torso.global_position, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	var to := eyes.global_transform.affine_inverse() * f.torso.global_position
	var own := eyes.global_transform.affine_inverse() * me.torso.global_position
	var apart := rad_to_deg(absf(atan2(to.x, -to.z) - atan2(own.x, -own.z)))
	print("   he lies at %s, the eyes at %s, aside %s, %.1f deg from his own back; blood %.2f -> %.2f" % [f.torso.global_position, eyes.global_position, eyes._aside, apart, bled, me.blood])
	t.check(eyes._aside != Vector2.ZERO, "the eyes stepped aside")
	t.check(space.intersect_ray(q).is_empty(), "no wall between them")
	t.check(to.z < 0.0 and absf(to.x / to.z) < tan(deg_to_rad(eyes.fov * 0.5)) * 1.7 and absf(to.y / to.z) < tan(deg_to_rad(eyes.fov * 0.5)), "he is in the picture")
	t.check(apart > 4.0 or absf(to.y / to.z - own.y / own.z) > 0.45, "and not behind the winner's own back")
	t.check(me.blood >= bled - 0.05, "the winner bleeds no more")
	var at := me.torso.global_position
	m.inputs[0].keys.s = true
	await Kit.steps(self, 60)
	m.inputs[0].keys.s = false
	t.check(m.phase == "over" and at.distance_to(me.torso.global_position) > 0.3, "and he may walk (%.2f m)" % at.distance_to(me.torso.global_position))
	await Kit.close(self, m)


## In a library the turn after the fallen man swings the camera's arm into the bookcases. The picture glides all the same.
func test_the_winners_picture_never_jumps_among_the_shelves() -> void:
	for spot: Array in [[Vector3(7.59, 0.0, -5.98), Vector3(-0.633, 0.0, 0.774), Vector3(-0.47, 0.0, 0.88)], [Vector3(9.5, 0.0, -3.89), Vector3(0.351, 0.0, 0.936), Vector3(-0.35, 0.0, 0.94)]]:
		var m := await _start({"arena": "library", "clear_lane": false})
		var f: Fighter = m.wizard(1).f
		m.wizard(0).f.teleport(spot[0])
		f.teleport(spot[0] + spot[1] * 2.4)
		var eyes: MagisterCam = m.cams[0]
		eyes.current = true
		eyes.yaw = atan2(spot[1].x, spot[1].z)
		await Kit.steps(self, 60)
		await _fling(f, spot[2] * 4.4 + Vector3.UP * 3.2, 14)
		t.check(await Kit.wait_phase(self, m, "over", 10), "his foe is out")
		var leap := 0.0
		var arm := 1.0
		var was := eyes.global_position
		for i in 420:
			await Kit.steps(self, 1)
			leap = maxf(leap, was.distance_to(eyes.global_position) * 120.0)
			arm = minf(arm, eyes.arm_k)
			was = eyes.global_position
		print("   from %s: %.1f m/s at most, the arm down to %.2f, aside %s" % [spot[0], leap, arm, eyes._aside])
		t.check(arm < 0.9, "the shelves are in its way")
		t.check(leap < 14.0, "and it never jumps (%.1f m/s)" % leap)
		t.check(eyes.is_position_in_frustum(f.torso.global_position) and eyes.is_position_in_frustum(m.wizard(0).f.head.global_position), "both of them are in the picture")
		await Kit.close(self, m)
