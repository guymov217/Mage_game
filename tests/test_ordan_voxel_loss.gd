extends Node
## EVERY HIT TAKES VOXELS FROM THE BODY AT THE POINT OF IMPACT (Guy's order, CLAUDE.md; scripts/fighter/hit_chips.gd). On the
## wizard body, through the real hit path (SpellHits.apply -> Fighter.apply_hit -> HitChips.take): every school and every hit kind
## at the smallest damaging energy the grammar makes takes voxels, right where it struck; more damage takes more; each element
## its own way; every chip falls as a piece (capped, put to sleep), burn and frostbite crumbs too; a blocked or harmless touch
## takes nothing; what opens is flesh and bone (never hollow); Wrecksmith's own blows are untouched; the clothes hook; the
## falling column and a trap; the same hit twice is the same. (Hits are HitEvents built by hand, as the P3-1 suites do: the
## spells that make them come in task P3-2, and those tests cast by drawing.)

var t
var stage: Node3D

const SETTLE := 45
const KIND_SITE := [["stab", "forearmR", 0.0], ["cut", "forearmL", 0.0], ["blunt", "thighR", 0.0], ["push", "torso", 0.15], ["burn", "shinR", 0.0]]
const NEAR_TOL := 0.02     # (test only) the nearest voxel taken lies within chip.near_m + this of the impact
const LINE_TOL := 0.08     # (test only) the centre of what was taken lies within this of the blow's line


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _setup() -> void:
	stage = Node3D.new()
	add_child(stage)
	Wizard.stage(stage, true)
	Matter.attach(stage)
	var fl := StaticBody3D.new()
	fl.collision_layer = VoxelPart.LAYER_WORLD
	fl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40, 1, 40)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	fl.add_child(cs)
	stage.add_child(fl)


func _done() -> void:
	if stage != null and is_instance_valid(stage):
		stage.queue_free()
	stage = null
	HitChips.cloth = Callable()
	Physique.forced = ""


func _spawn(at := Vector3.ZERO) -> Wizard:
	var w := Wizard.spawn(stage, at, at + Vector3(0, 0, 3), Color(0.3, 0.35, 0.6), 1, "fire", "Target", "adept")
	Matter.current.add_fighter(w.f)
	await _steps(SETTLE)
	return w


func _drop(w: Wizard) -> void:
	if Combat.current != null and is_instance_valid(Combat.current):
		Combat.current.fighters.erase(w.f)
	if Matter.current != null:
		Matter.current.fighters.erase(w.f)
	w.queue_free()
	await get_tree().physics_frame


func _part(f: Fighter, pname: String) -> VoxelPart:
	for p: VoxelPart in f.parts:
		if String(p.part_name) == pname:
			return p
	return null


## [skin point, way in] of a missile from the front at `p` (`along`: -1..1 down its long axis).
func _aim(f: Fighter, p: VoxelPart, along: float) -> Array:
	var aim: Vector3 = p.global_transform * Vector3(0, along * p.half_ext.y, 0)
	var fwd := f.torso.global_transform.basis.z
	fwd.y = 0.0
	var dir := -fwd.normalized()
	var inv := p.global_transform.affine_inverse()
	var la: Vector3 = inv * aim
	var ld: Vector3 = (p.global_transform.basis.orthonormalized().inverse() * dir).normalized()
	var vfs := p.vf * p.part_scale
	var lps := p.local_positions()
	var best := INF
	for i in lps.size():
		if p.alive[i] == 0:
			continue
		var d := lps[i] - la
		var tt := d.dot(ld)
		if (d - ld * tt).length() < vfs * 0.75 and tt < best:
			best = tt
	return [p.global_transform * (la + ld * (best - vfs * 0.5)), dir]


## The grammar's smallest bolt of `school` (small, slow, no charge), [J, speed]; medium and great as in the audit probe.
func _energy(school: String, which: int) -> Array:
	var kg := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(Grammar.element(school).mass))
	var sm: Array = Tuning.arr("spell.size_mass")
	var sp: Array = Tuning.arr("spell.bolt_speed_mps")
	var ch := Tuning.f("casting.charge_power_max") if which == 2 else 1.0
	return [kg * float(sm[which]) * float(sp[which]) * ch, float(sp[which])]


