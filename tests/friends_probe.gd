extends "res://tests/duel_a_kit.gd"
## Real ENet inputs, poses, gravity, ice, elimination and round transitions.
## Only this isolated test authority scripts knockouts to finish both rounds.
const Party := preload("res://scripts/duel/party_rules.gd")

var actor: Variant
var role := ""
var count := 0
var teams := false
var open_arena := false
var lean := false
var returned := false
var intruder := ""
var impact_at := -1.0
var fixture_at := -1.0
var dodge_requested := false
var shield_end := 0.0
var knockout := false
var winner := -1
var deadline := 0
var done_testing := false
var rounds := []
var seat := -1
var observed := 0
var bow := false
var drawn := false
var fired := false
var casts := {}
var arena := ""
var dodged := false
var dash_m := 0.0
var holes := 0
var out_seen := false
var movement := 0.0
var warning := ""
var pulse := ""
var start: Vector3
var scratch := ""
var _state := ""
var _proof := false
var _sample_seen := 0
var _water_at := -1.0
var _silenced := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--probe") + 2
	role = args[i]
	var port := int(args[i + 1])
	count = OS.get_environment("ORDAN_FRIENDS_PROBE").to_int()
	teams = OS.get_environment("ORDAN_PROBE_TEAMS") == "1"
	open_arena = OS.get_environment("ORDAN_PROBE_OPEN") == "1"
	lean = OS.get_environment("ORDAN_PROBE_LEAN") == "1"
	_proof = OS.get_environment("ORDAN_GALLERY_PROOF") == "1"
	winner = (count >> 1) if teams else count - 1
	arena = OS.get_environment("ORDAN_PROBE_ARENA")
	scratch = OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\", "/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if not scratch.is_absolute_path() or not scratch.get_file().begins_with("run-") or count <= 2 \
			or not DuelMatch.Arenas.valid_room(count, teams, open_arena) or arena not in DuelMatch.Arenas.GROUP \
			or (_proof and (arena!="bell_market" or OS.get_environment("ORDAN_PROBE_GALLERY")!="1" or not Save._scratch)) \
			or (lean and (not open_arena or role == "server")) \
			or not user.to_lower().begins_with(scratch.path_join(role).to_lower() + "/") \
			or DisplayServer.get_name() != "headless" or Save.path != "user://test_save_%d.json" % OS.get_process_id():
		_finish(false, "use tools/league_probe.py --friends with a valid group")
		return
	deadline = Time.get_ticks_msec() + (420000 if open_arena else 300000)
	if _proof and role in ["viewer","viewer2"]:
		# Keep the normal ENet handshake and GalleryClient. Register after
		# watch() so the probe can only see a frame the board has accepted.
		set_physics_process(false)
		actor = preload("res://scripts/duel/league/gallery_client.gd").new()
		add_child(actor)
		actor.watch("127.0.0.1",port)
		actor.net.message.connect(_accepted)
	elif role == "server":
		actor = preload("res://scripts/duel/league/league_server.gd").new()
		add_child(actor)
		if _proof:
			var stream := ObservedFeed.new()
			stream.published = _authority
			actor.gallery = stream
		if not actor.open_server({"probe": true, "port": port, "players": count, "teams": teams, "friends_arena": arena, "open_arena": open_arena,
				"gallery": OS.get_environment("ORDAN_PROBE_GALLERY") == "1"}):
			_finish(false, "server startup")
			return
		actor.net.message.connect(_watch_input)
		print("LEAGUE_READY")
	else:
		actor = LeanPeer.new() if lean else preload("res://scripts/duel/league/league_client.gd").new()
		add_child(actor)
		actor.open_client({"probe": true, "port": port, "address": "127.0.0.1"})


## The publisher and client do not share any data outside normal ENet.
## Python joins two independently recorded observations by sequence.
## Only public, quantized poses and street fixtures go to the local logs.
class ObservedFeed extends "res://scripts/duel/league/gallery_feed.gd":
	var published: Callable

	func publish(net: Variant, packet: Dictionary, reliable := false) -> void:
		super.publish(net,packet,reliable)
		if not packet.has("winner"):
			published.call(serial)


