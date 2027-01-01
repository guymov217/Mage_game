extends "res://tests/film_furniture.gd"
## Pictures and films of the furniture lifted and thrown (PartyHeave). Not a suite.
##   -- --probe film_heave stills sketch      four moments of one throw: before, lifted, flying, burst
##   -- --probe film_heave film               the film's scenes (ORDAN_FILM_ONLY=table,cabinet,ward,wrong)
const Heave := preload("res://scripts/duel/party_heave.gd")

## name, arena, the thing (the nearest to here), the thrower, the rival, the lens, what it looks at, field of view, how far it goes
## with the thing (0-1), what the rival does ("" stands, "ward", "rides", "grips": takes the thrower the same way while his table hangs), seconds after the burst, a further turn of the
## thrower's look (degrees, up), then for who needs it: seconds after the burst at which the lens jumps near him and where it stands
## then, from his body (he climbs out; for "grips" over the thrown man), and what was cleared away before because it stands between the lens and the two
const SCENES := [
	["table", "greenhouse", [-3.5, 4.0], [-0.9, 4.2], [-5.2, 5.5], [-2.7, 1.6, 7.9], [-3.3, 1.1, 4.7], 60.0, 0.15, "", 1.6, 0.0],
	["cabinet", "alchemy_lab", [8.6, 1.7], [10.9, 1.8], [6.3, 1.2], [8.0, 1.6, -2.6], [7.9, 1.25, 1.4], 58.0, 0.25, "", 2.5, 0.0, 0.8, [1.7, 0.7, -1.2], [8.6, -1.7]],
	["ward", "greenhouse", [-3.5, 4.0], [-0.9, 4.2], [-5.2, 5.5], [-2.9, 1.5, 7.7], [-3.3, 1.1, 4.8], 60.0, 0.25, "ward", 1.1, 0.0],
	["wrong", "greenhouse", [-3.5, 4.0], [-0.9, 5.0], [-4.9, 6.4], [-2.6, 1.6, 8.5], [-2.9, 1.1, 5.0], 58.0, 0.1, "grips", 3.2, 0.0, 1.7],
]


func _film() -> void:
	Tuning.entry("party.first_s").value = 80.0
	if OS.get_cmdline_user_args().has("sketch"):
		await _sketch()
		get_tree().quit()
		return
	for row: Array in (JSON.parse_string(OS.get_environment("ORDAN_FILM_HEAVE")) if OS.has_environment("ORDAN_FILM_HEAVE") else SCENES):
		if _scene(row[0]):
			await _play(row)
	get_tree().quit()


