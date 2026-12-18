extends Node
## AUDIT PROBE (not in the gate, not a test_*): Guy's order "every hit takes voxels from the body at the point of impact"
## (CLAUDE.md). Run headless as a probe:
##   $G --headless --path . -- --probe voxel_loss_audit            (writes user://voxel_loss_audit.tsv; AUDIT_OUT=path overrides)
##   AUDIT_QUICK=1 ...                                              (one school per blow class, direct hits only)
## On the WIZARD body (Wizard.spawn, Physique "human"), through the real hit path (SpellHits.apply -> Fighter.apply_hit), for
## every school in data/schools.json (schools whose element strikes alike - hardness, keenness, mass - are one blow class and
## are measured once), every hit kind (stab, cut, blunt, push, burn: push and burn are Wrecksmith blunt blows, so they share
## the blunt row), three energies taken from the grammar's own numbers (Grammar: momentum = spell.missile_mass_kg x
## (spell.mass_floor + element mass) x spell.size_mass x spell.bolt_speed_mps x power):
##   light  = small, slow stroke, no charge        (the smallest bolt the grammar makes)
##   medium = medium, medium stroke, no charge     (a plain bolt)
##   great  = large, fast stroke, full charge      (casting.charge_power_max)
## each as a direct hit (the missile's contact on the skin) and as two area hits (SpellHits.area's share for that part):
## a Burst going off 0.3 m from the skin (radius spell.radius_m.burst x size x charge^exp) and a Nova from a caster 1.5 m away
## (spell.radius_m.nova x ...), on 8 sites (head, torso, upper arm, forearm, hand = forearm's far end, thigh, shin, foot =
## shin's far end). Each batch is a fresh wizard (the 8 sites are 8 different parts; limbs first, head last).
## Measured per hit: res.dmg, bleed added, bone (fracture before -> after), organs, stagger and concussion added, voxels
## knocked off (res.removed), how many of those fell as a Chunk (res.removed[].chunk), bone bits, severed parts, and the
## distance of the removed set's centre from the impact point. Then element-only effects over time (fire, frost, wet,
## charge, light heat on a zero-momentum touch: SpellHits.element_side through Matter's Fire.tick) and falling-shaft
## blows (FallingShaft._crush's HitEvent: blunt, school "", J from Breakable.J_MIN to cover.topple_hit_J_max).
## Flags: DMG_NO_VOX (damage landed, zero voxels went), FAR (removed centre further than AUDIT_FAR_M from the impact),
## VANISH (voxels went without a piece). Prints a summary; the TSV has every row.

const SITES := [   # [label, part, along: -1..1 along the part's long axis, toward its far (lower) end when < 0]
	["upper_arm", "upperArmR", 0.0], ["forearm", "forearmR", 0.0], ["hand", "forearmL", -0.8], ["thigh", "thighR", 0.0],
	["shin", "shinR", 0.0], ["foot", "shinL", -0.8], ["torso", "torso", 0.15], ["head", "head", 0.0]]
const TYPES := {"stab": "point", "cut": "edge", "blunt": "blunt"}   # (push and burn are blunt: SpellHits.TYPE_OF)
const FAR_M := 0.08          # a removed set whose centre lies further than this off the blow's line is "far" (audit only)
const FAR_NEAR_M := 0.06     # ... or whose nearest voxel is further than this from the impact point (audit only)
const BURST_OFF_M := 0.3     # a Burst going off this far out from the skin (audit only)
const NOVA_OFF_M := 1.5      # a Nova's caster this far from the skin (audit only)
const SETTLE := 45

var rows: Array = []
var _skin_miss := false
var stage: Node3D
var out_path := "user://voxel_loss_audit.tsv"


func _ready() -> void:
	seed(1234)
	if OS.get_environment("AUDIT_OUT") != "":
		out_path = OS.get_environment("AUDIT_OUT")
	var quick := OS.get_environment("AUDIT_QUICK") != ""
	stage = Node3D.new()
	stage.name = "AuditStage"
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
	var t0 := Time.get_ticks_msec()
	await _blows(quick)
	await _debris()
	await _elements()
	_write()
	_summary()
	print("audit: %d rows in %.1f s -> %s" % [rows.size(), (Time.get_ticks_msec() - t0) / 1000.0, ProjectSettings.globalize_path(out_path)])
	get_tree().quit(0)


