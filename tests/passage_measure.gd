extends "res://tests/pair_duel_kit.gd"
## What a falling pair costs a man, counted over many seeds (main.gd -- --probe passage_measure; not a suite, it judges nothing).
##   PAIRS=gravity+space,gravity+earth   CASES=stand,walk,side   SEEDS=8   FROM=0   FORM=bolt
##   GAIT=1     and how he walks on what he has left (GAIT=2: every step of it)
##   WARD=0.9   he raises his Ward that many seconds after the cast and holds it
## One line of JSON a duel: how often he passed, the speeds, the voxels, the cloth, the blows, the bones and the blood ten seconds on.
var m: DuelMatch


func _ready() -> void:
	t = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func check(ok: bool, what := "") -> bool:
	if not ok:
		print("MEASURE note ", what)
	return ok


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _run() -> void:
	for id: String in _env("PAIRS", "gravity+space").split(","):
		for case_: String in _env("CASES", "stand,walk,side").split(","):
			for s in int(_env("SEEDS", "8")):
				await _one(id, case_, 11 + 17 * (s + int(_env("FROM", "0"))))
	print("MEASURE done")
	get_tree().quit()


func _cloth(f: Fighter) -> int:
	var n := 0
	for surf: ClothSurface in ClothLayer.surfaces_of(f):
		n += surf.gone_count()
	return n


