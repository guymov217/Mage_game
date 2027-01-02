extends Node
## Two real instances of a friends' room: the host's and his guest's, over loopback with a delay (tools/magic_pair_probe.py).
## The guest's own hand puts up two doors, walks through them and wakes a table; the host's hand gives him glass boots.
## Both write down four times a second what stands, whose boots are glass and what walks where, by the host's clock.
const Pair := preload("res://scripts/duel/duel_pair.gd")
const Room := preload("res://tests/friends_kit.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Doors := preload("res://scripts/duel/school_portals.gd")
var pair: Pair
var server := false
var rejoin := false
var plan_file := ""
var plan := {}
var done := false
var said := -1
var crossings := 0
var max_gap := 0.0
var batches := 0
var bytes := 0
var dropped := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var j := args.find("--probe") + 2
	server = args[j] == "host"
	rejoin = args.has("--rejoin")
	plan_file = args[j + 3]
	pair = Pair.new()
	add_child(pair)
	pair.failed.connect(func(s: String) -> void: _finish(false, s))
	pair.events_applied.connect(func(batch: Array) -> void:
		batches += 1
		bytes += var_to_bytes(batch).size()
		for a: Array in batch:
			if a[0] == "cross":
				crossings += 1
				print("GUEST sees seat %d cross" % a[1]))
	pair.open(server, {"party":true, "arena":"lake", "rtt_ms":int(args[j + 2]), "port":int(args[j + 1]), "seed":21})
	get_tree().create_timer(170.0).timeout.connect(func() -> void: _finish(false, "timeout at " + step))
	_run.call_deferred()


var step := "opening"


func _finish(ok: bool, why: String) -> void:
	if done:
		return
	done = true
	print("PAIR_RESULT ", JSON.stringify({"passed":ok, "reason":why, "crossings":crossings, "batches":batches, "bytes":bytes, "rejected":pair.rejected}))
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0 if ok else 1)


func _until(what: String, test: Callable, seconds := 25.0) -> bool:
	step = what
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not done:
		if test.call():
			return true
		await get_tree().physics_frame
	_finish(false, "never: " + what)
	return false


func _m() -> DuelMatch:
	return pair.m if is_instance_valid(pair.m) and not pair.m._building and is_instance_valid(pair.m.court) else null


func _run() -> void:
	if not await _until("the fight", func(): return _m() != null and not pair.waiting, 90.0):
		return
	if server:
		pair.m.inputs[0].press(pair.m.inputs[0].wand_hand())
		pair.m.inputs[0].unpress(pair.m.inputs[0].wand_hand())
	else:
		pair.commands.press(pair.m.inputs[1].wand_hand())
		pair.commands.unpress(pair.m.inputs[1].wand_hand())
	if not await _until("the bow", func(): return _m() != null and pair.m.phase == "fight", 30.0):
		return
	Room.open_ice(pair.m)
	if server:
		await _host()
	else:
		await _guest()


# ------------------------------------------------------------------------------------------------ the host