# ------------------------------------------------------------------------------------------------ classes and energies

## The schools grouped by how their matter strikes: {key: {schools, hardness, sharp, mass}} in schools.json order.
func _classes() -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var by := {}
	var order := []
	for s: Dictionary in d.schools:
		var e: Dictionary = s.get("element", {})
		var key := "%.2f/%.2f/%.2f" % [SpellHits.hardness_of(s.id), float(e.get("sharpness", 0.0)), float(e.get("mass", 0.0))]
		if not by.has(key):
			by[key] = {"schools": [], "school": s.id, "mass": float(e.get("mass", 0.0))}
			order.append(key)
		(by[key].schools as Array).append(s.id)
	return order.map(func(k): return by[k])


## [label, momentum N s, speed m/s, size index, charge] for a school of element mass `m`.
func _energies(m: float) -> Array:
	var kg := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + m)
	var sm: Array = Tuning.arr("spell.size_mass")
	var sp: Array = Tuning.arr("spell.bolt_speed_mps")
	var cmax := Tuning.f("casting.charge_power_max")
	return [["light", kg * float(sm[0]) * float(sp[0]), float(sp[0]), 0, 1.0],
		["medium", kg * float(sm[1]) * float(sp[1]), float(sp[1]), 1, 1.0],
		["great", kg * float(sm[2]) * float(sp[2]) * cmax, float(sp[2]), 2, cmax]]


func _area_r(form: String, size_i: int, charge: float) -> float:
	var sr: Array = Tuning.arr("spell.size_radius")
	return Tuning.f("spell.radius_m." + form) * float(sr[size_i]) * pow(charge, Tuning.f("spell.charge_radius_exp"))


# ------------------------------------------------------------------------------------------------ the body

func _spawn() -> Wizard:
	var w := Wizard.spawn(stage, Vector3.ZERO, Vector3(0, 0, 3), Color(0.3, 0.35, 0.6), 1, "fire", "Audit", "adept")
	if Matter.current != null:
		Matter.current.add_fighter(w.f)   # (Fire.tick runs on the bodies Matter knows)
	for i in SETTLE:
		await get_tree().physics_frame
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


## The site's aim point (world) and the way a missile from the front comes in: [aim, dir].
func _aim(f: Fighter, p: VoxelPart, along: float) -> Array:
	var up := p.global_transform.basis.y.normalized()
	var hy := p.half_ext.y
	var ly := along * hy
	if along != 0.0 and (p.global_transform * Vector3(0, hy, 0)).y < (p.global_transform * Vector3(0, -hy, 0)).y:
		ly = -ly   # (the far end is the lower one while he stands)
	var aim: Vector3 = p.global_transform * Vector3(0, ly, 0)
	var fwd := (f.torso.global_transform.basis.z).normalized()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, 1)
	var dir := -fwd
	if absf(dir.dot(up)) > 0.9:
		dir = Vector3(1, 0, 0)
	return [aim, dir]


## Where a missile coming in along `dir` toward `aim` meets the skin of `p` (half a voxel out from the first live voxel on its
## way); the box face when no voxel is on the line.
func _skin(p: VoxelPart, aim: Vector3, dir: Vector3) -> Vector3:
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
		var t := d.dot(ld)
		if (d - ld * t).length() < vfs * 0.75 and t < best:
			best = t
	if best == INF:
		_skin_miss = true
		return aim - dir * 0.2
	_skin_miss = false
	return p.global_transform * (la + ld * (best - vfs * 0.5))


static func dir_of(ev: HitEvent) -> Vector3:
	return SpellHits.dir_of(ev)