func _ev(school: String, kind: String, at: Vector3, dir: Vector3, J: float, speed: float) -> HitEvent:
	var ev := HitEvent.new()
	ev.kind = kind
	ev.school = school
	ev.point = at
	ev.normal = -dir
	ev.velocity = dir * speed
	ev.mass_kg = J / maxf(speed, 0.001)
	if school != "":
		var el: Dictionary = Grammar.element(school)
		ev.heat = float(el.heat)
		ev.wet = float(el.wet)
		ev.charge_e = float(el.charge)
	return ev


## What a hit took: {n, chips, pieces, vanished, near, lateral, idx (chip indices on p), vox (chip voxel dicts), shapes}.
func _took(res: Dictionary, p: VoxelPart, at: Vector3, dir: Vector3) -> Dictionary:
	var out := {"n": 0, "chips": 0, "pieces": 0, "vanished": 0, "near": INF, "lateral": -1.0, "idx": [], "vox": [], "shapes": {}, "groups": 0, "bone": 0, "organ": 0}
	var c := Vector3.ZERO
	for r: Dictionary in res.get("removed", []):
		var vx: Array = r.voxels
		out.n += vx.size()
		if r.has("chunk"):
			if bool(r.chunk):
				out.pieces += 1
			else:
				out.vanished += vx.size()
		if r.has("chip"):
			out.chips += vx.size()
			out.groups += 1
			out.shapes[String(r.chip)] = true
			if r.part == p:
				(out.idx as Array).append_array(r.indices)
				(out.vox as Array).append_array(vx)
		for v: Dictionary in vx:
			c += v.p as Vector3
			out.near = minf(out.near, (v.p as Vector3).distance_to(at))
		if r.part == p:
			for i in r.indices:
				out.bone += 1 if p.bone[int(i)] != 0 else 0
				out.organ += 1 if p.organ.size() > int(i) and p.organ[int(i)] != 0 else 0
	if out.n > 0:
		c /= float(out.n)
		var off := c - at
		out.lateral = (off - dir * off.dot(dir)).length()
	return out


# ------------------------------------------------------------------------------------------------ every school, every kind

func test_every_school_and_kind_takes_voxels_at_the_point_of_impact() -> void:
	_setup()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var hits := 0
	var bad := []
	for s: Dictionary in d.schools:
		var school: String = s.id
		var w := await _spawn()
		var f := w.f
		var en := _energy(school, 0)
		for ks: Array in KIND_SITE:
			var p := _part(f, ks[1])
			var ad := _aim(f, p, float(ks[2]))
			var ev := _ev(school, ks[0], ad[0], ad[1], float(en[0]), float(en[1]))
			var res := SpellHits.apply(ev, f, p)
			var tk := _took(res, p, ad[0], ad[1])
			hits += 1
			if float(res.get("dmg", 0.0)) > 0.0:
				if int(tk.n) < 1:
					bad.append("%s %s: %.1f damage, no voxels" % [school, ks[0], float(res.dmg)])
				elif float(tk.near) > Tuning.f("chip.near_m") + NEAR_TOL or float(tk.lateral) > LINE_TOL:
					bad.append("%s %s: taken %.3f m from the impact, centre %.3f m off the line" % [school, ks[0], float(tk.near), float(tk.lateral)])
				if int(tk.vanished) > 0:
					bad.append("%s %s: %d voxels vanished" % [school, ks[0], int(tk.vanished)])
		# An area hit: a small Burst 0.3 m off the head's side, its share on the head; a medium Nova from 1.5 m on the upper arm.
		for area: Array in [["burst", "head", 0.3, 0], ["nova", "upperArmR", 1.5, 1]]:
			var p := _part(f, area[1])
			var ad := _aim(f, p, 0.0)
			var ea := _energy(school, int(area[3]))
			var ev := _ev(school, "blunt", (ad[0] as Vector3) - (ad[1] as Vector3) * float(area[2]), ad[1], float(ea[0]), float(ea[1]))
			ev.radius_m = Tuning.f("spell.radius_m." + String(area[0])) * float(Tuning.arr("spell.size_radius")[int(area[3])])
			var share: Array = SpellHits.area(ev, f).filter(func(a): return a.part == p)
			if share.is_empty():
				continue
			var res := SpellHits.apply(ev, f, p, float(share[0].J), share[0].face)
			var tk := _took(res, p, ad[0], ad[1])
			hits += 1
			if float(res.get("dmg", 0.0)) > 0.0 and (int(tk.n) < 1 or float(tk.near) > Tuning.f("chip.near_m") + NEAR_TOL):
				bad.append("%s %s on the %s: %.1f damage, %d voxels, nearest %.3f m" % [school, area[0], area[1], float(res.dmg), int(tk.n), float(tk.near)])
		await _drop(w)
	print("     %d hits, %d failing: %s" % [hits, bad.size(), bad.slice(0, 8)])
	t.check(hits >= 27 * 5, "every school x kind hit (%d)" % hits)
	t.check(bad.is_empty(), "every damaging hit took voxels at the point of impact, as pieces: %s" % [bad.slice(0, 8)])
	_done()


