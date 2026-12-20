extends "res://tests/duel_a_kit.gd"
## --probe duel_ward_peer_probe host|guest PORT RTT. Two unaided, paid bolts
## at 12 m. All input passes through CasterInput or the guest's command queue.
const Pair = preload("res://scripts/duel/duel_pair.gd")
var pair: Pair
var server := false
var started := false
var finishing := false
var holding := false
var draw_started := false
var fired := false
var path: Stroke
var cursor := 1
var began := 0.0
var second_at := -1.0
var casts := [0, 0]
var paid := [false, false]
var lines := [false, false]
var orbs := [false, false]
var raised := [false, false]
var blocked := [false, false]
var hp := [0.0, 0.0]
var rtt := 120


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var j := args.find("--probe") + 2
	server = args[j] == "host"
	rtt = int(args[j + 2])
	pair = Pair.new()
	add_child(pair)
	pair.failed.connect(func(reason: String) -> void: _finish(false, reason))
	pair.received.connect(_pose)
	pair.events_applied.connect(_world)
	pair.open(server, {"probe": true, "clear_lane": true, "rtt_ms": rtt, "port": int(args[j + 1]), "seed": 12})
	get_tree().create_timer(130.0).timeout.connect(func() -> void: _finish(false, "timeout"))


func _world(batch: Array) -> void:
	for e: Array in batch:
		if e[0] == "impact":
			print("CONTACT ", e)
		if e[0] == "cast" and e[3] == "bolt" and e[4] == "fire":
			casts[e[2]] += 1


func _pose(d: Dictionary) -> void:
	for s in 2:
		var info: Dictionary = d.fighters[s]
		var ci: CasterInput = pair.m.inputs[s]
		var wd := DuelWard.of(pair.m.wizard(s))
		if info.drawing and ci.drawing and is_instance_valid(ci.trace) and ci.trace.pts.size() > 2:
			lines[s] = true
		if info.charged and ci.charged():
			orbs[s] = true
		if info.up and wd.up:
			raised[s] = true
		if raised[s] and info.has("impact") and info.impact[1] == "fire" and wd.hp < Tuning.f("defense.ward_durability") and is_equal_approx(wd.hp, info.hp):
			blocked[s] = true
			hp[s] = wd.hp


func _cast(ev: CastEvent) -> void:
	var s := ev.slot
	var cs: Caster = pair.m.casters[s]
	casts[s] += 1
	paid[s] = ev.mana_after < ev.mana_before and is_equal_approx(cs.pool.mana, ev.mana_after) and cs.events.size() == 1
	print("RAY ", ev.tip, " -> ", ev.lock_point, " dir ", ev.aim_dir)
	print("WARD CAST ", s, " ", ev.spec.subject, " ", ev.spec.form, " mana ", ev.mana_before, " -> ", ev.mana_after, " at fire ", cs.pool.mana)
	if ev.spec.subject != "fire" or ev.spec.form != "bolt" or ev.auto_fired or not paid[s] or casts[s] != 1:
		_finish(false, "unexpected cast or cost")


func _physics_process(_dt: float) -> void:
	if finishing or pair == null or pair.waiting or pair.m == null or pair.m._building:
		return
	var m := pair.m
	if not started:
		started = true
		if server:
			for s in 2:
				m.casters[s].cast.connect(_cast)
			m.inputs[0].press(R)
			m.inputs[0].unpress(R)
		else:
			pair.commands.press(R)
			pair.commands.unpress(R)
	if m.phase == "bow":
		return
	if m.phase != "fight" or m.round_i != 1:
		_finish(false, "no two guarded hits before final test")
		return
	if server:
		_host(m)
	else:
		_guest(m)


func _aim(m: DuelMatch, slot: int, offset: float) -> void:
	var cam: MagisterCam = m.cams[slot]
	var delta: Vector3 = m.wizard(1 - slot).f.torso.global_position - cam.global_position
	var yaw := atan2(delta.x, delta.z) + offset
	var pitch := atan2(delta.y, Vector2(delta.x, delta.z).length())
	if server:
		var change := Vector2(wrapf(yaw - cam.yaw, -PI, PI), pitch - cam.pitch)
		m.inputs[slot].look(-change / deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px")))
	else:
		pair.commands.aim(yaw, pitch)


func _guest(m: DuelMatch) -> void:
	if not draw_started and m.clock > 0.25 and raised[0]:
		draw_started = true
		_aim(m, 1, 0.28)
		pair.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
	elif not fired and pair.commands.charged:
		fired = true
		_aim(m, 1, 0.0)
		pair.commands.press(R)
		pair.commands.unpress(R)
	elif fired and blocked[0] and not holding:
		holding = true
		pair.commands.press(L)
	if blocked[1] and casts == [1, 1]:
		_finish(blocked[0] and lines == [true, true] and orbs == [true, true], "replicated Ward impacts")


func _host(m: DuelMatch) -> void:
	var ci: CasterInput = m.inputs[0]
	if not holding and second_at < 0.0 and m.clock > 0.1:
		holding = true
		ci.press(L)
	for s in 2:
		var wd := DuelWard.of(m.wizard(s))
		if wd.up:
			raised[s] = true
		if not wd.strikes.is_empty() and not blocked[s]:
			hp[s] = wd.hp
			print("WARD BLOCK ", s, " ", wd.strikes.back())
			if not raised[s] or wd.hp >= Tuning.f("defense.ward_durability") or wd.strikes.back().school != "fire" or casts[1 - s] != 1:
				_finish(false, "unexpected Ward strike")
				return
			blocked[s] = true
	if blocked[0] and holding and raised[1]:
		holding = false
		ci.unpress(L)
		second_at = m.clock + 0.25
	if second_at < 0.0 or m.clock < second_at:
		return
	if not draw_started:
		draw_started = true
		began = m.clock
		path = stroke("M", "bolt", 0.25, 0.15)
		_aim(m, 0, -0.28)
		ci.press(R)
	if path != null:
		var age := m.clock - began
		while cursor < path.size() and path.times[cursor] <= age:
			ci.look(path.points[cursor] - path.points[cursor - 1])
			cursor += 1
		if cursor == path.size() and age >= path.duration():
			ci.unpress(R)
			path = null
			began = m.clock
	elif not fired and ci.charged():
		# Turn a real camera through the shoulder offset, then let the stance
		# settle. A single angular step aims from the previous eye position.
		_aim(m, 0, 0.0)
		if m.clock - began < 0.42:
			return
		print("LOCK ", ci.cam.aim_hit(), " target ", m.wizard(1).f.torso.global_position)
		fired = true
		ci.press(R)
		ci.unpress(R)
	if blocked[1]:
		_finish(casts == [1, 1] and paid == [true, true], "two paid Ward strikes")


func _finish(ok: bool, why: String) -> void:
	if finishing:
		return
	finishing = true
	print("PAIR_RESULT ", JSON.stringify({"host": server, "passed": ok, "reason": why, "rtt_ms": rtt,
		"round": 1, "casts": casts, "paid_on_host": paid, "visible_traces": lines, "orbs": orbs,
		"raised": raised, "blocked": blocked, "ward_hp": hp, "frames": pair.frames,
		"commands": pair.accepted, "rejected": pair.rejected}))
	await get_tree().create_timer(2.0 if server else 0.35).timeout
	pair.close()
	await frames(6)
	get_tree().quit(0 if ok else 1)