func _ev(school: String, kind: String, at: Vector3, dir: Vector3, momentum: float, speed: float) -> HitEvent:
	var ev := HitEvent.new()
	ev.kind = kind
	ev.school = school
	ev.point = at
	ev.normal = -dir
	ev.velocity = dir * speed
	ev.mass_kg = momentum / maxf(speed, 0.001)
	var el: Dictionary = Grammar.element(school) if school != "" else {}
	ev.heat = float(el.get("heat", 0.0))
	ev.wet = float(el.get("wet", 0.0))
	ev.charge_e = float(el.get("charge", 0.0))
	return ev


## One blow through SpellHits.apply, measured. `at` is where it struck (the point the voxels should go from).
func _measure(f: Fighter, p: VoxelPart, ev: HitEvent, J: float, face: Variant, at: Vector3) -> Dictionary:
	var a0 := p.alive_count
	var fr0 := p.fracture
	var bl0 := p.bleed
	var st0 := f.stagger
	var co0 := f.concussion
	var hp0 := p.hp
	var made0 := Chunk.made
	var res := SpellHits.apply(ev, f, p, J, face)
	var n := 0
	var pieces := 0
	var vanish := 0
	var special := 0
	var c := Vector3.ZERO
	var on_part := 0
	var near := INF
	for r: Dictionary in res.get("removed", []):
		var vx: Array = r.voxels
		n += vx.size()
		if not r.has("chunk"):
			special += vx.size()   # (an eye knocked out, a stump's side, a strip: not loose voxels)
		elif bool(r.chunk):
			pieces += vx.size()
		else:
			vanish += vx.size()
		for v: Dictionary in vx:
			c += v.p as Vector3
			near = minf(near, (v.p as Vector3).distance_to(at))
		if r.part == p:
			on_part += vx.size()
	var dist := -1.0
	var lateral := -1.0
	if n > 0:
		c /= float(n)
		dist = c.distance_to(at)
		var dv := dir_of(ev)
		var off := c - at
		lateral = (off - dv * off.dot(dv)).length()
	return {"dmg": float(res.get("dmg", 0.0)), "hp": hp0 - p.hp, "bleed": p.bleed - bl0, "bone": "%d>%d" % [fr0, p.fracture],
		"organs": ",".join(res.get("organs", [])), "stagger": f.stagger - st0, "conc": f.concussion - co0, "vox": n,
		"on_part": on_part, "pieces": pieces, "vanish": vanish, "special": special, "lost": a0 - p.alive_count, "bits": int(res.get("bone_bits", 0)),
		"severed": (res.get("severed", []) as Array).size(), "dist": dist, "lateral": lateral, "near": (near if near < INF else -1.0),
		"chunks": Chunk.made - made0, "skin_miss": _skin_miss,
		"blocked": bool(res.get("blocked", false)), "armor": bool(res.get("armor", false)), "side": ",".join(res.get("side", []))}


func _row(group: String, schools: Array, kind: String, energy: String, mode: String, site: String, J: float, m: Dictionary) -> void:
	var flags := []
	var harmed: bool = float(m.dmg) > 0.01 or float(m.bleed) > 0.0001 or String(m.bone).get_slice(">", 0) != String(m.bone).get_slice(">", 1) or String(m.organs) != ""
	if harmed and int(m.vox) == 0 and int(m.lost) == 0:
		flags.append("DMG_NO_VOX")
	# FAR: the removed set does not start at the impact (its nearest voxel further than FAR_NEAR_M) or its centre lies off the
	# blow's line by more than FAR_M (a deep channel along the line is at the impact; a slit down the limb is not).
	if int(m.vox) > 0 and (float(m.near) > FAR_NEAR_M or float(m.lateral) > FAR_M):
		flags.append("FAR")
	if int(m.vanish) > 0:
		flags.append("VANISH")
	var r := {"group": group, "schools": "+".join(schools), "kind": kind, "energy": energy, "mode": mode, "site": site, "J": J}
	r.merge(m)
	r["flags"] = ",".join(flags)
	rows.append(r)


# ------------------------------------------------------------------------------------------------ the blows