func _host() -> void:
	var m := pair.m
	var home := Room.home(m)
	if home == null:
		_finish(false, "no academy in the friends' room")
		return
	var rules := m.court.get_node_or_null("PartyRules")
	if rules != null:
		rules.set_physics_process(false)
	var b: Breakable
	for it: Node in get_tree().get_nodes_in_group(&"party_furniture"):
		if b == null and m.court.is_ancestor_of(it):
			b = it as Breakable
	m.inputs[0].human = false
	m.inputs[0].frame_clock = true
	m.cams[0].frame_clock = true
	m.casters[0].charge_max_s = 30.0
	m.casters[1].cast.connect(func(_ev): _eye())
	var d: Node = home.doors(1)
	var spots := []
	for x in range(-9, 10):
		for z in range(-9, 10):
			var a := Vector3(x * 0.8, 0, z * 0.8)
			if spots.is_empty() and a.distance_to(b.global_position) > 4.0 and d._stand(d._floor(a), Vector3.RIGHT) and d._stand(d._floor(a + Vector3.RIGHT * 5.0), Vector3.RIGHT) \
					and Room.clear(m, a + Vector3(2.5, 1.25, 3.6), a + Vector3(0, 0.3, 0)) and Room.clear(m, a + Vector3(2.5, 1.25, 3.6), a + Vector3(5, 0.3, 0)) and Room.clear(m, a + Vector3(2.5, 1.8, 3.6), a + Vector3(2.5, 0.2, 3.6)):
				spots = [a, a + Vector3.RIGHT * 5.0]
	Room.put(m, 1, (spots[0] + spots[1]) * 0.5 + Vector3(0, 0, 3.6))
	Room.put(m, 0, Vector3(-b.global_position.x * 0.6, 0, -b.global_position.z * 0.6))
	var f := FileAccess.open(plan_file, FileAccess.WRITE)
	f.store_var({"doors":spots, "table":b.global_position + Vector3.UP * 0.87})
	f.close()
	if not await _until("both doors", func(): return home.gate_rows(1).size() == 4, 60.0):
		return
	var gate: Array = home.gate_rows(1)
	Room.put(m, 1, gate[0] + gate[1] * 1.3)
	var crossed := []
	home.told.connect(func(r):
		if r[0] == "cross":
			crossed.append(r))
	if not await _until("a crossing", func(): return not crossed.is_empty()):
		return
	await get_tree().create_timer(0.6).timeout
	# Glass under his feet, by the host's own wand.
	Room.put(m, 1, Room.place(m, 1, b.global_position, 3.4, 0.6))
	await get_tree().create_timer(0.5).timeout
	Room.put(m, 0, Room.place(m, 0, m.wizard(1).f.torso.global_position, 3.0, 0.2, [1]))
	await get_tree().create_timer(0.4).timeout
	for attempt in 4:
		var feet := RuneTrap.feet_of(m.wizard(1).f)
		var ev := await Room.cast(self, m, 0, ["alchemy"], "rune", ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5)
		print("HOST rune ", attempt, " cast ", ev != null, " at ", ev.lock_point if ev != null else Vector3.INF, " feet ", feet, " from ", m.wizard(0).tip())
		for i in 200:
			await get_tree().physics_frame
			if home.boots_left(1) > 0.0:
				break
		if home.boots_left(1) > 0.0:
			break
	if not await _until("glass boots", func(): return home.boots_left(1) > 0.0, 2.0):
		return
	m.inputs[1].arm_load = float(Tuning.value("lab.mud_cast").arm_load)      # (as mud on his wand arm has it)
	await get_tree().create_timer(3.0).timeout
	m.inputs[1].arm_load = 0.0
	print("HOST table ", b.global_position, " broken ", b.broken, " guest at ", m.wizard(1).f.torso.global_position)
	m.court.solid.contacted.connect(func(p, h):
		if p.caster == m.wizard(1).f:
			print("HOST ", p.school, " of the guest lands at ", h.at, " on ", h.get("collider"), " table whole ", is_instance_valid(b) and not b.broken))
	m.casters[1].fizzled.connect(func(_s, _at, why): print("HOST the guest's drawing ", why))
	if not await _until("a table that walks", func(): return home.march != null and home.march.rows.any(func(r): return int(r.hops) >= 2), 50.0):
		return
	await get_tree().create_timer(3.0).timeout
	_finish(m.court.get_node("FriendsWire").dropped == 0, "played")


# ------------------------------------------------------------------------------------------------ the guest

func _guest() -> void:
	while not FileAccess.file_exists(plan_file):
		await get_tree().physics_frame
	await get_tree().create_timer(0.7).timeout
	plan = FileAccess.open(plan_file, FileAccess.READ).get_var()
	var magic := func() -> Node: return pair.m.court.get_node_or_null("FriendsWire") if _m() != null else null
	if magic.call() == null:
		_finish(false, "no pictures of the academy on the guest's side")
		return
	for i in 2:
		if not await _throw(["space"], plan.doors[i], func(): return magic.call() != null and magic.call().doors.has(1) and magic.call().doors[1].flat.size() >= (i + 1) * 2):
			return
	if rejoin:
		print("DROP the guest's line")
		dropped = true
		pair.net.multiplayer.multiplayer_peer.close()
		pair.net._on_server_disconnected()
		if not await _until("the line again", func(): return _m() != null and not pair.waiting and not pair._opening, 40.0):
			return
		if not await _until("the doors again", func(): return magic.call() != null and magic.call().doors.has(1) and magic.call().doors[1].flat.size() == 4, 6.0):
			return
		print("BACK, and the doors stand")
	# (the host has put him before the first door)
	await get_tree().create_timer(0.5).timeout
	var flat: Array = magic.call().doors[1].flat
	var way: Vector3 = -(flat[1] as Vector3)
	pair.commands.aim(atan2(way.x, way.z), 0.0)
	pair.commands.move(Vector2(0, 1))
	var ok := await _until("his own crossing", func(): return crossings > 0, 12.0)
	pair.commands.move(Vector2.ZERO)
	if not ok:
		return
	if not await _until("his glass boots", func(): return magic.call() != null and magic.call().boots.has(1), 60.0):
		return
	# One quick turn with mud on the arm: his own eye comes round less, and the host's copy no further behind than that.
	var hand: CasterInput = pair.m.inputs[1]
	if not await _until("the mud on his arm", func(): return hand.told_share < 1.0, 2.5):
		return
	var flick := InputEventMouseMotion.new()
	flick.relative = Vector2(60.0 / Tuning.f("camera.sensitivity_deg_per_px"), 0.0)
	var yaw := hand.cam.yaw
	pair.commands.input(flick, hand)
	print("FLICK ", JSON.stringify({"t":pair.m.clock, "deg":rad_to_deg(absf(wrapf(hand.cam.yaw - yaw, -PI, PI)))}))
	if not await _until("the mud off again", func(): return hand.told_share == 1.0, 6.0):
		return
	if not await _throw(["animation"], plan.table, func(): return magic.call() != null and not magic.call().march.rows.is_empty()):
		return
	if not await _until("the end", func(): return pair.closed or pair.waiting or (_m() != null and magic.call().march.rows.any(func(r): return int(r.hops) >= 2)), 20.0):
		return
	await get_tree().create_timer(1.5).timeout
	_finish(pair.rejected == 0, "played")


