extends Node
## Not a suite: lifts and throws of the social rooms' furniture over the maps and sizes, each a real solid Bolt, a real aim of the
## thrower's camera and the game's own flight; the rival walks by ordinary packets.
##   -- --probe measure_heave      HEAVE_ROOMS=courtyard:2,lake:4,...  HEAVE_PHYS=1: who stands on it, leans on it, beside it
## One line a throw, "HEAVE {...}", and a sum at the end.
const Kit := preload("res://tests/duel_c_kit.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Heave := preload("res://scripts/duel/party_heave.gd")
const ROOMS := "courtyard:2,library:2,library:4,lake:2,lake:4,alchemy_lab:2,alchemy_lab:3,greenhouse:2,greenhouse:3,graveyard:2,graveyard:4,bell_market:2,bell_market:4,courtyard:2,library:2,lake:3,greenhouse:4,graveyard:3,bell_market:3,lake:8"
const DRAWN := [[1, 1.0], [2, 1.0], [1, 1.6], [2, 1.6], [2, 2.5]]
const HOW := ["still", "walks", "hides", "turns"]
var rows := []
var step_us := 0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	_run.call_deferred()


func _open(arena: String, n: int, sd := 7) -> DuelMatch:
	Tuning.entry("party.first_s").value = 80.0
	var o := {"mode": "net", "party": true, "dedicated": true, "probe": true, "arena": arena, "players": n, "seed": sd, "round_s": 120.0, "final_test_at_s": 119.0}
	if n == 8:
		o.open_arena = true
	var m := Kit.start(self, o)
	await Kit.wait_phase(self, m, "bow", 600)
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	await Kit.wait_phase(self, m, "fight", 60)
	await Kit.steps(self, 260)
	return m


func _run() -> void:
	rng.seed = 11
	if OS.get_environment("HEAVE_PHYS") == "1":
		await _phys()
	var turn := 0
	var rooms := OS.get_environment("HEAVE_ROOMS") if OS.has_environment("HEAVE_ROOMS") else ROOMS
	for spec: String in rooms.split(",", false):
		var arena := spec.get_slice(":", 0)
		var m := await _open(arena, int(spec.get_slice(":", 1)), 7 + turn)
		for b: Variant in Breakable.all.filter(func(x: Breakable) -> bool: return m.court.is_ancestor_of(x) and x.is_in_group(&"party_furniture")):   # (one may fall to another)
			if is_instance_valid(b) and not b.broken:
				await _one(m, b, arena, turn)
				turn += 1
		await Kit.close(self, m)
	_sum()
	get_tree().quit()


## A place `far` from `from` from which `to` is seen, `gap` from every other place given.
func _place(m: DuelMatch, from: Vector3, to: Vector3, far: Array, others: Array) -> Vector3:
	var space := m.court.get_world_3d().direct_space_state
	var w := m.court.ward
	for k in 90:
		var a := rng.randf() * TAU
		var at := from + Vector3(cos(a), 0, sin(a)) * rng.randf_range(far[0], far[1])
		at.y = 0.0
		if at.x < w.x0 + 1.0 or at.x > w.x1 - 1.0 or at.z < w.z0 + 1.0 or at.z > w.z1 - 1.0 or others.any(func(o: Vector3) -> bool: return o.distance_to(at) < 2.4):
			continue
		var ball := PhysicsShapeQueryParameters3D.new()
		ball.shape = CapsuleShape3D.new()
		(ball.shape as CapsuleShape3D).radius = 0.45
		(ball.shape as CapsuleShape3D).height = 1.6
		ball.transform.origin = at + Vector3.UP * 0.95
		ball.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY
		if not space.intersect_shape(ball, 1).is_empty():
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.3, VoxelPart.LAYER_WORLD)).is_empty():
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.35, to, VoxelPart.LAYER_WORLD))
		if hit.is_empty() or (hit.position as Vector3).distance_to(to) < 0.9:
			return at
	return Vector3.INF