func _one(id: String, case_: String, s: int) -> void:
	m = await duel({"seed": s, "round_s": 200.0, "final_test_at_s": 190.0})
	await lane(m, float(_env("LANE", "5.4")))
	var f := m.wizard(1).f
	var v0 := _voxels(f)
	var c0 := _cloth(f)
	var symbols := Array(id.split("+")).map(func(x): return Grammar.school(x).symbol)
	var form := _env("FORM", "bolt")
	var row := {"pair": id, "case": case_, "seed": s}
	var blows := []
	var speeds := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _r: Dictionary) -> void:
		if who == f:
			blows.append("%s %.1f" % [p.part_name, h.momentum()]))
	pairs_of(m).said.connect(func(c: Node, what: String) -> void:
		if what == "exit_speed":
			speeds.append(snappedf(c.told.exit_speed, 0.1)))
	m.casters[0].pool.mana = Tuning.f("mana.max")
	aim_at(m, f.torso.global_position)
	await draw_until(m.court, m.casters[0], symbols, form, func(first: int) -> Stroke: return pair_stroke(m, symbols, form, 0.23, first))
	m.inputs[1].move_axis = {"walk": Vector2(0, 1), "side": Vector2(1, 0), "away": Vector2(-1, 0)}.get(case_, Vector2.ZERO)
	for i in 40:
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		await Kit.steps(self, 1)
	row.walks = snappedf(f.torso.linear_velocity.slide(UP).length(), 0.01)
	var lead := f.torso.linear_velocity.slide(UP) * float(_env("LEAD", "0.55"))
	aim_at(m, (f.torso.global_position + lead) if form == "bolt" and id != "gravity+space" else (f.torso.global_position.slide(UP) + lead))
	await tap(m.court, m.court.caster.wand_hand())
	await Kit.steps(self, 1)
	var u := pairs_of(m)
	if not is_instance_valid(u.last):
		row.failed = "no cast"
		print("MEASURE ", JSON.stringify(row))
		await Kit.close(self, m)
		return
	var c: Node = u.last
	var told: Dictionary = c.told
	row.budget = snappedf(c.budget, 0.1)
	var fell := -1.0
	var up := -1.0
	var at_1s := 0
	var back := 0                    # how often he sank down again before he stood
	var was := ""
	var dumped := false
	var shield := int(float(_env("WARD", "-1")) * HZ)
	var pane := DuelWard.of_fighter(f)
	var way := []                    # his height from the landing on, told when he leaves the floor again on his way up
	var held := []                   # the seconds at which his Ward went up or down, and whether it was up at the landing
	var is_up := false
	for i in 12 * HZ:
		if i == shield:
			m.inputs[1].press(1 - m.inputs[1].wand_hand())
		if pane != null and pane.up != is_up:
			is_up = pane.up
			held.append("%s %.2f" % ["up" if is_up else "off", i / 120.0])
		if told.has("landed") and not row.has("ward_then"):
			row.ward_then = is_up
			row.landed_at = snappedf(i / 120.0, 0.01)
		if i == int(0.9 * HZ):
			m.inputs[1].move_axis = Vector2.ZERO
		if fell < 0.0 and f.state in ["down", "dead"]:
			fell = i / 120.0
			row.part_low = _lowest(f)
		if fell >= 0.0 and up < 0.0 and f.state == "stand":
			up = i / 120.0
		if told.has("landed") and i % 6 == 0 and (up < 0.0 or i / 120.0 - up < 1.5):
			way.append("%.2f %s y %.2f vy %.1f up %.2f feet %.2f %.2f ground %s" % [i / 120.0, f.state, f.torso.global_position.y, f.torso.linear_velocity.y, f.torso.global_basis.y.y,
				f.by_name.shinL.global_position.y, f.by_name.shinR.global_position.y, f.on_ground])
		if f.state == "rising":
			row.rise_s = snappedf(row.get("rise_s", 0.0) + 1.0 / HZ, 0.001)
		if up >= 0.0 and f.state == "stand" and f.torso.global_position.y - f.ground_level < 0.62:
			row.low_s = snappedf(row.get("low_s", 0.0) + 1.0 / HZ, 0.001)      # (on his feet, he says, and hangs there half down)
		if up >= 0.0 and i / 120.0 - up < 1.5:
			row.top = maxf(row.get("top", 0.0), snappedf(f.torso.global_position.y - f.ground_level, 0.01))
			row.top_v = maxf(row.get("top_v", -9.0), snappedf(f.torso.linear_velocity.y, 0.01))
		if fell >= 0.0 and up < 0.0 and was == "rising" and f.state == "down":
			back += 1
		was = f.state
		if _env("TRACE", "") != "" and f.state == "rising" and f.rise_stall > 0.3 and not dumped:
			dumped = true
			_dump(f)
		if i == int(3.5 * HZ):
			at_1s = v0 - _voxels(f)
		if _env("GAIT", "") != "" and up >= 0.0 and i / 120.0 > up + 1.0:
			break                    # (and then he walks)
		if not f.alive or not is_instance_valid(m) or m.phase != "fight":
			break
		await Kit.steps(self, 1)
	# How he goes with that leg: four seconds forward, as fast as he can (said step by step when he hardly gets anywhere).
	if f.alive and f.state == "stand" and _env("GAIT", "") != "":
		var from := f.torso.global_position
		var said := []
		var deep := []
		var was_over := false
		m.inputs[1].move_axis = Vector2(0, 1)
		for i in 4 * HZ:
			if i == HZ / 2:
				from = f.torso.global_position
			if f.state == "stand" and f.torso.global_position.y - f.ground_level < 0.62:
				row.low_s = snappedf(row.get("low_s", 0.0) + 1.0 / HZ, 0.001)
			var over := (PD.quat_of(f.torso) * Vector3.RIGHT).y * (1.0 if f.lame == "R" else -1.0)
			if over > 0.1 and not was_over:
				deep.append(0.0)
			was_over = over > 0.1
			if was_over:
				deep[-1] = maxf(deep[-1], snappedf(over, 0.01))
			if i % 10 == 0:
				said.append("GAIT %.2f %s/%s v %.2f ph %.2f dip %.2f over %.2f y %.2f feet %.2f %.2f up %.2f ground %s at %s" % [i / 120.0, f.state, f.lame, Vector2(f.v_smooth.x, f.v_smooth.z).length(), f.gait_phase, load("res://scripts/fighter/broken_leg.gd").dip(f), over,
					f.torso.global_position.y - f.ground_level, f.by_name.shinL.global_position.y, f.by_name.shinR.global_position.y, f.torso.global_basis.y.y, f.on_ground, (f.torso.global_position - from).snappedf(0.01)])
			await Kit.steps(self, 1)
		m.inputs[1].move_axis = Vector2.ZERO
		row.mps = snappedf((f.torso.global_position - from).slide(UP).length() / 3.5, 0.01)
		row.deep = deep
		row.after = f.state
		if row.mps < 0.3 or row.mps > 0.74 or deep.size() < 3 or _env("GAIT", "") == "2":
			print("\n".join(said))
	if shield >= 0:
		m.inputs[1].unpress(1 - m.inputs[1].wand_hand())
		row.ward = held
	row.passes = told.get("passes", 0)
	row.speeds = speeds
	row.landed = snappedf(float(told.get("landed", 0.0)), 0.1)
	row.blows = blows
	row.J = snappedf(blows.reduce(func(a, b): return a + float(String(b).split(" ")[1]), 0.0), 0.1)
	row.voxels = v0 - _voxels(f)
	row.voxels_soon = at_1s
	row.cloth = _cloth(f) - c0
	row.left = f.parts.filter(func(p): return String(p.part_name).begins_with("shin") or String(p.part_name).begins_with("thigh")).map(func(p): return "%s %d/%d" % [p.part_name, p.alive.count(1), p.alive.size()])
	if row.get("top", 0.0) > 1.1:
		print("WAY ", "\nWAY ".join(way))
	row.fell = snappedf(fell, 0.01)
	row.up = snappedf(up, 0.01)
	row.back = back
	row.blood = snappedf(f.blood, 0.1)
	row.alive = f.alive
	row.leg = told.get("leg_broken", ""); row.held = told.get("leg_held", ""); row.lf = [snappedf(f.leg_func("L"), 0.01), snappedf(f.leg_func("R"), 0.01)]; row.stands = f.can_stand()
	row.broken = f.parts.filter(func(p): return is_instance_valid(p) and p.fracture > 0).map(func(p): return "%s:%d" % [p.part_name, p.fracture])
	row.off = f.parts.filter(func(p): return is_instance_valid(p) and p.severed).map(func(p): return String(p.part_name))
	row.notes = told.keys()
	print("MEASURE ", JSON.stringify(row))
	await Kit.close(self, m)


func _lowest(f: Fighter) -> String:
	var low: VoxelPart = f.torso
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and p.global_position.y < low.global_position.y:
			low = p
	return String(low.part_name)


## What holds a man who has finished rising and is not up.
func _dump(f: Fighter) -> void:
	print("STALL tilt ", snappedf(f.torso.global_basis.y.angle_to(UP), 0.01), " y ", snappedf(f.torso.global_position.y, 0.01), " legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01))
	for p: VoxelPart in f.parts:
		if p.severed:
			continue
		var on := []
		var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
		for i in st.get_contact_count():
			var o := st.get_contact_collider_object(i)
			var n: String = String(o.part_name) if o is VoxelPart else String(o.name) if o is Node else "?"
			if n not in on:
				on.append(n)
		print("STALL   ", p.part_name, " at ", (p.global_position - f.torso.global_position).snappedf(0.01), " y ", p.global_basis.y.snappedf(0.01), " on ", on)
