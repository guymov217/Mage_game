extends Node
## Every character is struck where it is drawn (user, #444: "the check you do for the giant, do it for every character in the game: that the hits on the enemies match the place and are logical").
## Rays from all round at each character standing still: where the drawing starts along each (the first fine cell still drawn, the look of his build or of its sculpt) against where the physics first
## reports a hit on him. Three ways to be wrong, each as a share of the rays, in cm at the character's own size (divided by its scale):
##   air:   the physics strikes where nothing is drawn within 6 cm of the point struck (a box standing out of the body: half the blows on a man's shins, a third of a boar's, were struck so);
##   sink:  the ray goes into the drawing more than 6 cm before it strikes anything (skin out of the colliders: a giant's paunch, a beast's mane, plates, plumes and fur are such, and stay);
##   miss:  it goes into the drawing and strikes nothing at all.
## The numbers before (these rays, with FineBody.fit_on off), air: a man 7 to 14% (a recruit's shins 49% and 51%, over 900 rays), a giant 0 to 1%, a creature 1 to 33% (boar 33, basilisk 31, bear 30, elephant 30, python 27);
## after: 3 to 7% (the shins 6% and 10%: the foot keeps its block, the forearms are left), 0 to 1%, 0 to 3% (the gorilla 9). Sink is as it was: a man 1 to 5%, a giant 2 to 4%, a creature 1 to 12% (the gorilla 21).
## Fitted (FineBody.fit_man, fit_beast, VoxelPart.fit_mask), see the README, "Every character struck where it is drawn".

const TOL := 0.06   # (m at a character's own size)

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _key(q: Vector3, h: float) -> Vector3i:
	return Vector3i(floori(q.x / h), floori(q.y / h), floori(q.z / h))