func _one(m: DuelMatch, b: Breakable, arena: String, turn: int) -> void:
	var heave: Heave = m.court.get_node("PartyHeave")
	var a := m.wizard(0).f
	var f := m.wizard(1).f
	if not a.alive or not f.alive or m.decided:
		return
	for i in 480:
		if f.state == "stand" and a.state == "stand" and not Knockback.guarded(f) and heave.held.is_empty():
			break
		await Kit.steps(self, 1)
	var mid := b.global_position + Vector3.UP * float(b.call(&"tall")) * 0.8
	var others := []
	for w: Wizard in m.court.wizards.slice(2):
		others.append(w.f.torso.global_position * Vector3(1, 0, 1))
	var me := _place(m, b.global_position, mid, [2.6, 6.0], others)
	var him := _place(m, b.global_position, mid + Vector3.UP * 0.5, [3.0, 7.0], others + [me])
	var how: String = HOW[turn % HOW.size()]
	var row := {"arena": arena, "n": m.court.wizards.size(), "model": b.model, "how": how}
	if not me.is_finite() or not him.is_finite():
		row.met = "no place"
		rows.append(row)
		print("HEAVE ", JSON.stringify(row))
		return
	a.teleport(me)
	f.teleport(him)
	a.untouchable = false
	await Kit.steps(self, 36)
	var d: Array = DRAWN[turn % DRAWN.size()]
	var tip := m.wizard(0).tip()
	tip += (mid - tip).normalized() * 0.3
	var n0 := heave.log.size()
	var piece := SpellPhysics.bolt({"school": "telekinesis", "caster": a, "from": tip, "to": mid, "size": d[0], "charge": d[1], "cast": 700000 + turn})
	row.p0 = snappedf(piece.p0, 0.1)
	var mine := Commands.new()
	var his := Commands.new()
	var ear0 := Commands.new()
	var ear1 := Commands.new()
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var worst := 0
	var steps := []
	var wounds := m.court.knock.crash.log.size()
	var last := Time.get_ticks_usec()
	var done := -1
	var stood := -1
	var down := -1
	for i in 900:
		await Kit.steps(self, 1)
		var now := Time.get_ticks_usec()
		steps.append(now - last)
		if i > 0:
			worst = maxi(worst, now - last)
		last = now
		if i % 4 == 0:
			var eye: MagisterCam = m.cams[0]
			var to := f.torso.global_position - eye.global_position
			mine.aim(atan2(to.x, to.z), atan2(to.y, Vector2(to.x, to.z).length()))
			ear0.apply(m, mine.sample(m.round_i), 0)
			if f.state == "stand" and how != "still":
				var look := b.global_position if is_instance_valid(b) else me
				var o := look - f.torso.global_position
				his.aim(atan2(o.x, o.z), 0.0)
				if how == "turns" and i % 60 == 0:
					side = -side
				var lifted := heave.log.size() > n0
				his.move(Vector2(side, 0) if how in ["walks", "turns"] else (Vector2(side, 0) if lifted else Vector2.ZERO))
				ear1.apply(m, his.sample(m.round_i), 1)
		if done < 0 and heave.log.size() > n0 and heave.held.is_empty():
			done = i
		if f.state != "stand" and down < 0:
			down = i
		if down >= 0 and stood < 0 and f.state == "stand":
			stood = i
		if done < 0 and heave.log.size() == n0 and i > 90:
			break
		if done >= 0 and i - done > 60 and (down < 0 or stood >= 0):
			break
	his.move(Vector2.ZERO)
	his.aim(0.0, 0.0)
	ear1.apply(m, his.sample(m.round_i), 1)
	if heave.log.size() > n0:
		var e: Dictionary = heave.log[n0]
		for k: String in e:
			if k in ["mps", "hold", "met", "s", "part", "answer", "in_mps", "refused", "kg", "felled", "man", "why"]:
				row[k] = snappedf(e[k], 0.01) if e[k] is float else e[k]
		if e.has("launch") and e.has("at"):
			row.flew = snappedf((e.launch as Vector3).distance_to(e.at), 0.1)
			row.missed_by = snappedf((e.at as Vector3).distance_to(f.torso.global_position), 0.1)
	else:
		row.met = "bolt missed"
	row.worst_ms = snappedf(worst / 1000.0, 0.1)
	steps.sort()
	row.mid_ms = snappedf(steps[steps.size() >> 1] / 1000.0, 0.1)
	row.down_s = snappedf((stood - down) / 120.0, 0.01) if stood >= 0 else -1.0
	row.alive = f.alive
	row.wounds = m.court.knock.crash.log.slice(wounds).map(func(w: Dictionary) -> Array: return [w.part, snappedf(w.J, 0.1), snappedf(w.dmg, 0.01), w.took, w.severed])
	rows.append(row)
	print("HEAVE ", JSON.stringify(row))