func _authority(seq: int) -> void:
	var m: DuelMatch = actor.m
	var bodies := []
	for i in count:
		var w := m.wizard(i)
		var valid := is_instance_valid(w.f.torso)
		var pt: Vector3 = w.f.torso.global_position if valid else m.court.spawns[i].global_position
		var at := Vector2(pt.x,pt.z).snappedf(0.02)
		var out := m.court.rules.out.has(w.get_instance_id())
		var ward := DuelWard.of(w)
		bodies.append([roundi(at.x*100),roundi(at.y*100),clampi(roundi(pt.y*100),-32767,32767) if valid else 0,
			posmod(roundi(w.face_yaw*256.0/TAU),256),out,not out and is_instance_valid(ward) and ward.up])
	var bells := []
	for prop: Dictionary in m.court.relics.props:
		if prop.kind=="bell":
			var p: Vector3 = prop.body.position
			bells.append([roundi(p.x*100),roundi(p.z*100),prop.state])
	var cover := 0
	for prop in m.court.low_walls + m.court.screens:
		if is_instance_valid(prop) and not prop.broken and is_instance_valid(prop.whole_shape) \
				and not prop.whole_shape.disabled and prop.whole_shape.is_inside_tree():
			cover += 1
	print("PUBLIC_POSE ",JSON.stringify([seq,m.round_i,bodies,bells,cover]))


func _accepted(kind: String, packet: Variant, sender: int) -> void:
	if sender!=1 or kind!="duel_out" or not packet is Dictionary or packet.get("op")!="gallery" \
			or packet.has("winner") or actor.last!=packet.get("seq") or actor.last<=_sample_seen:
		return
	var board = actor.board
	var sheet: Dictionary = board.sheet
	if sheet.get("seq")!=actor.last or sheet.teams!=teams or sheet.coop or sheet.figures.size()!=count \
			or board.pedestals.size()!=count or board.bell_states.size()!=count or var_to_bytes(sheet).size()>1200:
		print("GALLERY_ERROR bad public sample")
		return
	_sample_seen = actor.last
	var scene := preload("res://scripts/duel/league/gallery_frame.gd").read(sheet.scene,count)
	var bodies := []
	var bells := []
	for i in count:
		var fig: Array = sheet.figures[i]
		var pose: Vector2 = scene.poses[i]
		bodies.append([roundi(fig[0].x*100),roundi(fig[0].y*100),roundi(pose.x*100),
			roundi(pose.y*256.0/TAU),fig[1],fig[2]])
		var p: Vector2 = board.pedestals[i]
		bells.append([roundi(p.x*100),roundi(p.y*100),board.bell_states[i]])
	print("PUBLIC_POSE ",JSON.stringify([_sample_seen,sheet.round,bodies,bells,scene.cover.size()]))


## Only after the normal first bell has discharged. Arm a second real
## pedestal, then cancel with Water while it is still in its warning.
func _silence_second(m: DuelMatch) -> bool:
	if _silenced or fixture_at<0.0 or m.clock<fixture_at+0.25:
		return true
	var relics: Variant = m.court.relics
	var bells := []
	for prop: Dictionary in relics.props:
		if prop.kind=="bell":
			bells.append(prop)
	if bells.size()!=count or bells[0].state!=relics.SPENT:
		return false
	var second: Dictionary = bells[1]
	if _water_at<0.0:
		if second.state!=relics.READY or not relics.contact(second.body,"fire",0):
			return false
		_water_at = m.clock+0.55
	elif m.clock>=_water_at:
		_silenced = second.state==relics.ACTIVE and m.clock<float(second.due) \
			and relics.contact(second.body,"water",1) and second.state==relics.READY
		return _silenced
	return true