# ------------------------------------------------------------------------------------------------ scaled by the damage

func test_more_damage_takes_more_and_deeper() -> void:
	_setup()
	var n := []
	var bone := []
	for which in 3:
		var w := await _spawn()
		var f := w.f
		var p := _part(f, "thighR")
		var ad := _aim(f, p, 0.0)
		var en := _energy("air", which)
		var res := SpellHits.apply(_ev("air", "blunt", ad[0], ad[1], float(en[0]), float(en[1])), f, p)
		var tk := _took(res, p, ad[0], ad[1])
		n.append(int(tk.n))
		bone.append(int(tk.bone))
		print("     air blunt %s: dmg %.1f, %d voxels (%d chips, %d bone)" % [["light", "medium", "great"][which], float(res.dmg), tk.n, tk.chips, tk.bone])
		await _drop(w)
	t.check(int(n[0]) >= 1 and int(n[0]) < int(n[1]) and int(n[1]) < int(n[2]), "light < medium < great (%s)" % [n])
	t.check(int(bone[0]) == 0, "a light hit stays in the flesh (%d bone)" % int(bone[0]))
	t.check(int(n[2]) >= 3 * int(n[1]) or int(bone[2]) > 0, "a heavy one craters into flesh and bone (%s, bone %s)" % [n, bone])
	# The floor alone (target): monotone in damage, a few for a light hit, capped.
	t.check(HitChips.target(0.0) == 0 and HitChips.target(Tuning.f("chip.min_dmg")) == 0, "no damage, no voxels")
	t.check(HitChips.target(0.5) >= 1 and HitChips.target(5.0) < HitChips.target(20.0) and HitChips.target(1e6) == Tuning.i("chip.vox_max"), "the floor grows with the damage, capped")
	_done()


# ------------------------------------------------------------------------------------------------ each element its own way

## A light blunt hit of `school` on `pname` (Wrecksmith's own crater takes nothing at that energy: the floor shows the shape).
func _shape_hit(f: Fighter, school: String, pname: String, kind := "blunt", which := 0) -> Dictionary:
	var p := _part(f, pname)
	var ad := _aim(f, p, 0.0)
	var en := _energy(school, which)
	var res := SpellHits.apply(_ev(school, kind, ad[0], ad[1], float(en[0]), float(en[1])), f, p)
	var tk := _took(res, p, ad[0], ad[1])
	tk["p"] = p
	tk["dir"] = ad[1]
	tk["at"] = ad[0]
	tk["res"] = res
	return tk


## The chips' extent in the blow's frame: {deep (along the blow), lat_u (across, level), lat_w (across, up)} in voxels.
func _extent(tk: Dictionary) -> Dictionary:
	var p: VoxelPart = tk.p
	var vfs := p.vf * p.part_scale
	var dir: Vector3 = tk.dir
	var u := dir.cross(Vector3.UP).normalized()
	var wv := dir.cross(u).normalized()
	var lo := Vector3.ONE * INF
	var hi := -Vector3.ONE * INF
	for v: Dictionary in tk.vox:
		var q := (v.p as Vector3) - (tk.at as Vector3)
		var e := Vector3(q.dot(dir), q.dot(u), q.dot(wv))
		lo = lo.min(e)
		hi = hi.max(e)
	var s := (hi - lo) / vfs + Vector3.ONE
	return {"deep": s.x, "lat_u": s.y, "lat_w": s.z}