## The guest draws with his own pen and clicks at `at`; again when it did not come out.
func _throw(ids: Array, at: Vector3, seen: Callable) -> bool:
	for attempt in 6:
		var m := pair.m
		var st := Room.stroke(m, 1, ids, "bolt", {"seed":700 + attempt, "screen":Vector2(1280, 720)})
		if st == null:
			continue
		if not await _until("a free wand", func(): return _m() != null and not pair.commands.charged and pair.m.inputs[1].can_cast, 8.0):
			return false
		pair.commands.stroke(st)
		var end := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < end and not pair.commands.charged:
			await get_tree().physics_frame
		if not pair.commands.charged:
			continue
		for i in 60:      # (the eye goes round him as he turns)
			_look_at(at)
			await get_tree().physics_frame
		await get_tree().create_timer(0.3).timeout
		_eye()
		pair.commands.press(st.hand)
		pair.commands.unpress(st.hand)
		end = Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < end:
			if seen.call():
				return true
			await get_tree().physics_frame
		print("AGAIN ", ids, " ", attempt)
	_finish(false, "never: %s of the guest" % [ids])
	return false


## His mouse turns his own eye, and the command carries where it looks: a bare commands.aim() would leave his picture behind.
func _look_at(at: Vector3) -> void:
	var ci: CasterInput = pair.m.inputs[1]
	var delta: Vector3 = at - ci.cam.global_position
	var px := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	var ev := InputEventMouseMotion.new()
	ev.relative = -Vector2(wrapf(atan2(delta.x, delta.z) - ci.cam.yaw, -PI, PI), atan2(delta.y, Vector2(delta.x, delta.z).length()) - ci.cam.pitch) / px
	pair.commands.input(ev, ci)


# ------------------------------------------------------------------------------------------------ what both write down

## The guest's eye and what is under his crosshair: at his click on his own machine, at the shot on the host's.
func _eye() -> void:
	var cam: MagisterCam = pair.m.cams[1]
	var hit := cam.aim_hit()
	print("EYE ", JSON.stringify({"t":pair.m.clock, "eye":_flat(cam.global_position), "yaw":cam.yaw, "pitch":cam.pitch, "at":_flat(hit.point), "on":str(hit.collider)}))


func _physics_process(_dt: float) -> void:
	var m := _m()
	if m == null or m.phase != "fight" or done:
		return
	var k := int(floorf(m.clock * 4.0))
	if k == said or not m.court.has_node("FriendsWire"):
		return
	said = k
	var wire: Node = m.court.get_node("FriendsWire")
	var row := {"k":k, "doors":{}, "boots":[], "march":{}, "seat":[], "yaw":m.cams[1].yaw}
	if server:
		for r: Array in wire._all_doors():
			row.doors[str(r[0])] = r[1].size() / 2
		for r: Array in wire._all_boots():
			row.boots.append(r[0])
		for r: Dictionary in (wire.home.march.rows if wire.home.march != null else []):
			row.march[str(wire.home._index[r.b.get_instance_id()])] = _flat(r.b.global_position)
	else:
		for slot: int in wire.doors:
			row.doors[str(slot)] = wire.doors[slot].flat.size() / 2
		row.boots = wire.boots.keys()
		for r: Dictionary in wire.march.rows:
			row.march[str(wire.props.find(r.b))] = _flat(r.b.global_position)
	row.seat = _flat(m.wizard(1).f.torso.global_position)
	print("SNAP ", JSON.stringify(row))


func _flat(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