## Observe commands after dispatch. Only this isolated probe records them.
func _watch_input(kind: String, data: Variant, peer: int) -> void:
	if kind != "duel_in" or data.get("op") != "input" or actor.state != "play" or actor.m._building:
		return
	var s: int = actor.seats.find(peer)
	if s < 0 or actor.m.round_i != 1 or data.body.ops.is_empty():
		return
	var cmd: Variant = actor._commands[s]
	var ci: CasterInput = actor.m.inputs[s]
	if cmd._last != data.body.seq or data.body.ops[0].x != cmd.PEN or data.body.ops[-1].x != cmd.PEN:
		print("INPUT ", s, " ", actor.m.clock, " seq=", data.body.seq, " accepted=", cmd._last, " ops=",
			data.body.ops[0].x, "..", data.body.ops[-1].x, " state=", ci.state(), " can_draw=", ci.can_begin(R))


func _physics_process(_dt: float) -> void:
	if done_testing or actor == null:
		return
	if Time.get_ticks_msec() >= deadline or actor.state in ["error", "draft", "lobby"]:
		_finish(false, "timeout or wrong state " + str(actor.state))
		return
	if actor.state != _state:
		_state = actor.state
		print("STATE ", role, " ", _state, " ", Time.get_ticks_msec())
	var server := role == "server"
	var expected := 1 if open_arena else 2
	if server and actor.state == "idle" and observed > 0:
		if DirAccess.get_files_at(scratch).size() >= count:
			_finish(observed == expected and casts.size() == count and actor.store.server_id.is_empty(), "referee")
		return
	if actor.state == "result":
		var verdict: Dictionary = actor.last_result
		var marker := FileAccess.open(scratch.path_join(role + ".done"), FileAccess.WRITE)
		marker.close()
		_finish(observed == expected and out_seen and fired and verdict.winner == winner \
			and verdict.teams == teams and verdict.open_arena == open_arena and not verdict.forfeit \
			and verdict.score == _scores(expected) and actor.profile.is_empty(), "standing")
		return
	if actor.state != "play" or (not server and actor.waiting):
		return
	var m: DuelMatch = actor.m
	if not is_instance_valid(m) or m._building:
		return
	if m.opts.arena != arena or actor.arena != arena or not actor.party or actor.ranked or actor.players != count or m.score.size() != count \
			or actor.teams != teams or m.opts.teams != teams or m.opts.party == teams \
			or actor.open_arena != open_arena or m.opts.open_arena != open_arena \
			or (not lean and m.court.wizards.size() != count) or m.court.has_node("PartyRules") != (server and not teams):
		_finish(false, "wrong mode")
		return
	if observed != m.round_i:
		observed = m.round_i
		seat = 0 if server else actor.local_seat
		bow = false
		rounds.append(DuelMatch.Arenas.layout(m.court))
		print("FRIENDS ", role, " seat ", seat, " round ", observed, " layout ", rounds.back())
		if server and observed == 1:
			for cs: Caster in m.casters:
				cs.cast.connect(_cast)
				cs.fizzled.connect(func(st: Stroke, _p: Vector3, _why: String): print("FIZZLE ",cs.wizard.slot," ",st.size()," ",st.duration()))
				cs.charged.connect(func(ev: CastEvent): print("CHARGE ",ev.slot," ",ev.spec.form," ",ev.stroke.duration()))
				cs.cancelled.connect(func(_st: Stroke, info: Dictionary): print("CANCEL ",cs.wizard.slot," ",info.reason))
				cs.refused.connect(func(ev: CastEvent): print("REFUSED ",ev.slot," ",ev.spec.form))
		if observed == 2 and (m.is_out(0) or m.score.back() != 1 or (arena == "lake" and not m.court.ice.snapshot().is_empty())):
			_finish(false, "round not restored")
			return
		if observed == 2 and m.score != _scores(1):
			_finish(false, "first round did not score for every winner")
			return
	if m.phase == "bow" and not server and not bow:
		bow = true
		actor.commands.press(R)
		actor.commands.unpress(R)
	if m.phase != "fight":
		return
	if _proof and server and observed==1 and not _silence_second(m):
		_finish(false,"second bell did not clear before its deadline")
		return
	if open_arena:
		_open_play(m, server)
		return
	if observed == 1:
		# A passive stream of quiet bells cannot prove that the public
		# warning and discharge survive the real network round trip.
		# All valid short and team rooms use this contact. Open matches
		# already exercise the first prop and replica clock in _open_play.
		if server and arena == "bell_market" and fixture_at < 0.0 \
				and m.clock >= 2.0 and OS.get_environment("ORDAN_PROBE_GALLERY") == "1":
			var bell: Dictionary = m.court.relics.props[0]
			if bell.kind != "bell" or not m.court.relics.contact(bell.body, "fire", 0):
				_finish(false, "could not arm the first market bell")
				return
			fixture_at = bell.due
		if not teams:
			var next: Dictionary = Party.current(m)
			if next.index == 1 and next.due > 0.0 and next.due <= Tuning.f("party.warning_s"):
				warning = next.id
			if next.index == 1 and next.due < -0.1 and pulse.is_empty():
				if server:
					for event in m.round_log:
						if event.what == "party" and event.index == 1:
							pulse = event.id
				else:
					pulse = next.id
		var pos := m.wizard(seat).f.torso.global_position
		if m.clock < 2.0:
			start = pos
		if m.clock > 4.5:
			movement = maxf(movement, Vector2(start.x, start.z).length() - Vector2(pos.x, pos.z).length())
		if arena == "lake":
			holes = maxi(holes, m.court.ice.snapshot().size())
		if m.is_out(0) and not m.is_out(1):
			out_seen = true
		if not server:
			if not drawn and m.clock > 0.6 + 0.1 * seat:
				drawn = actor.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
			elif drawn and actor.commands.charged and not fired:
				actor.commands.aim(m.cams[seat].yaw, -0.64 if arena == "lake" else 0.0)
				actor.commands.press(R)
				actor.commands.unpress(R)
				fired = true
				print("FIRE ", seat, " ", m.clock)
	else:
		var origin: Vector3 = m.court.spawns[seat].position
		if not server and not dodged and m.clock > 0.4:
			var axis := origin.normalized() if arena == "lake" else Vector3(0, 0, 1 if origin.z >= 0 else -1)
			if arena == "library" and is_zero_approx(origin.z):
				# The centre member of a trio starts between two dividers.
				axis = -origin.normalized()
			var cam: MagisterCam = m.cams[seat]
			actor.commands.move(Vector2(axis.dot(cam.flat_right()), axis.dot(cam.flat_forward())))
			actor.commands.dodge()
			dodged = true
		elif not server and dodged and m.clock > 0.55:
			actor.commands.move(Vector2.ZERO)
		var here := m.wizard(seat).f.torso.global_position
		dash_m = maxf(dash_m, Vector2(origin.x - here.x, origin.z - here.z).length())
	if server:
		if observed == 1 and m.clock > 5.0 and not m.is_out(0):
			m.court.rules._out(m.wizard(0), "ko")
		if teams and observed == 2 and m.clock > 1.5 and not m.is_out(winner):
			# Only the last member survives to clinch the match.
			for i in range(winner, count - 1):
				m.court.rules._out(m.wizard(i), "ko")
		var first_end := 6.5 if teams else Tuning.f("party.first_s") + Tuning.f("party.interval_s") + 0.9
		if m.clock > (first_end if observed == 1 else 2.0):
			for i in winner:
				m.court.rules._out(m.wizard(i), "ko")