func _sum() -> void:
	var n := rows.filter(func(r): return r.get("hold", 0.0) > 0.0)
	var hit := n.filter(func(r): return r.get("met") == "man" and r.get("man") == 1)
	var t := n.map(func(r): return r.s)
	t.sort()
	print("SUM tries ", rows.size(), " lifted ", n.size(), " hit him ", hit.size(), " other man ", n.filter(func(r): return r.get("met") == "man" and r.get("man") != 1).size(),
		" refused ", rows.filter(func(r): return r.has("refused")).size(), " dead ", rows.filter(func(r): return r.get("alive") == false).size())
	if not t.is_empty():
		print("SUM grip to burst s: least ", t[0], " middle ", t[t.size() >> 1], " most ", t[-1])
	for how: String in HOW:
		var of := n.filter(func(r): return r.how == how)
		print("SUM ", how, " ", of.filter(func(r): return r.get("met") == "man").size(), " of ", of.size())
	print("SUM worst step ms ", rows.map(func(r): return r.get("worst_ms", 0.0)).max())


## What happens to him who stands on it, leans on it or stands beside it while it goes up.
func _phys() -> void:
	for how: String in ["on", "leans", "beside"]:
		var m := await _open("courtyard", 2)
		var b: Breakable = null
		for x: Breakable in Breakable.all:
			if m.court.is_ancestor_of(x) and x.model == "party_tea" and x.global_position.z > 3.0:
				b = x
		var f := m.wizard(1).f
		var at := b.global_position
		m.wizard(0).f.teleport(at + Vector3(-3.5, 0, 0.3))
		f.teleport(at + {"on": Vector3(0, 0.95, 0), "leans": Vector3(0, 0, -0.62), "beside": Vector3(0, 0, -0.9)}[how])
		await Kit.steps(self, 60)
		print("PHYS ", how, " before ", f.torso.global_position, " ", f.state, " ground ", f.ground_level)
		m.cams[0].yaw = PI / 2
		var mid := at + Vector3.UP * 0.86
		var tip := mid + Vector3(-1.6, 0.0, 0.1)
		SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": tip, "to": mid, "size": 2, "charge": 2.5, "cast": 650000})
		for i in 260:
			await Kit.steps(self, 1)
			if i % 20 == 0:
				var heave: Heave = m.court.get_node("PartyHeave")
				print("PHYS ", how, " ", i, " man ", f.torso.global_position.snappedf(0.01), " v ", Knockback.com_velocity(f).snappedf(0.01), " ", f.state, " ground ", snappedf(f.ground_level, 0.01), " thing ", b.global_position.snappedf(0.01) if is_instance_valid(b) else "gone", " riders ", heave.held.values().map(func(s): return s.riders.size()), " log ", heave.log.slice(-1).map(func(e): return [e.get("met"), e.get("refused"), e.get("mps")]))
		await Kit.close(self, m)