func _piece(m: DuelMatch, at: Vector3) -> Breakable:
	var best: Breakable = null
	for b: Breakable in Breakable.all:
		if b.is_in_group(&"party_furniture") and m.court.is_ancestor_of(b) and (best == null or b.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = b
	return best


func _sketch() -> void:
	var m := await _court()
	note.text = ""
	var b := _piece(m, Vector3(0, 0, 3.9))
	var me := Vector3(-2.5, 0, 2.5)
	var him := Vector3(2.5, 0, 2.3)
	_stand(m, 0, me, him)
	_stand(m, 1, him, me)
	await Kit.steps(self, 260)
	_shot(Vector3(0.6, 1.7, 7.3), Vector3(0.5, 1.05, 2.6), 56.0)
	var heave: Heave = m.court.get_node("PartyHeave")
	get_viewport().disable_3d = false
	await _snap("1_before")
	var mid := b.global_position + Vector3.UP * 0.9
	var tip := m.wizard(0).tip()
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": tip, "to": mid, "size": 2, "charge": 1.6, "cast": 650000})
	var shots := {"2_lifted": false, "3_flying": false, "4_burst": false}
	var broke := -1
	var cam: MagisterCam = m.cams[0]
	for i in 400:
		await Kit.steps(self, 1)
		var d := m.wizard(1).f.torso.global_position - cam.global_position
		cam.yaw = atan2(d.x, d.z)
		cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		var s: Heave.Thing = heave.held.get(b.get_instance_id()) if is_instance_valid(b) else null
		if s != null and s.phase == Heave.RISE and s.t > 0.42 and not shots["2_lifted"]:
			shots["2_lifted"] = true
			await _save("2_lifted")
		if s != null and s.phase == Heave.FLY and s.b.global_position.x > 1.0 and not shots["3_flying"]:
			shots["3_flying"] = true
			await _save("3_flying")
		if broke < 0 and (not is_instance_valid(b) or b.broken):
			broke = i
		if broke >= 0 and i - broke == 12:
			await _save("4_burst")
			break
	print("SKETCH ", heave.log)


## One throw from a bystander's place: the thrower draws a C with the hand, lets it go at the thing, and looks at his man.
func _play(row: Array) -> void:
	var m := await _court(row[1])
	note.text = ""
	var flat := func(a: Array) -> Vector3: return Vector3(a[0], 0, a[1])
	var heave: Heave = m.court.get_node("PartyHeave")
	var b := _piece(m, flat.call(row[2]))
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[0]
	var cam: MagisterCam = ci.cam
	_stand(m, 0, flat.call(row[3]), b.global_position)
	_stand(m, 1, flat.call(row[4]), flat.call(row[3]))
	if row.size() > 14:
		_piece(m, flat.call(row[14])).queue_free()
	if row[9] == "rides":
		f.teleport(b.global_position + Vector3.UP * (float(b.call(&"tall")) + 0.02))
	await Kit.steps(self, 250)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	var mid := func() -> Vector3: return b.global_position + Vector3.UP * float(b.call(&"tall")) * 0.8
	await _gaze(cam, mid, 20)
	await _draw_c(ci)
	var his: CasterInput = m.inputs[1]
	if row[9] == "grips":
		await _gaze(his.cam, func() -> Vector3: return m.wizard(0).f.torso.global_position, 4)
		await _draw_c(his)
	else:
		await Kit.steps(self, 8)
	var at := Vector3(row[5][0], row[5][1], row[5][2])
	var to := Vector3(row[6][0], row[6][1], row[6][2])
	_shot(at, to, row[7])
	print("FILM scene ", row[0], " piece ", b.model, " charged ", ci.charged(), " foe ", f.torso.global_position.snappedf(0.01), " ", f.state)
	_roll(true)
	await _gaze(cam, mid, 22)
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	if row[9] == "ward":
		DuelWard.of(m.wizard(1)).press(true)
	var n := heave.log.size()
	var broke := -1
	var near := false
	for k in 900:
		await Kit.steps(self, 1)
		if row[9] == "grips" and k < 200:
			var back := m.wizard(0).f.torso.global_position - his.cam.global_position
			if not m.court.knock.grips.is_empty():
				back = b.global_position - m.wizard(0).f.torso.global_position if is_instance_valid(b) else Vector3.LEFT   # (straight into his own table, which has just come down)
				back.y = -0.06 * back.length()
			his.cam.yaw = atan2(back.x, back.z)
			his.cam.pitch = atan2(back.y, Vector2(back.x, back.z).length())
			if k == 12:
				print("FILM he answers, charged ", his.charged())
				his.press(his.wand_hand())
				his.unpress(his.wand_hand())
		var eye := to
		var goal: Vector3 = f.torso.global_position if row[9] != "rides" else flat.call(row[4]) + Vector3(4.0, 1.0, 0.0)
		goal += Vector3.UP * float(row[11])
		if broke < 0:
			var d: Vector3 = goal - cam.global_position
			cam.yaw = lerp_angle(cam.yaw, atan2(d.x, d.z), 0.07)
			cam.pitch = lerpf(cam.pitch, atan2(d.y, Vector2(d.x, d.z).length()), 0.07)
			if is_instance_valid(b) and heave.held.has(b.get_instance_id()):
				eye = to.lerp(mid.call(), float(row[8]))
		else:
			eye = to.lerp(f.torso.global_position, 0.6)
			if row[9] == "grips":   # (the last picture is of the two of them)
				eye = (m.wizard(0).f.torso.global_position + f.torso.global_position) * 0.5
			if row.size() > 12 and k - broke > float(row[12]) * 120.0:
				eye = f.torso.global_position
				var off := Vector3.ZERO
				if row[9] == "grips":   # (over the thrown man at him who threw him)
					var fallen := m.wizard(0).f.torso.global_position
					off = (fallen - eye).slide(Vector3.UP).normalized().rotated(Vector3.UP, 0.25) * 2.4 + Vector3.UP * 0.9
					eye = fallen.lerp(eye, 0.3)
					off += fallen - eye
				elif not near:
					off = Vector3(row[13][0], row[13][1], row[13][2])
				if not near:
					near = true
					_shot(eye + off, eye, 50.0)
		cam_to = cam_to.lerp(eye, 0.05)
		if broke < 0 and heave.log.size() > n and heave.held.is_empty():
			broke = k
			print("FILM burst frame ", frame, " ", heave.log[n])
		if broke >= 0 and k - broke > float(row[10]) * 120.0:
			break
		if broke < 0 and k > 520:
			break
	_roll(false)
	print("FILM things ", heave.log.slice(n), " he ", m.wizard(0).f.state, " at ", m.wizard(0).f.torso.global_position.snappedf(0.1), " ", m.wizard(0).f.alive)
	print("FILM end ", f.state, " alive ", f.alive, " wounds ", m.court.knock.crash.log.map(func(w): return [w.part, snappedf(w.J, 0.1), w.took]))
	await Kit.close(self, m)