## [rays, hits, air, sink, miss, arrows tried, arrows in the air] of one character.
func _measure(c: Fighter, nrays: int, narrows: int) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = c.torso.get_world_3d().direct_space_state
	var parts: Array = []
	for p in c.parts:
		if p is VoxelPart and not (p as VoxelPart).severed and not (p as VoxelPart).missing:
			parts.append(p)
	var S: float = maxf(0.2, c.S)
	var h := 1.0
	for p: VoxelPart in parts:
		var fa: Dictionary = p.fine
		h = minf(h, float(fa.get("fsz", p.vf * p.part_scale * 0.5)) if fa.has("xf") else p.vf * p.part_scale)
	h = maxf(0.5 * h, 0.006)
	var grid := {}
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p: VoxelPart in parts:
		var fa: Dictionary = p.fine
		var pts: Array = []
		var fsz: float = p.vf * p.part_scale
		if fa.has("xf") and fa.has("par"):
			fsz = float(fa.get("fsz", p.vf * p.part_scale * 0.5))
			var par: PackedInt32Array = fa.par
			var xfs: Array = fa.xf
			var gone: Dictionary = fa.get("gone", {})
			for s in par.size():
				var j := par[s]
				if j >= 0 and p.alive[j] == 1 and not gone.has(s):
					pts.append(p.global_transform * (xfs[s] as Transform3D).origin)
		else:
			var lps := p.local_positions()
			for j in lps.size():
				if p.alive[j] == 1:
					pts.append(p.global_transform * lps[j])
		var half := fsz * 0.5
		for w: Vector3 in pts:
			lo = lo.min(w)
			hi = hi.max(w)
			var k0 := _key(w - Vector3.ONE * half, h)
			var k1 := _key(w + Vector3.ONE * half, h)
			for kx in range(k0.x, k1.x + 1):
				for ky in range(k0.y, k1.y + 1):
					for kz in range(k0.z, k1.z + 1):
						grid[Vector3i(kx, ky, kz)] = 1
	var radius := (hi - lo).length() * 0.5 + 0.3
	var exclude: Array[RID] = []
	for side in ["R", "L"]:
		var w = c.weapons.get(side)
		if w != null and is_instance_valid(w):
			exclude.append((w as Node).get_rid())
	# surface voxels (a face open to the air) as the places the rays are aimed at
	var targets: Array = []
	for p: VoxelPart in parts:
		var lps := p.local_positions()
		for j in p.fx.size():
			if p.alive[j] == 0:
				continue
			var open := Vector3.ZERO
			var n_open := 0
			for dd in VoxelPart.AO_FACES:
				var q: Vector3i = Vector3i(p.fx[j], p.fy[j], p.fz[j]) + (dd[0] as Vector3i)
				if p._cell(q.x, q.y, q.z) < 0:
					open += Vector3(dd[0] as Vector3i)
					n_open += 1
			if n_open > 0 and targets.size() < 60000:
				targets.append([p.global_transform * lps[j], (p.global_transform.basis * open).normalized()])
	var out := {"rays": 0, "hits": 0, "air": 0, "sink": 0, "miss": 0, "arrows": 0, "arrows_air": 0}
	if targets.is_empty():
		return out
	var near_of := func(hp: Vector3) -> float:
		var hk := _key(hp, h)
		var kmax := int(ceil(0.25 / h))
		for rr in range(0, kmax + 1):
			var best := INF
			for kx in range(-rr, rr + 1):
				for ky in range(-rr, rr + 1):
					for kz in range(-rr, rr + 1):
						if maxi(maxi(absi(kx), absi(ky)), absi(kz)) != rr:
							continue
						var kk := hk + Vector3i(kx, ky, kz)
						if grid.has(kk):
							best = minf(best, ((Vector3(kk) + Vector3(0.5, 0.5, 0.5)) * h).distance_to(hp))
			if best < INF:
				return best
		return 0.25
	for r in nrays + narrows:
		var tg: Array = targets[randi() % targets.size()]
		var tp: Vector3 = tg[0]
		var nrm: Vector3 = tg[1]
		var d := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		if nrm.length() > 0.1 and d.dot(nrm) < 0.3:
			d = (d + nrm * (0.9 - d.dot(nrm))).normalized()
		if d.y < -0.35:
			d.y = -0.35
			d = d.normalized()
		var from: Vector3 = tp + d * radius
		var to: Vector3 = tp - d * radius
		var len := (to - from).length()
		var dir := (to - from) / len
		if r >= nrays:
			# an arrow, a dart: a point that goes along the line and is stopped where a part of a man, as the items ask it (Social.box_reaches), is
			if c is Beast:
				continue
			var q := from
			var stop := false
			var x := 0.0
			while x < len:
				q = from + dir * x
				if q.distance_squared_to(c.torso.global_position) < pow(3.2 * S, 2.0):
					for p: VoxelPart in parts:
						if Social.box_reaches(p, q, 0.16):
							stop = true
							break
				if stop:
					break
				x += 0.03
			if stop:
				out.arrows += 1
				if float(near_of.call(q)) / S > TOL:
					out.arrows_air += 1
			continue
		var d_draw := -1.0
		var step := h * 0.9
		for k in int(len / step):
			if grid.has(_key(from + dir * (k * step), h)):
				d_draw = k * step
				break
		var prm := PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_BODY)
		prm.exclude = exclude
		var hit := space.intersect_ray(prm)
		var struck := not hit.is_empty() and hit.collider is VoxelPart and (hit.collider as VoxelPart).fighter == c
		if d_draw < 0.0 and not struck:
			continue
		out.rays += 1
		if not struck:
			out.miss += 1
			continue
		out.hits += 1
		var hp: Vector3 = hit.position
		if d_draw >= 0.0 and (hp.distance_to(from) - d_draw) / S > TOL:
			out.sink += 1
		if float(near_of.call(hp)) / S > TOL:
			out.air += 1
	return out

func _character(m: Match, who: String):
	var e = null
	if who.begins_with("beast:"):
		e = m.spawn_beast({"beast": who.substr(6), "team": 2, "pos": Vector3(0, 0.1, 6), "yaw": PI})
	else:
		var spec = m.enemy_spec({"e": who, "boss": Physique.GIANTS.has(who) or who == "giant"}, 0, 1)
		spec.pos = Vector3(0, 0.1, 6)
		spec.yaw = PI
		e = m.spawn_fighter(spec)
	e.erase("bot")
	e.drive = func(_e): return {}
	return e

