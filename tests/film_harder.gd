extends "res://tests/film_furniture.gd"
## Film of the aimed throw that smashes (PartySmash, party.smash). Not a suite.
##   -- --probe film_harder film      ORDAN_FILM_ONLY=was,is,...   ORDAN_FILM_HARD=<JSON rows>
## The spell is drawn by hand and paid for, the part he is taken by is aimed at, the thrower looks where he is to go; contact,
## breaking, flight and getting up are the game's own. Seen by one who stands to the side.
## name, arena, seats, the thrower's place, the rival's, by what part, the eye, what it looks at first, field of view, where the
## thrower looks (a height over the floor included), seconds shown after the first crash, smash on
const ROWS := [
	["was", "courtyard", 2, [5.6, -4.0], [6.0, -1.9], "torso", [6.6, 1.35, 1.0], [7.6, 0.95, -1.9], 52.0, [7.75, 1.3, -1.95], 2.4, false],
	["is", "courtyard", 2, [5.6, -4.0], [6.0, -1.9], "torso", [6.6, 1.35, 1.0], [7.6, 0.95, -1.9], 52.0, [7.75, 1.3, -1.95], 2.4, true],
	["two", "courtyard", 2, [6.4, -6.0], [7.7, -4.3], "torso", [4.3, 1.5, -0.6], [7.7, 1.0, -1.6], 60.0, [7.75, 1.9, 1.6], 2.6, true],
	["wall", "courtyard", 2, [5.2, -4.4], [7.3, -4.8], "torso", [8.0, 1.4, -7.6], [9.2, 1.1, -4.9], 50.0, [9.95, 1.35, -4.9], 2.6, true],
	["market", "bell_market", 2, [4.6, 0.4], [6.3, 1.4], "shinR", [6.9, 1.5, 4.9], [7.6, 1.0, 1.6], 52.0, [8.3, 1.3, 1.6], 2.8, true],
	["casket", "graveyard", 2, [3.7, 0.9], [5.6, 1.4], "shinR", [5.7, 1.4, -2.0], [7.2, 1.1, 1.4], 54.0, [7.7, 1.3, 1.5], 2.8, true],
]


func _film() -> void:
	Tuning.entry("party.first_s").value = 80.0
	for row: Array in (JSON.parse_string(OS.get_environment("ORDAN_FILM_HARD")) if OS.has_environment("ORDAN_FILM_HARD") else ROWS):
		if not _scene(row[0]):
			continue
		(Tuning.value("party.smash") as Dictionary)["on"] = row[11]
		seed(7)
		var m := await _court(row[1], int(row[2]))
		note.text = ""
		await _smash(m, row)
		await Kit.close(self, m)
	get_tree().quit()


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a.size() == 3 else Vector3(a[0], 0, a[1])


func _smash(m: DuelMatch, row: Array) -> void:
	var ci: CasterInput = m.inputs[0]
	var f := m.wizard(1).f
	var part: VoxelPart = f.by_name[row[5]]
	var him := _v(row[4])
	var goal := _v(row[9])
	_stand(m, 0, _v(row[3]), him)
	_stand(m, 1, him, _v(row[3]))
	await Kit.steps(self, 80)
	var cam: MagisterCam = ci.cam
	await _gaze(cam, func(): return f.torso.global_position, 20)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await _draw_c(ci)
	await Kit.steps(self, 12)
	_shot(_v(row[6]), _v(row[7]), row[8])
	_roll(true)
	await _gaze(cam, func(): return Grip.aim(part), 20)
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	var knock: Knockback = m.court.knock
	for k in 120:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	print("FILM ", row[0], " grip frame ", frame, " by ", knock.grips[0].part.part_name if not knock.grips.is_empty() and knock.grips[0].has("part") else "NONE")
	await _gaze(cam, func(): return goal, 40)
	var hit := -1
	var flew := -1
	for k in 900:
		await Kit.steps(self, 1)
		if flew < 0 and knock.grips.is_empty():
			flew = k
			print("FILM ", row[0], " snap frame ", frame, " mps ", snappedf(Knockback.com_velocity(f).length(), 0.01))
		cam_to = cam_to.lerp(f.torso.global_position.lerp(_v(row[7]), 0.35) + Vector3.UP * 0.1, 0.05 if flew >= 0 else 0.02)
		var hits := knock.hits.filter(func(x): return x.get("f") == f)
		if hit < 0 and not hits.is_empty():
			hit = k
			print("FILM ", row[0], " crash frame ", frame)
		if hit >= 0 and k - hit > float(row[10]) * 120.0:
			break
	print("FILM ", row[0], " hits ", knock.hits.filter(func(x): return x.get("f") == f).map(func(x): return [x.what.model if is_instance_valid(x.what) and x.what is Breakable else str(x.what).left(16), snappedf(x.J, 0.1), snappedf(x.get("speed", 0.0), 0.01), x.get("broken", x.get("slam"))]),
		" state ", f.state, " alive ", f.alive, " at ", f.torso.global_position.snappedf(0.01))
	_roll(false)