func _open_play(m: DuelMatch, server: bool) -> void:
	if m.court.relics != null and fixture_at < 0 and m.clock >= 1.0:
		# Inject the same activation as a collision, then check that clients
		# actually received the authoritative fuse, growth or sentinel timer.
		var p: Dictionary = m.court.relics.props[0]
		if server and p.state == 0:
			m.court.relics.contact(p.body, "water" if p.kind == "seed" else "fire", 0)
		if lean:
			if actor.prop_state.size() >= 3 and actor.prop_state[0] == 1.0:
				fixture_at = actor.prop_state[1]
		elif p.state == 1:
			fixture_at = p.due
	if not server:
		if not drawn and m.clock > 0.6 + 0.1 * seat:
			drawn = actor.commands.stroke(stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)}))
		elif drawn and actor.commands.charged and not fired:
			actor.commands.aim(0.0, 1.1)
			actor.commands.press(R)
			actor.commands.unpress(R)
			fired = true
	if server and not knockout and casts.size() == count and m.clock > 3.0:
		knockout = true
		m.credit(0, winner)
		m.wizard(0).f.die("heart")
	var out: bool = actor.first.out if lean else m.is_out(0)
	if out and m.return_at[0] > m.clock and m.score == _scores(1):
		out_seen = true
	if not out and m.life[0] == 1 and m.score == _scores(1):
		var mana: float = actor.first.mana if lean else m.casters[0].pool.mana
		if m.return_at[0] == 0.0 and m.protected_until[0] > m.clock and is_equal_approx(mana, Tuning.f("mana.max")):
			returned = true
			shield_end = m.protected_until[0]
		if not server and seat == 0 and returned and not dodge_requested and m.wizard(0).f.on_ground:
			actor.commands.move(Vector2.RIGHT)
			actor.commands.dodge()
			dodge_requested = true
		var charges: int = actor.first.dash if lean else DuelDodge.of(m.wizard(0)).charges
		if charges < Tuning.i("defense.dodge_charges"):
			dodged = true
			if not server and seat == 0:
				actor.commands.move(Vector2.ZERO)
	# The first bonus falls halfway between the second and third regular
	# cues. Each peer reconstructs the warning from the shared clock/seed.
	var bonus := Tuning.f("party.first_s") + Tuning.f("party.interval_s") * 1.5
	if warning.is_empty() and m.clock >= bonus - Tuning.f("party.warning_s") and m.clock < bonus:
		var beat := Party.schedule(m.round_i, m.clock, m.opts.seed, count, true) if lean else Party.current(m)
		warning = beat.id
	if server and pulse.is_empty() and m.clock > bonus:
		for event: Dictionary in m.round_log:
			if event.what == "party" and event.index == 2:
				pulse = event.id
	var wave := Tuning.f("open.creature_every_s")
	if impact_at < 0.0 and m.clock >= wave and m.clock < wave * 2:
		if lean:
			# Lean clients validate the actual incoming pose without
			# constructing any local creatures or simulating their AI.
			if actor.incoming.size() == 1:
				var row: Dictionary = actor.incoming[0]
				if row.serial == 1 and row.at.is_finite():
					intruder = row.cid
					if row.impact_time >= wave:
						impact_at = row.impact_time
		elif m.open_rules.beasts.active.size() == 1:
			var a: Creature = m.open_rules.beasts.active[0]
			if a.serial == 1 and a.pos().is_finite() and is_instance_valid(a.visual) and (server or a.torso.freeze):
				intruder = a.cid
				if a.memory.impact_time >= wave:
					impact_at = a.memory.impact_time
	if server and returned and dodged and m.clock > shield_end + 0.5 and m.clock < m.round_s() - 1.0:
		# Keep the lead-in, first actual hunt, and final verdict on the
		# ordinary network clock. Skip the idle portions in this probe.
		if m.clock < bonus - 1.5:
			m.clock = bonus - 1.5
		elif m.clock > bonus + 0.5 and m.clock < wave - 1.0:
			m.clock = wave - 1.0
		elif impact_at >= wave and m.clock > impact_at + 1.0:
			m.clock = m.round_s() - 0.1
		elif m.clock > wave + 12.0:
			_finish(false, "first creature did not strike")
	elif server and not dodged and m.clock > 25.0:
		_finish(false, "no dodge after return")