func _blows(quick: bool) -> void:
	var modes := ["direct"] if quick else ["direct", "burst", "nova"]
	for cl: Dictionary in _classes():
		var school: String = cl.school
		for kind: String in TYPES:
			for en: Array in _energies(float(cl.mass)):
				for mode: String in modes:
					seed(hash("%s/%s/%s/%s" % [school, kind, en[0], mode]))
					var w: Wizard = await _spawn()
					var f := w.f
					for s: Array in SITES:
						var p := _part(f, s[1])
						if p == null or p.severed:
							continue
						var ad := _aim(f, p, float(s[2]))
						var dir: Vector3 = ad[1]
						var skin := _skin(p, ad[0], dir)
						var ev: HitEvent
						var J := -1.0
						var face: Variant = null
						var at := skin
						if mode == "direct":
							ev = _ev(school, kind, skin, dir, float(en[1]), float(en[2]))
						else:
							var off := BURST_OFF_M if mode == "burst" else NOVA_OFF_M
							ev = _ev(school, kind, skin - dir * off, dir, float(en[1]), float(en[2]))
							ev.radius_m = _area_r("burst" if mode == "burst" else "nova", int(en[3]), float(en[4]))
							var share: Array = SpellHits.area(ev, f).filter(func(a): return a.part == p)
							if share.is_empty():
								_row(cl.school, cl.schools, kind, en[0], mode, s[0], 0.0, {"dmg": 0.0, "hp": 0.0, "bleed": 0.0, "bone": "-", "organs": "",
									"stagger": 0.0, "conc": 0.0, "vox": 0, "on_part": 0, "pieces": 0, "vanish": 0, "special": 0, "lost": 0, "bits": 0, "severed": 0, "dist": -1.0,
									"lateral": -1.0, "near": -1.0, "chunks": 0, "skin_miss": false, "blocked": false, "armor": false, "side": "(no share: under spell.blast_min_J or out of reach)"})
								continue
							J = float(share[0].J)
							face = share[0].face
							at = share[0].face
						var m := _measure(f, p, ev, J, face, at)
						# (Where the area blow's voxels went, from the blast centre too: Fighter's blast crater is at the box's
						# nearest point to the centre.)
						_row(cl.school, cl.schools, kind, en[0], mode, s[0], ev.momentum() if J < 0.0 else J, m)
					await _drop(w)
		print("audit: class %s (%s) done, %d rows" % [cl.school, "+".join(cl.schools), rows.size()])


## Falling-shaft blows (FallingShaft._crush: blunt, no school, J held to cover.topple_hit_J_max), on the parts a column lands on.
func _debris() -> void:
	for J: float in [Breakable.J_MIN, Tuning.f("cover.topple_fell_J"), Tuning.f("cover.topple_hit_J_max")]:
		seed(hash("debris/%f" % J))
		var w: Wizard = await _spawn()
		var f := w.f
		for s: Array in SITES:
			var p := _part(f, s[1])
			if p == null or p.severed:
				continue
			var ad := _aim(f, p, float(s[2]))
			var dir: Vector3 = Vector3.DOWN if s[0] == "head" else ad[1]
			var skin := _skin(p, ad[0] if s[0] != "head" else p.global_position, dir)
			var ev := _ev("", "blunt", skin, dir, J, 4.0)
			_row("debris", ["falling_shaft"], "blunt", "J%d" % int(J), "direct", s[0], J, _measure(f, p, ev, J, skin, skin))
		await _drop(w)


# ------------------------------------------------------------------------------------------------ element side over time