func test_each_element_takes_them_its_own_way() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	# Fire chars and crumbles: black chips, several crumbs.
	var fire := _shape_hit(f, "fire", "thighR", "burn")
	var dark := 0
	for v: Dictionary in fire.vox:
		dark += 1 if (v.color as Color).get_luminance() < 0.2 else 0
	print("     fire: %s chips in %d pieces, %d dark" % [fire.chips, fire.groups, dark])
	t.check(fire.shapes.has("char") and dark * 2 >= int(fire.chips) and int(fire.groups) >= 2, "fire chars them and they crumble (%d of %d dark, %d crumbs)" % [dark, fire.chips, fire.groups])
	# Frost shatters: frosted shards, at least two pieces.
	var ice := _shape_hit(f, "ice", "thighL")
	var pale := 0
	for v: Dictionary in ice.vox:
		pale += 1 if (v.color as Color).b > 0.55 and (v.color as Color).get_luminance() > 0.5 else 0
	print("     ice: %s chips in %d pieces, %d frosted" % [ice.chips, ice.groups, pale])
	t.check(ice.shapes.has("shatter") and int(ice.groups) >= 2 and pale * 2 >= int(ice.chips), "frost shatters them to ice chips (%d shards, %d of %d frosted)" % [ice.groups, pale, ice.chips])
	# The element marks the blow's own wound too: a medium frost stab cuts deep enough itself (no chips added), and what it
	# took still comes off frosted.
	var ist := _shape_hit(f, "ice", "torso", "stab", 1)
	var own := 0
	var own_pale := 0
	for r: Dictionary in (ist.res as Dictionary).get("removed", []):
		if r.has("chip"):
			continue
		for v: Dictionary in r.voxels:
			own += 1
			own_pale += 1 if (v.color as Color).b > 0.55 and (v.color as Color).get_luminance() > 0.5 else 0
	print("     ice stab: %d of the blow's own voxels, %d frosted" % [own, own_pale])
	t.check(own > 0 and own_pale * 2 >= own, "the blow's own wound comes off frosted too (%d of %d)" % [own_pale, own])
	# ...and its pieces are drawn as ice (HitChips.finish: chip.shapes.shatter.piece_kind), not as wet flesh.
	var made0 := Chunk.made
	_shape_hit(f, "ice", "thighR", "stab", 1)
	var icy := 0
	var cells := 0
	for k in range(Chunk.all.size() - mini(Chunk.made - made0, Chunk.all.size()), Chunk.all.size()):
		for c in (Chunk.all[k] as Node).get_children():
			if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh.use_custom_data:
				var mm := (c as MultiMeshInstance3D).multimesh
				var buf := mm.buffer
				var stride := 12 + (4 if mm.use_colors else 0) + 4
				for i in mini(mm.instance_count, buf.size() / stride):
					var q := i * stride + 12 + (4 if mm.use_colors else 0)
					if buf[q + 3] > 0.5:
						cells += 1
						icy += 1 if posmod(floori(buf[q] * 16.0 + 0.5), 16) == 7 else 0
	print("     ice stab pieces: %d of %d cells drawn as ice" % [icy, cells])
	t.check(cells > 0 and icy == cells, "a frost blow's pieces are drawn as ice (%d of %d)" % [icy, cells])
	# Air sand-blasts: sparse grit, one voxel deep, a few pieces.
	var air := _shape_hit(f, "air", "upperArmR", "blunt", 1)
	var ae := _extent(air)
	print("     air: %s chips in %d pieces, extent %s" % [air.chips, air.groups, ae])
	t.check(air.shapes.has("sand") and int(air.groups) >= 2 and float(ae.deep) <= 2.5, "air sand-blasts small chips off the surface (%d pieces, %.1f deep)" % [air.groups, float(ae.deep)])
	# Telekinesis squeezes: a lens flattened across the blow (wider level than up).
	var tk := _shape_hit(f, "telekinesis", "torso", "push", 1)
	var te := _extent(tk)
	print("     telekinesis: %s chips, extent %s" % [tk.chips, te])
	t.check(tk.shapes.has("squeeze") and float(te.lat_u) > float(te.lat_w) and float(te.deep) < float(te.lat_u), "telekinesis squeezes out a flattened lens (%s)" % [te])
	# Water erodes: shallow and wide, darkened.
	var wa := _shape_hit(f, "water", "forearmL")
	var we := _extent(wa)
	print("     water: %s chips, extent %s" % [wa.chips, we])
	t.check(wa.shapes.has("erode") and float(we.deep) < maxf(float(we.lat_u), float(we.lat_w)), "water erodes a shallow scoop (%s)" % [we])
	await _drop(w)
	# Lightning pits where it went in and where it came out.
	var w2 := await _spawn()
	var li := _shape_hit(w2.f, "lightning", "forearmR", "blunt", 1)
	var p: VoxelPart = li.p
	var thick := 2.0 * p.half_ext.x
	var far := 0
	for v: Dictionary in li.vox:
		far += 1 if (v.p as Vector3).distance_to(li.at) > 0.6 * minf(thick, 2.0 * p.half_ext.z) else 0
	print("     lightning: %s chips in %d pits, %d at the far side" % [li.chips, li.groups, far])
	t.check(li.shapes.has("pit") and int(li.groups) >= 2 and far >= 1, "lightning pits the entry and the exit (%d pits, %d at the exit)" % [li.groups, far])
	# An edge (a light cut of the light class, whose blow takes too little): a thin slice across the blow.
	var ed := _shape_hit(w2.f, "space", "thighR", "cut", 1)
	print("     space edge: %s voxels (%s chips), shapes %s" % [ed.n, ed.chips, ed.shapes.keys()])
	t.check(int(ed.n) >= 1 and float(ed.near) <= Tuning.f("chip.near_m") + NEAR_TOL, "an edge slices at the point (%d voxels)" % int(ed.n))
	# A blunt blow (earth, a falling stone) craters.
	var ea := _shape_hit(w2.f, "fire", "torso", "blunt")
	var ee := _extent(ea)
	print("     blunt: %s chips, extent %s" % [ea.chips, ee])
	t.check(ea.shapes.has("char") or ea.shapes.has("crater"), "a blunt blow craters (%s)" % [ea.shapes.keys()])
	t.eq(HitChips.shape_of("earth", "blunt"), "crater", "earth's blunt blow craters")
	t.eq(HitChips.shape_of("metal", "edge"), "slice", "an edge slices")
	t.eq(HitChips.shape_of("metal", "point"), "punch", "a point punches")
	await _drop(w2)
	_done()