func _scores(points: int) -> Array:
	var scores := []
	for s in count:
		scores.append(points if s >= winner else 0)
	return scores


func _cast(ev: CastEvent) -> void:
	print("RELEASE ", ev.slot, " ", ev.spec.form, " backfire=", ev.spec.backfire, " duration=", ev.stroke.duration())
	if ev.spec.form == "bolt" and not ev.spec.backfire and ev.stroke != null and ev.stroke.size() > 2:
		casts[ev.slot] = true


func _finish(ok: bool, reason: String) -> void:
	if done_testing:
		return
	done_testing = true
	if role == "server" and arena == "bell_market" and OS.get_environment("ORDAN_PROBE_GALLERY") == "1":
		ok = ok and fixture_at > 0.0 and (not _proof or _silenced)
	if open_arena:
		if arena in DuelMatch.Arenas.EXHIBITS:
			ok = ok and fixture_at > 0
		ok = ok and out_seen and returned and dodged and not intruder.is_empty() and impact_at > 0.0 \
			and warning in Party.EXTRAS and (role != "server" or warning == pulse)
	else:
		ok = ok and (teams or (movement > 0.4 and warning == pulse and pulse in ["whirl", "leap", "rush"])) \
			and dash_m > 1.0 and (holes >= 2 if arena == "lake" else holes == 0)
	print("LEAGUE_RESULT ", JSON.stringify({"passed": ok, "reason": reason, "role": role, "seat": seat,
		"open_arena": open_arena, "lean": lean, "returned": returned, "dodged": dodged,
		"intruder": intruder, "impact_at": impact_at, "warning": warning, "fixture_at": fixture_at,
		"rounds": rounds, "arena": arena, "teams": teams, "pulse": pulse, "dodge_m": dash_m, "casts": casts.keys(), "holes": holes, "pull_m": movement, "out_seen": out_seen}))
	if is_instance_valid(actor):
		if actor.has_method("close"):
			actor.close()
		else:
			actor.queue_free()
		await frames(6)
	get_tree().quit(0 if ok else 1)


