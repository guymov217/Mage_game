extends "res://tests/duel_a_kit.gd"
## Two separate instances. Run tools/duel_pair_probe.py with GODOT set.
## Real guest draws and releases. Scripted round verdicts exercise 1-0, 1-1, 2-1
## without assuming that a single fire bolt always defeats a healthy wizard.
const Pair = preload("res://scripts/duel/duel_pair.gd")
const BANS := ["water", "earth"]
var pair: Pair
var server := false
var seen := 0
var drawn := 0
var fired := 0
var casts := 0
var impacts := 0
var max_delta := 0.0
var finishing := false
var natural := false
var dropped := false
var rejoin := false
var resumed := 0
var sample_rtt := []
var checked := 0
var draft_rounds := 0
var chose := false
var draft_opened := 0
var reveal_seen := 0
var reveal_drop := false
var reveal_restored := false
var checked_draft := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var j := args.find("--probe") + 2
	server = args[j] == "host"
	natural = args.has("--natural")
	rejoin = args.has("--rejoin")
	pair = Pair.new()
	pair.received.connect(_resumed)
	add_child(pair)
	pair.failed.connect(func(s: String) -> void: _finish(false, s))
	pair.received.connect(_compare)
	pair.events_applied.connect(_world)
	pair.open(server, {"probe": true, "draft": server and args.has("--draft"),
		"clear_lane": natural, "rtt_ms": int(args[j + 2]), "port": int(args[j + 1]), "seed": 12})
	get_tree().create_timer(130.0).timeout.connect(func() -> void: _finish(false, "timeout"))


func _resumed(_d: Dictionary) -> void:
	if dropped:
		resumed += 1


func _world(batch: Array) -> void:
	for e: Array in batch:
		if e[0] == "cast":
			casts += 1
			print("REPLICA ", e.slice(0, 6))
		elif e[0] == "impact":
			impacts += 1


func _compare(d: Dictionary) -> void:
	for s in 2:
		var w := pair.m.wizard(s)
		var a: PackedFloat32Array = d.fighters[s].body
		for i in w.f.parts.size():
			var p: VoxelPart = w.f.parts[i]
			var j := 10 * i
			if is_instance_valid(p) and int(a[j + 7]) != 8:
				max_delta = maxf(max_delta, p.global_position.distance_to(Vector3(a[j], a[j + 1], a[j + 2])))
				checked += 1
	if pair.net.ping_ms > 0:
		sample_rtt.append(pair.net.ping_ms)


func _physics_process(_dt: float) -> void:
	if finishing or pair == null:
		return
	if pair.draft != null and pair.m == null and pair.draft.active:
		_choose()
		return
	if pair.waiting or pair.m == null or pair.m._building:
		return
	var m := pair.m
	if m.round_i != seen:
		seen = m.round_i
		if pair.draft != null:
			if not chose or not checked_draft or (rejoin and not server and not reveal_restored) \
					or reveal_seen == 0 or Time.get_ticks_msec() - reveal_seen < 3000 \
					or m.opts.get("bans") != BANS or m.casters[0].schools_banned != BANS or m.casters[1].schools_banned != BANS:
				_finish(false, "missing or mismatched draft")
				return
			draft_rounds += 1
		print("ROUND ", seen, " ", m.score)
		if server:
			m.casters[1].cast.connect(_fired)
			m.round_ended.connect(_round_result, CONNECT_ONE_SHOT)
			m.inputs[0].press(R)
			m.inputs[0].unpress(R)
		else:
			pair.commands.press(R)
			pair.commands.unpress(R)
	if not server and rejoin and seen == 1 and m.clock > 2.5 and not dropped and impacts > 0:
		dropped = true
		print("DROP peer between casts")
		pair.net.multiplayer.multiplayer_peer.close()
		pair.net._on_server_disconnected()
		return
	if m.phase == "match_over":
		var ok := m.rounds.size() == seen and seen >= 2 and pair.frames > 12
		if not natural:
			ok = ok and seen == 3 and m.score == [2, 1]
		else:
			ok = ok and m.score[1] > 0
		if server:
			ok = ok and casts == seen and pair.accepted > 10
		else:
			ok = ok and casts >= seen and impacts > 0 and max_delta < 0.002 and checked > 100
			if rejoin:
				ok = ok and resumed > 5
		_finish(ok, str(m.score))
	elif m.phase == "fight":
		if server:
			if not natural and m.clock > 4.0 and m.round_i == fired:
				m.court.rules.round_over.emit(1 if seen == 2 else 0, 0 if seen == 2 else 1, "body")
			elif m.clock > 10.0 and m.round_i != fired:
				_finish(false, "no release")
		elif m.clock > 0.2 and drawn != seen:
			drawn = seen
			pair.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
		elif pair.commands.charged and fired != seen:
			fired = seen
			if natural:
				var target := m.wizard(0).f.torso.global_position
				var delta: Vector3 = target - m.cams[1].global_position
				pair.commands.aim(atan2(delta.x, delta.z), atan2(delta.y, Vector2(delta.x, delta.z).length()))
			else:
				pair.commands.aim(m.cams[1].yaw, -0.14)
			pair.commands.press(R)
			pair.commands.unpress(R)