# ------------------------------------------------------------------------------------------------ pieces, caps, sleep

func test_lost_voxels_fall_as_pieces_capped_and_sleeping() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	var made0 := Chunk.made
	var chips := 0
	var vanished := 0
	for school: String in ["fire", "ice", "air", "telekinesis", "water", "earth", "lightning", "chaos"]:
		for pn: String in ["thighL", "torso"]:
			var tk := _shape_hit(f, school, pn)
			chips += int(tk.chips)
			vanished += int(tk.vanished)
	t.check(chips > 30 and Chunk.made - made0 >= 8, "the chips fell as pieces (%d chips, %d pieces)" % [chips, Chunk.made - made0])
	t.eq(vanished, 0, "no voxel vanished without a piece")
	t.check(Chunk.all.size() <= 160, "Chunk's cap holds (%d)" % Chunk.all.size())
	await _steps(600)
	var awake := 0
	var live := 0
	for c in Chunk.all:
		if is_instance_valid(c) and c.flap_of == null and not c.freeze:
			live += 1
			# (Asleep, or lying still on its way to sleep: Chunk.REST_AFTER; one still rolling is awake.)
			awake += 0 if c.sleeping or (c.linear_velocity.length() < 0.2 and c.angular_velocity.length() < 0.3) else 1
	print("     %d pieces lying, %d still moving after 5 s" % [live, awake])
	t.check(live > 0 and awake * 10 <= live, "the pieces came to rest and sleep (%d of %d still moving)" % [awake, live])
	await _drop(w)
	_done()


func test_burn_and_frostbite_crumbs_fall_as_pieces() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	var made0 := Chunk.made
	var a0 := {}
	for pn: String in ["forearmR", "forearmL"]:
		a0[pn] = _part(f, pn).alive_count
	for pair: Array in [["fire", "burn", "forearmR"], ["ice", "stab", "forearmL"]]:
		var p := _part(f, pair[2])
		var ad := _aim(f, p, 0.0)
		SpellHits.apply(_ev(pair[0], pair[1], ad[0], ad[1], 0.0, 1.0), f, p)
	await _steps(720)
	var lost := 0
	for pn: String in a0:
		lost += int(a0[pn]) - _part(f, pn).alive_count
	print("     burn + frostbite ate %d voxels; %d pieces, %d waiting" % [lost, Chunk.made - made0, HitChips.pending_voxels()])
	t.check(lost > 0 and Chunk.made - made0 >= 2, "what the burn and the frost ate fell as crumbs (%d voxels, %d pieces)" % [lost, Chunk.made - made0])
	t.check(HitChips.pending_voxels() <= 8, "none left waiting for long (%d)" % HitChips.pending_voxels())
	await _drop(w)
	_done()