## A zero-momentum touch of each element (SpellHits.apply with no blow: only element_side), on the forearm, the torso and the
## head, left for 6 s under Matter (Fire.tick: fire chars and eats in, frost bites); what was lost, where, as pieces or not.
func _elements() -> void:
	var cases := [["fire", "burn"], ["ice", "stab"], ["water", "blunt"], ["lightning", "blunt"], ["light", "blunt"], ["life", "blunt"]]
	for cs: Array in cases:
		seed(hash("elem/%s" % cs[0]))
		var w: Wizard = await _spawn()
		var f := w.f
		var parts := [["forearm", "forearmR", 0.0], ["torso", "torso", 0.15], ["head", "head", 0.0]]
		var before := {}
		var spots := {}
		var made0 := Chunk.made
		var sides := {}
		for s: Array in parts:
			var p := _part(f, s[1])
			var ad := _aim(f, p, float(s[2]))
			var skin := _skin(p, ad[0], ad[1])
			var ev := _ev(cs[0], cs[1], skin, ad[1], 0.0, 1.0)
			var res := SpellHits.apply(ev, f, p)
			sides[s[0]] = ",".join(res.get("side", []))
			before[s[0]] = {"alive": p.alive.duplicate(), "n": p.alive_count, "hp": p.hp}
			spots[s[0]] = skin
		var bl0 := f.blood
		for i in 720:
			await get_tree().physics_frame
		for s: Array in parts:
			var p := _part(f, s[1])
			var b: Dictionary = before[s[0]]
			var gone := []
			var a0: PackedByteArray = b.alive
			for i in a0.size():
				if a0[i] == 1 and p.alive[i] == 0:
					gone.append(i)
			var dist := -1.0
			if not gone.is_empty():
				var c := Vector3.ZERO
				for i in gone:
					c += p.global_transform * p.local_of(i)
				dist = (c / float(gone.size())).distance_to(spots[s[0]])   # (the part has moved little in 6 s standing)
			var m := {"dmg": 0.0, "hp": float(b.hp) - p.hp, "bleed": 0.0, "bone": "%d>%d" % [0, p.fracture], "organs": "", "stagger": 0.0,
				"conc": 0.0, "vox": gone.size(), "on_part": gone.size(), "pieces": 0, "vanish": (gone.size() if Chunk.made == made0 else 0),
				"special": 0, "lost": int(b.n) - p.alive_count, "bits": 0, "severed": 0, "dist": dist, "lateral": -1.0, "near": -1.0,
				"chunks": Chunk.made - made0, "skin_miss": false, "blocked": false, "armor": false, "side": sides[s[0]]}
			# (Fire.tick's and frostbite's losses go through remove_voxels(.., false) with no Chunk: pieces only if any were made.)
			var flags := []
			if float(m.hp) > 0.01 and gone.is_empty():
				flags.append("DMG_NO_VOX")
			if dist > FAR_M + FAR_NEAR_M:
				flags.append("FAR")
			if not gone.is_empty() and Chunk.made == made0:
				flags.append("VANISH")
			var r := {"group": "element", "schools": cs[0], "kind": cs[1], "energy": "touch+6s", "mode": "element", "site": s[0], "J": 0.0}
			r.merge(m)
			r["flags"] = ",".join(flags)
			rows.append(r)
		print("audit: element %s blood %.1f -> %.1f" % [cs[0], bl0, f.blood])
		await _drop(w)


# ------------------------------------------------------------------------------------------------ output

const COLS := ["group", "schools", "kind", "energy", "mode", "site", "J", "dmg", "hp", "bleed", "bone", "organs", "stagger", "conc",
	"vox", "on_part", "pieces", "vanish", "special", "lost", "bits", "severed", "dist", "lateral", "near", "chunks", "skin_miss", "blocked", "armor", "side", "flags"]


func _write() -> void:
	var fa := FileAccess.open(out_path, FileAccess.WRITE)
	if fa == null:
		printerr("audit: cannot write ", out_path)
		return
	fa.store_line("\t".join(COLS))
	for r: Dictionary in rows:
		var cells := []
		for k: String in COLS:
			var v = r.get(k, "")
			cells.append(("%.3f" % v) if v is float else str(v))
		fa.store_line("\t".join(cells))


func _summary() -> void:
	var by := {}
	for r: Dictionary in rows:
		for fl: String in String(r.flags).split(",", false):
			by[fl] = int(by.get(fl, 0)) + 1
	print("audit flags: %s of %d rows" % [by, rows.size()])