func _choose() -> void:
	var draft := pair.draft
	var now := Time.get_ticks_msec()
	if draft_opened == 0:
		draft_opened = now
	if not chose:
		# Guest goes first. The host receives no choice until it has locked.
		if not draft.bans.is_empty() or (server and draft._rules.ready()):
			_finish(false, "early disclosure")
			return
		if server and now - draft_opened < 500:
			return
		if draft.pick("unknown") or not draft.pick(BANS[0 if server else 1]) or draft.pick("air"):
			_finish(false, "bad draft lock")
			return
		chose = true
	if draft._until > 0 and reveal_seen == 0:
		reveal_seen = now
		print("DRAFT REVEAL ", draft.bans)
		if draft.bans != BANS or draft.matches(["air", "earth"]):
			_finish(false, "incorrect reveal")
			return
		# Invalid variants, duplicate or changed choices and stale messages
		# cannot replace either commitment or acknowledge an unseen result.
		for bad in [null, 0, true, {}, [], ["fire"], ["fire", "unknown"], ["air", "earth"], "unknown"]:
			draft.receive({"session": pair._session, "action": bad})
			draft.receive({"session": pair._session, "action": "choice", "school": bad})
			draft.receive({"session": pair._session, "action": "seen" if server else "reveal", "bans": bad})
		draft.receive({"session": pair._session - 1, "action": "seen", "bans": BANS})
		draft.receive({"session": pair._session, "action": "choice", "school": "air"})
		if draft.bans != BANS or draft.pick("air") or draft.accepts_build(BANS):
			_finish(false, "draft was unlocked or acknowledged early")
			return
		checked_draft = true
		if reveal_drop:
			reveal_restored = true
	if not server and rejoin and not reveal_drop and reveal_seen > 0 and now - reveal_seen > 400:
		reveal_drop = true
		reveal_seen = 0
		print("DROP peer during draft reveal")
		pair.net.multiplayer.multiplayer_peer.close()
		pair.net._on_server_disconnected()


func _round_result(info: Dictionary) -> void:
	print("VERDICT ", JSON.stringify(info))


func _fired(ev: CastEvent) -> void:
	print("HOST CAST ", seen, " ", ev.slot, " ", ev.spec.subject, " ", ev.spec.form)
	if ev.slot == 1 and ev.spec.subject == "fire" and ev.spec.form == "bolt":
		fired = seen
		casts += 1


func _finish(ok: bool, why: String) -> void:
	if finishing:
		return
	finishing = true
	sample_rtt.sort()
	print("PAIR_RESULT ", JSON.stringify({"host": server, "passed": ok, "reason": why,
		"draft_rounds": draft_rounds, "bans": pair.draft.bans if pair.draft != null else [],
		"reveal_restored": reveal_restored,
		"round": seen, "post_drop_frames": resumed, "casts": casts, "impacts": impacts, "frames": pair.frames, "commands": pair.accepted,
		"rejected": pair.rejected, "max_applied_error_m": max_delta, "compared_parts": checked,
		"ping_ms": sample_rtt[sample_rtt.size() / 2] if not sample_rtt.is_empty() else -1}))
	await get_tree().create_timer(1.5 if server else 0.35).timeout
	pair.close()
	await frames(6)
	get_tree().quit(0 if ok else 1)