## Optional peers still build and hash the real arena, send commands, decode
## every pose and validate the score. Full peers also restore all eight bodies.
class LeanPeer extends "res://scripts/duel/league/league_client.gd":
	var first: Dictionary
	var incoming := []
	var prop_state := PackedFloat32Array()

	func _guest_round(d: Dictionary) -> void:
		if d.round != 1 or d.arena != arena or not d.open_arena or local_seat == 0:
			_fail("Expected a full first seat")
			return
		m = DuelMatch.new()
		m.opts = {"open_arena": true, "party": true, "teams": false, "arena": arena, "seed": d.seed}
		m.round_i = d.round
		m.inputs.resize(players)
		add_child(m)
		m.set_physics_process(false)
		var rs := DuelMatch.round_seed(d.seed, m.round_i)
		seed(rs)
		var c := Arenas.make(arena)
		c.group_size = players
		c.open_arena = true
		c.build_seed = rs if rs != 0 else 1
		m.add_child(c)
		c.build(true)
		c.party_spawns(players)
		c.process_mode = Node.PROCESS_MODE_DISABLED
		m.court = c
		initial_layout = Arenas.layout(c)
		commands = Commands.new()
		_ready_round = m.round_i
		_send_guest({"op": "ready", "round": m.round_i, "arena": arena, "layout": initial_layout})

	func _match_packet(data: Dictionary) -> void:
		if data.op not in ["world", "ice", "journal", "hud"]:
			super._match_packet(data)

	func _apply_pose(d: Dictionary) -> void:
		if d.seq <= _seq or d.round != m.round_i or d.fighters.size() != players:
			return
		if _first:
			_first = false
			_resume()
		_seq = d.seq
		m.phase = d.phase
		m.clock = d.clock
		incoming = d.beasts
		prop_state = d.get("relics", PackedFloat32Array())
		m.score = d.score
		m.life.clear()
		for fighter in d.fighters:
			m.life.append(fighter.life)
		first = d.fighters[0]
		m.return_at = [first.return_at]
		m.protected_until = [first.protected_until]
		commands.charged = d.fighters[local_seat].charged
		commands.playing = m.phase == "fight"