# ------------------------------------------------------------------------------------------------ nothing taken

func test_a_blocked_or_harmless_touch_takes_nothing() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	var p := _part(f, "forearmR")
	var ad := _aim(f, p, 0.0)
	var a0 := p.alive_count
	var calls0 := HitChips.calls
	f.untouchable = true   # (a hit that does not reach him: the Ward's, a shield's way: Fighter.apply_hit "blocked")
	var res := SpellHits.apply(_ev("earth", "blunt", ad[0], ad[1], 40.0, 10.0), f, p)
	f.untouchable = false
	t.check(bool(res.get("blocked", false)) and p.alive_count == a0 and HitChips.calls == calls0, "a blocked hit takes nothing (%d -> %d)" % [a0, p.alive_count])
	SpellHits.apply(_ev("air", "blunt", ad[0], ad[1], 0.0, 1.0), f, p)
	t.eq(p.alive_count, a0, "a touch with no blow takes nothing")
	var r2 := SpellHits.apply(_ev("air", "cut", ad[0], ad[1], 0.05, 1.0), f, p)
	print("     a brush: dmg %.3f, %d -> %d" % [float(r2.get("dmg", 0.0)), a0, p.alive_count])
	t.check(float(r2.get("dmg", 0.0)) <= Tuning.f("chip.min_dmg") and p.alive_count == a0, "a harmless brush takes nothing (dmg %.3f)" % float(r2.get("dmg", 0.0)))
	await _drop(w)
	_done()


# ------------------------------------------------------------------------------------------------ never hollow

func test_what_opens_is_flesh_and_bone() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	for pair: Array in [["fire", "torso", "burn", 0], ["air", "head", "blunt", 1], ["telekinesis", "thighR", "push", 1], ["ice", "upperArmL", "blunt", 0]]:
		var tk := _shape_hit(f, pair[0], pair[1], pair[2], pair[3])
		var p: VoxelPart = tk.p
		var bared := {"flesh": 0, "bone": 0, "organ": 0}
		var seen := {}
		for i in tk.idx:
			for o: Vector3i in HitChips.SIX:
				var j := p._cell(p.fx[int(i)] + o.x, p.fy[int(i)] + o.y, p.fz[int(i)] + o.z)
				if j < 0 or p.alive[j] == 0 or seen.has(j):
					continue
				seen[j] = true
				if p.bone[j] != 0:
					bared.bone += 1
				elif p.organ.size() > j and p.organ[j] != 0:
					bared.organ += 1
				else:
					bared.flesh += 1
		print("     %s on the %s: %d chips, bared %s" % [pair[0], pair[1], (tk.idx as Array).size(), bared])
		t.check((tk.idx as Array).size() > 0 and int(bared.flesh) + int(bared.bone) > 0, "%s on the %s opens onto flesh and bone (%s)" % [pair[0], pair[1], bared])
		var organ := 0
		for i in tk.idx:
			organ += 1 if p.organ.size() > int(i) and p.organ[int(i)] != 0 else 0
		t.eq(organ, 0, "no organ is chipped (%s)" % pair[1])
	await _drop(w)
	_done()


# ------------------------------------------------------------------------------------------------ Wrecksmith untouched

func test_a_wrecksmith_blow_is_untouched() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	var p := _part(f, "thighR")
	var ad := _aim(f, p, 0.0)
	var calls0 := HitChips.calls
	var h := SpellHits.hit_dict(_ev("air", "blunt", ad[0], ad[1], 6.0, 10.0), p)
	h.erase("chip")
	var a0 := p.alive_count
	var res := f.apply_hit(p, h)
	t.eq(HitChips.calls, calls0, "a blow without the chip block never reaches HitChips")
	t.check((res.removed as Array).all(func(r): return not r.has("chip")) and a0 - p.alive_count == (res.removed as Array).reduce(func(s, r): return s + (r.voxels as Array).size(), 0), "it took what Wrecksmith takes and nothing more (%d)" % (a0 - p.alive_count))
	HitChips.on = false
	var p2 := _part(f, "thighL")
	var ad2 := _aim(f, p2, 0.0)
	var r2 := SpellHits.apply(_ev("air", "blunt", ad2[0], ad2[1], 6.0, 10.0), f, p2)
	HitChips.on = true
	t.check((r2.removed as Array).all(func(r): return not r.has("chip")), "switched off, an Ordan blow is Wrecksmith's again")
	await _drop(w)
	_done()