func _audit(who: String, nrays: int, narrows: int) -> Dictionary:
	seed(5)
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "training", "training": {"enemy": "none", "respawn": false}, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	m.me.f.teleport(Vector3(0, 0.1, -40.0))
	m.me.drive = func(_e): return {}
	var e = _character(m, who)
	await _steps(150)
	var out := _measure(e.f, nrays, narrows)
	m.queue_free()
	await get_tree().process_frame
	return out

func _share(a: int, b: int) -> float:
	return 100.0 * float(a) / maxf(1.0, float(b))

## `loose`: a character that is allowed more than its class, {who: [air_max, sink_max]}, each with its reason where it is given.
func _class(whos: Array, label: String, air_max: float, sink_max: float, miss_max: float, arrow_max := 100.0, loose := {}) -> void:
	var worst_air := 0.0
	var worst_sink := 0.0
	var line := []
	for who in whos:
		var r: Dictionary = await _audit(String(who), 400, 80)
		var air := _share(r.air, r.hits)
		var sink := _share(r.sink, r.hits)
		var miss := _share(r.miss, r.rays)
		var arrows := _share(r.arrows_air, r.arrows)
		var air_cap := float((loose[who] as Array)[0]) if loose.has(who) else air_max
		var sink_cap := float((loose[who] as Array)[1]) if loose.has(who) else sink_max
		line.append("%s %d/%d/%d%s" % [String(who).replace("beast:", ""), roundi(air), roundi(sink), roundi(miss), (" arrows %d of %d in the air" % [r.arrows_air, r.arrows]) if r.arrows > 0 else ""])
		worst_air = maxf(worst_air, air)
		worst_sink = maxf(worst_sink, sink)
		t.check(r.rays >= 100, "%s: the rays met the drawn body (%d)" % [who, r.rays])
		t.check(air <= air_cap, "%s: no more than %.0f%% of the blows are struck where nothing is drawn within 6 cm (%.1f%% of %d)" % [who, air_cap, air, r.hits])
		t.check(sink <= sink_cap, "%s: no more than %.0f%% of the rays go more than 6 cm into the drawing before they strike (%.1f%%)" % [who, sink_cap, sink])
		t.check(miss <= miss_max, "%s: no more than %.0f%% of the rays that meet the drawing strike nothing (%.1f%%)" % [who, miss_max, miss])
		if r.arrows >= 30:
			t.check(arrows <= arrow_max, "%s: no more than %.0f%% of the arrows are stopped in the air (%.1f%% of %d)" % [who, arrow_max, arrows, r.arrows])
	print("   %s (air/sink/miss %%): %s" % [label, ", ".join(PackedStringArray(line))])

func test_every_man_is_struck_where_he_is_drawn() -> void:
	var men := []
	for k in Data.campaign.get("enemies", {}):
		if not Physique.GIANTS.has(String(k)) and String(k) != "giant":
			men.append(k)
	await _class(men, "men", 8.0, 12.0, 4.0, 12.0)

func test_every_giant_is_struck_where_he_is_drawn() -> void:
	await _class(["cyclops", "giant", "minotaur", "troll", "titan", "talos"], "giants", 4.0, 12.0, 4.0, 12.0)

func test_every_creature_is_struck_where_it_is_drawn() -> void:
	var beasts := []
	for k in Data.beasts:
		beasts.append("beast:" + String(k))
	# The gorilla is drawn bigger than it is made: its rump (three layers of its trunk's, 40 cm) and part of its belly are skin with no flesh under it, as its sculpt (tools/beast_sculpts.py) is
	# bigger than the voxel ape (tools/gen_gorilla.py) the hull is made of: 60% of the trunk's skin (3,370 fine cells of 5,600) lies more than 6 cm from any flesh voxel (the next trunks, a hyena's,
	# a goat's and a wolf's, 22 to 27%). A blow at it goes in through the rump and strikes the body's end face inside the drawing (a fifth of the rays "sink", a tenth "air"): its hull stands as the
	# flesh does, and the sculpt or the flesh is the owner's to say (see the README, "Every character struck where it is drawn").
	await _class(beasts, "creatures", 8.0, 18.0, 4.0, 100.0, {"beast:gorilla": [12.0, 26.0]})