# ------------------------------------------------------------------------------------------------ the clothes hook

func test_the_clothes_hook() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	var seen := []
	HitChips.cloth = func(part: VoxelPart, at: Vector3, dir: Vector3, dmg: float, school: String) -> float:
		seen.append([String(part.part_name), school])
		return 0.0
	var all := _shape_hit(f, "fire", "thighR")
	t.check(seen.size() == 1 and bool(all.res.get("cloth_only", false)) and int(all.n) == 0, "the robe took a light hit whole: no body voxels (%d)" % int(all.n))
	HitChips.cloth = func(part: VoxelPart, at: Vector3, dir: Vector3, dmg: float, school: String) -> float: return 0.5
	var half := _shape_hit(f, "fire", "thighL")
	HitChips.cloth = Callable()
	var full := _shape_hit(f, "fire", "upperArmL")
	print("     cloth 0 -> %d, 0.5 -> %s, none -> %s" % [all.n, (half.res as Dictionary).get("chip", {}).get("target", -1), (full.res as Dictionary).get("chip", {}).get("target", -1)])
	t.check(int(half.res.chip.target) < int(full.res.chip.target) and int(half.n) >= 1, "half through the robe: fewer voxels (%d < %d)" % [int(half.res.chip.target), int(full.res.chip.target)])
	await _drop(w)
	_done()


# ------------------------------------------------------------------------------------------------ debris and traps

func test_a_falling_column_and_a_trap_take_voxels() -> void:
	_setup()
	var w := await _spawn()
	var f := w.f
	var p := _part(f, "shinR")
	var ad := _aim(f, p, 0.0)
	# FallingShaft._crush's blow: blunt, no school, J from Breakable.J_MIN.
	var res := SpellHits.apply(_ev("", "blunt", ad[0], ad[1], Breakable.J_MIN, 4.0), f, p, Breakable.J_MIN, ad[0])
	var tk := _took(res, p, ad[0], ad[1])
	t.check(float(res.dmg) > 0.0 and int(tk.n) >= 1 and float(tk.near) <= Tuning.f("chip.near_m") + NEAR_TOL, "a falling column at J %.0f takes voxels where it struck (%d)" % [Breakable.J_MIN, int(tk.n)])
	var arm := _part(f, "forearmR")
	var ad2 := _aim(f, arm, 0.0)
	var ev := _ev("earth", "cut", ad2[0], ad2[1], 0.0, 1.0)
	ev.can_sever = false
	var en := _energy("earth", 2)
	ev.mass_kg = float(en[0])
	ev.velocity = (ad2[1] as Vector3) * 1.0
	var sev := 0
	var took := 0
	for k in 3:
		var r2 := SpellHits.apply(ev, f, arm)
		sev += (r2.get("severed", []) as Array).size()
		took += int(_took(r2, arm, ad2[0], ad2[1]).n)
	t.check(took >= 1 and sev == 0 and not arm.severed, "a trap takes voxels and never severs (%d voxels, %d severed)" % [took, sev])
	await _drop(w)
	_done()


# ------------------------------------------------------------------------------------------------ deterministic

func test_the_same_hit_takes_the_same_voxels() -> void:
	_setup()
	var w := await _spawn()
	var p := _part(w.f, "torso")
	var sp: Dictionary = (Tuning.value("chip.shapes") as Dictionary).sand
	var lp := Vector3(0, 0, p.half_ext.z)
	var ld := Vector3(0, 0, -1)
	var picks := []
	for k in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		picks.append(HitChips._pick(p, lp, ld, Vector3.RIGHT, 12, 1, 0.05, false, sp, rng, {}))
	t.check((picks[0] as Array).size() == 12 and picks[0] == picks[1], "the same seed, the same chips (%s)" % [picks[0]])
	var r1 := RandomNumberGenerator.new()
	r1.seed = 7
	var r2 := RandomNumberGenerator.new()
	r2.seed = 7
	t.eq(HitChips.shape_of("chaos", "blunt", r1), HitChips.shape_of("chaos", "blunt", r2), "chaos picks its way by the seed")
	await _drop(w)
	_done()
